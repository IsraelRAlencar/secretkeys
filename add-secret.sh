#!/usr/bin/env bash
# Store (or update) a secret in the macOS login Keychain for secretkeys.
# The secret is typed at an interactive prompt — it never appears in your
# shell history, in `ps`, or in this script's arguments.
#
#   ./add-secret.sh <name>
#
# <name> must match an entry "name" in keys.json and contain only
# letters, digits, '.', '_', or '-'.
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "$DIR/.env" ]; then set -a; . "$DIR/.env"; set +a; fi
SERVICE="${SECRETKEYS_SERVICE:-secretkeys}"

if [ "$#" -lt 1 ]; then
  echo "usage: $0 <name>" >&2
  echo "       <name> must match an entry in keys.json (chars: A-Z a-z 0-9 . _ -)" >&2
  exit 1
fi

NAME="$1"
if ! printf '%s' "$NAME" | grep -Eq '^[A-Za-z0-9._-]+$'; then
  echo "error: name '$NAME' has illegal characters (allowed: A-Z a-z 0-9 . _ -)" >&2
  exit 1
fi

echo "Storing secret for '$NAME' (Keychain service: $SERVICE)."
echo "You will be prompted for the secret; input is hidden."

# Omitting the value after -w makes `security` prompt interactively (and ask
# you to retype), so the secret never touches the command line. -U updates an
# existing item instead of erroring.
security add-generic-password -a "$NAME" -s "$SERVICE" -U -w

echo "Done. '$NAME' stored/updated in Keychain."
echo "First time the hotkey reads it, click \"Always Allow\" on the Keychain prompt."
