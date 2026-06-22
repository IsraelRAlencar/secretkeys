# SecretKeys

Global-hotkey password typer for macOS. Bind a hotkey to a secret; it gets
typed into whatever window has focus — **including virtual machines**, where
text expanders like espanso can't work. Secrets live in the macOS **Keychain**
(encrypted), never in this repo.

## Why this instead of espanso

| | espanso | SecretKeys |
|---|---|---|
| Trigger | watches what you type to match an alias | a **global hotkey** captured by the OS |
| Virtual machines | ✗ your keystrokes go to the guest; espanso never sees them | ✓ hotkey is host-level; output is delivered into the guest window |
| Regular web/native fields | ✓ | ✓ |
| Host `type=password` fields | ✗ blocked by macOS Secure Input | ✗ blocked too — use the paste fallback (`⌘V`) |

The VM win is the whole point: a hotkey fires before any app sees it, and the
typed characters flow into the focused window — which, for a VM, is just a
normal window, so the guest receives them as real keystrokes (even in the
guest's own password fields).

## Install

```sh
git clone https://github.com/<you>/secretkeys.git ~/repos/secretkeys
cd ~/repos/secretkeys
cp .env.example .env          # adjust paths if you cloned elsewhere
./setup.sh                    # installs Hammerspoon (if needed), wires it up
```

Then, one time:

1. Open **Hammerspoon** (`/Applications`) and enable launch at login:
   `hs -c "hs.autoLaunch(true)"`
2. **System Settings → Privacy & Security → Accessibility → enable Hammerspoon.**
   Required for synthetic typing — without it, hotkeys fire but nothing types.

## Add a password

```sh
./add-secret.sh my-vpn          # prompts for the secret, input hidden
```

`<name>` must match an entry `name` in `keys.json`. The secret is stored in the
login Keychain under the service in `SECRETKEYS_SERVICE` (default `secretkeys`);
it never touches your shell history. The **first** time a hotkey reads an item,
macOS shows a Keychain dialog — click **Always Allow**.

## Configure hotkeys — `keys.json`

`keys.json` is **gitignored** (it lists your hotkeys + Keychain item names).
Start from the template:

```sh
cp keys.example.json keys.json   # setup.sh does this for you if missing
```

```json
{
  "service": "secretkeys",
  "typeDelayMs": 12,
  "clipboardClearSeconds": 30,
  "entries": [
    { "name": "my-vpn",      "mods": ["ctrl","alt"], "key": "1", "mode": "type"  },
    { "name": "server-root", "mods": ["ctrl","alt"], "key": "2", "mode": "type"  },
    { "name": "bank-portal", "mods": ["ctrl","alt"], "key": "3", "mode": "paste" }
  ]
}
```

- `name` — Keychain item name (stored with `add-secret.sh`).
- `mods` — any of `ctrl`, `alt`, `cmd`, `shift`. `key` — `"1"`, `"a"`, `"f5"`, etc.
- `mode`:
  - `type` — synthetic typing. Use for **VMs** (incl. guest password fields) and regular fields.
  - `paste` — copies to clipboard for a manual `⌘V`, then restores your old clipboard after `clipboardClearSeconds`. Use for **host password fields** that block typing.
- **`Shift` + the hotkey toggles the mode** (`type`↔`paste`) at press time.
- `typeDelayMs` — per-character delay; bump it (20–30) if a VM drops characters.

Editing `keys.json` auto-reloads (or 🔑 menubar → Reload config).

## Environment variables

Set in `.env` (gitignored; copy from `.env.example`). The shell scripts source it.

| var | default | what |
|---|---|---|
| `SECRETKEYS_DIR` | repo dir | where `secretkeys.lua` + `keys.json` live |
| `SECRETKEYS_CONFIG` | `$SECRETKEYS_DIR/keys.json` | config file path |
| `SECRETKEYS_SERVICE` | `secretkeys` | Keychain service name |

> macOS GUI apps launched at login do **not** inherit your shell environment, so
> Hammerspoon won't see these at boot. `setup.sh` therefore bakes the resolved
> paths into `~/.hammerspoon/init.lua` as fallbacks, and `init.lua` still honors
> the env vars when they are set. Nothing machine-specific is committed.

## The one hard limit

Real **`type=password` fields on the host** (Safari password inputs, the macOS
login window) can't be *typed* into — macOS **Secure Input** blocks synthetic
keystrokes for every tool (espanso, Keyboard Maestro, this). Use a `paste`-mode
entry (or `Shift`+hotkey) and press `⌘V` yourself. Inside a VM this limit does
**not** apply — typing works even in the guest's password fields.

## Optional tweaks

- Hide Hammerspoon's hammer menubar icon: add `hs.menuIcon(false)` to `init.lua`.
- Reload without the menu: `hs -c "hs.reload()"`.

## Files

| File | Purpose |
|---|---|
| `secretkeys.lua` | Hammerspoon module: reads config, binds hotkeys, types/pastes |
| `keys.example.json` | template config (copy to `keys.json`) |
| `add-secret.sh` | store/update a secret in Keychain |
| `setup.sh` | install Hammerspoon + wire `~/.hammerspoon/init.lua` |
| `.env.example` | env var template (copy to `.env`) |

## License

MIT — see [LICENSE](LICENSE).
