-- secretkeys.lua — global-hotkey password typer (Hammerspoon module)
--
-- Binds global hotkeys to secrets stored in the macOS login Keychain and
-- delivers them to the focused window as synthetic keyboard input (works in
-- VMs and most fields) or via the clipboard (fallback for host password
-- fields that macOS Secure Input blocks).
--
-- Load from ~/.hammerspoon/init.lua:
--   dofile('/path/to/secretkeys.lua').start({ configPath = '/path/to/keys.json' })

local M = {}

local hotkeys = {}      -- bound hs.hotkey objects (deleted/rebound on reload)
local watcher  = nil    -- hs.pathwatcher on the config dir
local menu     = nil    -- hs.menubar
local cfg      = nil    -- current parsed config table
local cfgPath  = nil    -- path to keys.json

local MOD_SYM = {
  ctrl = "⌃", control = "⌃",
  alt = "⌥", option = "⌥",
  cmd = "⌘", command = "⌘",
  shift = "⇧",
}

-- Only allow safe chars in names/service since they're interpolated into a
-- shell command for the `security` CLI. Blocks shell injection.
local function validName(s)
  return type(s) == "string" and s:match("^[%w._-]+$") ~= nil
end

-- Read one secret from the login Keychain. Returns the secret string or nil.
local function fetchSecret(service, name)
  local cmd = "security find-generic-password -s '" .. service ..
              "' -a '" .. name .. "' -w 2>/dev/null"
  local out, ok = hs.execute(cmd)
  if not ok or out == nil or out == "" then return nil end
  out = out:gsub("\n$", "")  -- strip the single trailing newline `security` appends
  if out == "" then return nil end
  return out
end

-- Type a string character-by-character with a small non-blocking delay.
-- Char-by-char avoids the known hs.eventtap.keyStrokes drop/reorder bug on
-- fast bulk input, and the delay is what makes VMs (slow to register keys)
-- reliable. Uses chained timers so the Hammerspoon UI never freezes.
local function typeString(s, delayMs)
  local chars = {}
  for _, c in utf8.codes(s) do chars[#chars + 1] = utf8.char(c) end
  local i = 0
  local function step()
    i = i + 1
    if i > #chars then return end
    hs.eventtap.keyStrokes(chars[i])
    hs.timer.doAfter((delayMs or 0) / 1000, step)
  end
  step()
end

-- Put the secret on the clipboard for a manual ⌘V, then restore the previous
-- clipboard after clearSecs. Used for host password fields that block typing.
local function doPaste(secret, clearSecs)
  local prev = hs.pasteboard.getContents()
  hs.pasteboard.setContents(secret)
  hs.alert.show("Paste ready — press ⌘V (clears in " .. clearSecs .. "s)")
  hs.timer.doAfter(clearSecs, function()
    if hs.pasteboard.getContents() == secret then
      if prev ~= nil then hs.pasteboard.setContents(prev)
      else hs.pasteboard.clearContents() end
    end
  end)
end

-- Fetch + deliver a secret. `flip` swaps the entry's mode (type<->paste),
-- which is how Shift+hotkey works.
local function deliver(entry, flip)
  local secret = fetchSecret(cfg.service, entry.name)
  if not secret then
    hs.alert.show("secretkeys: no Keychain item '" .. entry.name ..
                  "' (service " .. cfg.service .. "). Add it with add-secret.sh")
    return
  end
  local mode = entry.mode or "type"
  if flip then mode = (mode == "type") and "paste" or "type" end
  if mode == "paste" then
    doPaste(secret, cfg.clipboardClearSeconds or 30)
  else
    typeString(secret, cfg.typeDelayMs or 12)
  end
  secret = nil  -- drop the reference promptly
end

local function modString(mods)
  local parts = {}
  for _, m in ipairs(mods or {}) do parts[#parts + 1] = MOD_SYM[m] or m end
  return table.concat(parts)
end

local function clearHotkeys()
  for _, h in ipairs(hotkeys) do h:delete() end
  hotkeys = {}
end

local function bindAll()
  for _, e in ipairs(cfg.entries or {}) do
    if validName(e.name) and type(e.mods) == "table" and type(e.key) == "string" then
      hotkeys[#hotkeys + 1] = hs.hotkey.bind(e.mods, e.key, function() deliver(e, false) end)
      local withShift = {}
      for _, m in ipairs(e.mods) do withShift[#withShift + 1] = m end
      withShift[#withShift + 1] = "shift"
      hotkeys[#hotkeys + 1] = hs.hotkey.bind(withShift, e.key, function() deliver(e, true) end)
    else
      hs.alert.show("secretkeys: skipped bad entry (" .. tostring(e.name) .. ")")
    end
  end
end

local function buildMenu()
  if not menu then menu = hs.menubar.new() end
  menu:setTitle("🔑")
  local items = {}
  for _, e in ipairs(cfg.entries or {}) do
    items[#items + 1] = {
      title = modString(e.mods) .. " " .. e.key .. "   " .. e.name ..
              "  (" .. (e.mode or "type") .. ")",
      disabled = true,
    }
  end
  items[#items + 1] = { title = "-" }
  items[#items + 1] = { title = "⇧ + hotkey  →  toggle type/paste", disabled = true }
  items[#items + 1] = { title = "Reload config", fn = function() M.reload() end }
  menu:setMenu(items)
end

-- Re-read the config and rebind everything. Safe to call repeatedly; keeps the
-- old config if the new one is unreadable/invalid.
function M.reload()
  local new = cfgPath and hs.json.read(cfgPath) or nil
  if not new or type(new.entries) ~= "table" then
    hs.alert.show("secretkeys: can't read " .. tostring(cfgPath) .. " — keeping old config")
    return
  end
  -- Service may be overridden by the SECRETKEYS_SERVICE env var (when set);
  -- otherwise the config value, otherwise the default.
  local svc = os.getenv("SECRETKEYS_SERVICE") or new.service or "secretkeys"
  if not validName(svc) then
    hs.alert.show("secretkeys: invalid service name '" .. tostring(svc) .. "' — keeping old config")
    return
  end
  cfg = new
  cfg.service = svc
  clearHotkeys()
  bindAll()
  buildMenu()
  local n = #cfg.entries
  hs.alert.show("secretkeys: loaded " .. n .. (n == 1 and " entry" or " entries"))
end

function M.start(opts)
  opts = opts or {}
  cfgPath = opts.configPath
  if not cfgPath then
    hs.alert.show("secretkeys: start() needs { configPath = '/path/to/keys.json' }")
    return M
  end
  M.reload()
  if watcher then watcher:stop() end
  -- Watch the containing directory (robust against editors that save atomically).
  local dir = cfgPath:match("^(.*)/[^/]+$") or "."
  watcher = hs.pathwatcher.new(dir, function() M.reload() end)
  watcher:start()
  return M
end

return M
