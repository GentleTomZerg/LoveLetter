# Love Letter — Godot client

Native Godot 4.x (GDScript) desktop client for Love Letter Online — a second
client on the same JSON-over-WebSocket protocol as the web client. Decisions
live in `DESIGN.md` (G1–G17) and `docs/adr/0013-*` / `docs/adr/0014-*`;
tickets live in `.scratch/love-letter-godot/`.

## Requirements

- Godot 4.x stable (tested on 4.8). Install with Homebrew:
  `brew install --cask godot`
- CLI path: `/Applications/Godot.app/Contents/MacOS/Godot`. The cask may also
  put `godot` on your PATH — if `which godot` finds it, use `godot` instead.

## Commands

```bash
# Import assets and validate the project (headless).
/Applications/Godot.app/Contents/MacOS/Godot --headless --path packages/client-godot --import

# Run the headless test suite (exit 0 = pass, exit 1 = failure).
/Applications/Godot.app/Contents/MacOS/Godot --headless --path packages/client-godot --script res://tests/run.gd

# Open the project in the editor.
/Applications/Godot.app/Contents/MacOS/Godot --editor --path packages/client-godot

# Regenerate the committed protocol fixtures from the real server (rarely needed).
npm run protocol:fixtures --workspace @love-letter/server
```

## Layout

| Path | What |
|---|---|
| `project.godot` | 1920×1080 16:9 stage, `canvas_items` stretch, aspect keep (Godot default), GL Compatibility, main scene `main.tscn` |
| `main.tscn`, `main.gd` | App shell: owns the `Session`, polls it each frame, routes Home vs room |
| `app/` | `prefs.gd` (`user://` settings/identity persistence) and `session.gd` (connection/identity controller) |
| `screens/` | Screen scenes + scripts (`home.tscn` / `home.gd`, `lobby.tscn` / `lobby.gd`, `game.tscn` / `game.gd`) |
| `assets/cards/` | Existing rank-keyed card PNGs, backs, and logo (art unchanged) |
| `assets/fonts/` | Bundled OFL fonts — Cinzel Decorative (display) + Inter (HUD) — with licenses |
| `theme/` | `palette.gd` (oxblood & gold palette) and `court_theme.tres` (`Theme` skeleton) |
| `net/` | Wire protocol packet classes (`packets.gd`) and WebSocket transport (`net.gd`) |
| `game/` | Typed view model + reducer (`view.gd`), ingestion (`view_fold.gd`), card names (`cards.gd`), locale dictionaries (`messages.gd`), log formatting/strip merge (`log_format.gd`), moment grouping + held-draw ledger (`moments.gd`), TableDirector (`table_director.gd`), moment duration budget + base contract (`moment_durations.gd`, `moment_base.gd`) |
| `game/moments/` | Reusable moment `.tscn` pieces (deal, draw, play, discard, reveal, peek, guard, baron, eliminate, round/match banners, token fly) |
| `tests/` | Zero-addon headless runner (`run.gd`), base class (`test_case.gd`), transport stub (`stub_transport.gd`), `test_*.gd` suites |
| `tests/fixtures/` | Server-generated JSON wire fixtures, expected views (TS reducer oracle), and the TS en message dictionary |
| `.godot/`, `builds/` | Gitignored import cache and export artifacts |

## Tests

Each `tests/test_*.gd` extends `tests/test_case.gd` and declares zero-argument
`test_*` methods using `assert_true`, `assert_false`, `assert_eq`, `assert_ne`,
`assert_contains`, and `fail`. The runner discovers every `tests/test_*.gd`
(except `test_case.gd`), runs each test on a fresh instance, prints PASS/FAIL
lines, treats a test with no assertions as a failure, and exits non-zero when
anything fails.
