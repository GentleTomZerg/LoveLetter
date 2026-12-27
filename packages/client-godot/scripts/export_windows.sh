#!/usr/bin/env bash
# Build the unsigned Windows .exe into builds/windows/ and zip it into builds/ (not committed).
# Requires the Godot 4.x export templates installed for the matching engine.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
if ! command -v "$GODOT" >/dev/null 2>&1 && [ ! -x "$GODOT" ]; then
  GODOT="godot"
fi
mkdir -p builds/windows
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release "Windows Desktop" "builds/windows/LoveLetter.exe"
rm -f "builds/LoveLetter-Windows.zip"
(cd builds/windows && zip -q -r "../LoveLetter-Windows.zip" .)
echo "Wrote builds/LoveLetter-Windows.zip"
