#!/usr/bin/env bash
# One-time setup: install Hammerspoon (if missing) and wire it to load
# secretkeys. Paths/service come from env vars (see .env.example) with
# sensible fallbacks so it works out of the box.
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Load local machine config if present (gitignored).
if [ -f "$DIR/.env" ]; then set -a; . "$DIR/.env"; set +a; fi

SECRETKEYS_DIR="${SECRETKEYS_DIR:-$DIR}"
SECRETKEYS_CONFIG="${SECRETKEYS_CONFIG:-$SECRETKEYS_DIR/keys.json}"
SECRETKEYS_SERVICE="${SECRETKEYS_SERVICE:-secretkeys}"

HS_DIR="$HOME/.hammerspoon"
INIT="$HS_DIR/init.lua"

# 1. Install Hammerspoon if missing.
if [ ! -d "/Applications/Hammerspoon.app" ]; then
  if command -v brew >/dev/null 2>&1; then
    echo "Installing Hammerspoon via Homebrew..."
    brew install --cask hammerspoon
  else
    echo "Homebrew not found. Install Hammerspoon from https://www.hammerspoon.org" >&2
    exit 1
  fi
else
  echo "Hammerspoon already installed."
fi

# 2. Create your personal keys.json from the example if it doesn't exist.
if [ ! -f "$SECRETKEYS_CONFIG" ]; then
  cp "$SECRETKEYS_DIR/keys.example.json" "$SECRETKEYS_CONFIG"
  echo "Created $SECRETKEYS_CONFIG from keys.example.json — edit it to taste."
fi

# 3. Wire ~/.hammerspoon/init.lua.
# GUI apps launched at login do NOT inherit your shell env, so we bake the
# resolved paths in as fallbacks but still honor the env vars when present.
mkdir -p "$HS_DIR"
if [ -f "$INIT" ] && grep -q "secretkeys" "$INIT"; then
  echo "init.lua already references secretkeys — leaving it as-is (edit $INIT to re-point)."
else
  cat >> "$INIT" <<EOF

-- secretkeys (managed by $SECRETKEYS_DIR/setup.sh)
local SK_DIR = os.getenv("SECRETKEYS_DIR") or "$SECRETKEYS_DIR"
local SK_CFG = os.getenv("SECRETKEYS_CONFIG") or (SK_DIR .. "/keys.json")
dofile(SK_DIR .. "/secretkeys.lua").start({ configPath = SK_CFG })
require("hs.ipc")
EOF
  echo "Added secretkeys loader to $INIT"
fi

cat <<EOF

Setup done. Next:
  1. Open Hammerspoon; enable launch at login:  hs -c "hs.autoLaunch(true)"
  2. System Settings > Privacy & Security > Accessibility > enable Hammerspoon.
  3. Add a secret:  ./add-secret.sh <name>   (name must match a keys.json entry)
  4. Press its hotkey. First Keychain read -> click "Always Allow".

Resolved config:
  SECRETKEYS_DIR     = $SECRETKEYS_DIR
  SECRETKEYS_CONFIG  = $SECRETKEYS_CONFIG
  SECRETKEYS_SERVICE = $SECRETKEYS_SERVICE
EOF
