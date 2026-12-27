#!/usr/bin/env bash
# Build the unsigned macOS .app and zip it into builds/ (not committed).
# Requires the Godot 4.x export templates installed for the matching engine.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}"
if ! command -v "$GODOT" >/dev/null 2>&1 && [ ! -x "$GODOT" ]; then
  GODOT="godot"
fi
mkdir -p builds/macOS
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release "macOS" "builds/macOS/Love Letter.app"
rm -f "builds/LoveLetter-macOS.zip"
ditto -c -k --keepParent "builds/macOS/Love Letter.app" "builds/LoveLetter-macOS.zip"
echo "Wrote builds/LoveLetter-macOS.zip"
