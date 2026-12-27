#!/usr/bin/env bash
# Friendly wrapper around the Godot CLI for the Love Letter Godot client.
# Usage: bash scripts/godot.sh <client|editor|test|import|export|scene> [scene] [args...]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$ROOT/packages/client-godot"

GODOT_BIN="${GODOT:-}"
if [[ -z "$GODOT_BIN" ]]; then
  if command -v godot >/dev/null 2>&1; then
    GODOT_BIN="$(command -v godot)"
  elif [[ -x "/Applications/Godot.app/Contents/MacOS/Godot" ]]; then
    GODOT_BIN="/Applications/Godot.app/Contents/MacOS/Godot"
  else
    echo "error: Godot 4.x not found. Install with: brew install --cask godot" >&2
    echo "       (or set GODOT=/path/to/Godot)" >&2
    exit 1
  fi
fi

cmd="${1:-client}"
shift || true

_import_project() {
  local log
  log="$(mktemp -t love-letter-godot-import.XXXXXX)"
  if ! "$GODOT_BIN" --headless --path "$PROJECT" --import >"$log" 2>&1; then
    echo "Godot asset import failed:" >&2
    cat "$log" >&2
    rm -f "$log"
    exit 1
  fi
  rm -f "$log"
}

case "$cmd" in
  import)
    _import_project
    ;;
  test)
    _import_project
    "$GODOT_BIN" --headless --path "$PROJECT" --script res://tests/run.gd "$@"
    ;;
  editor)
    _import_project
    "$GODOT_BIN" --editor --path "$PROJECT" "$@"
    ;;
  client|run|play)
    _import_project
    "$GODOT_BIN" --path "$PROJECT" "$@"
    ;;
  scene)
    scene_path="${1:-}"
    if [[ -z "$scene_path" ]]; then
      echo "Usage: bash scripts/godot.sh scene <res://path/to/scene.tscn> [args...]" >&2
      exit 2
    fi
    shift || true
    _import_project
    "$GODOT_BIN" --path "$PROJECT" "$scene_path" "$@"
    ;;
  export)
    platform="${1:-macos}"
    if [[ $# -gt 0 ]]; then shift; fi
    case "$platform" in
      macos) GODOT="$GODOT_BIN" bash "$PROJECT/scripts/export_macos.sh" "$@" ;;
      windows) GODOT="$GODOT_BIN" bash "$PROJECT/scripts/export_windows.sh" "$@" ;;
      *) echo "Usage: bash scripts/godot.sh export <macos|windows>" >&2; exit 2 ;;
    esac
    ;;
  *)
    echo "Usage: bash scripts/godot.sh <client|editor|test|import|export|scene>" >&2
    exit 2
    ;;
esac
