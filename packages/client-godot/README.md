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

From the repo root, the npm wrappers resolve the Godot binary automatically:

```bash
npm run server       # start the game server on :3001
npm run godot        # launch the Godot desktop client (alias: godot:client)
npm run godot:dev    # launch server + Godot client together
npm run godot:test   # run the headless test suite
npm run godot:editor # open the project in the Godot editor
npm run godot:import # re-import assets
npm run godot:export # unsigned macOS .app zip into builds/
npm run godot:export:windows # unsigned Windows .exe zip into builds/

# Regenerate the committed protocol fixtures from the real server (rarely needed).
npm run protocol:fixtures --workspace @love-letter/server
```

Raw Godot commands (if you prefer the CLI directly):

```bash
# Import assets and validate the project (headless).
godot --headless --path packages/client-godot --import

# Run the headless test suite (exit 0 = pass, exit 1 = failure).
godot --headless --path packages/client-godot --script res://tests/run.gd

# Open the project in the editor.
godot --editor --path packages/client-godot
```

## Notes

- **Localization** — the client speaks English and Simplified Chinese (`EN/中文` chip on Home, Language row in the Settings sheet). The locale auto-detects from `OS.get_locale()` on first launch and a manual choice persists in `user://`. Chinese glyphs come from bundled OFL Noto fallbacks (see `theme/fonts.gd` and ADR-0015); rerun `python3 scripts/build_cjk_fonts.py` (needs `pip install fonttools`) if new copy uses characters outside GB2312.
- **Screens** — "the table before the deal": Home Foyer (rose hero), Lobby Table set (seats at game positions), Game Heart hub (shared kitty at table centre, 2/3/4 seat ring), unified right-hand Chronicle | Chat drawer, felt verdicts + parchment leave confirm. Decisions G18–G24 in `DESIGN.md`.
- **Card moments** — Draw A hold-and-land, Action C hub sentence (`<Actor> [card] → <Target>`), Guard A claim at the accused seat, Baron B verdict at the loser's seat, Elimination B candle-dies, and double-click-to-play (no Play chip). Decisions G25–G31, ADR-0016.
- **Sound** — CC0 medieval theme (RandomMind *Minstrel Dance*) plus per-moment cue stings for draw / play / discard / reveal / out, and round / match win-lose verdicts. `Music` and `Sound effects` ink checks live in the parchment Settings sheet and persist in `user://`; source/provenance in `assets/audio/CREDITS.md`. Decision G32 in `DESIGN.md`.
- **Narration speed** — the Settings sheet's **Narration speed** inscription switches card-moment playback between Slow (0.6×), Normal (1×) and Fast (1.4×), persisted in `user://`; clicking or Space still skips the current moment. Decision G33 in `DESIGN.md`.
- **Prototypes** — `npm run godot:redesign` opens the throwaway redesign prototype (keys `1`–`4` surfaces, `H` hero art, `L` locale), `npm run godot:audio` the audio audition prototype, and `npm run godot:anim` the card-moment animation prototype. See `prototype/README.md`.

## Layout

| Path | What |
|---|---|
| `project.godot` | 1920×1080 16:9 stage, `canvas_items` stretch, aspect keep (Godot default), GL Compatibility, main scene `main.tscn` |
| `main.tscn`, `main.gd` | App shell: owns the `Session`, polls it each frame, routes Home vs room |
| `app/` | `prefs.gd` (`user://` settings/identity persistence), `session.gd` (connection/identity controller), and `audio.gd` (theme + cue manager) |
| `screens/` | Screen scenes + scripts (`home.tscn` / `home.gd`, `lobby.tscn` / `lobby.gd`, `game.tscn` / `game.gd`) and the parchment `settings_sheet.gd` |
| `assets/cards/` | Existing rank-keyed card PNGs, backs, and logo (art unchanged) |
| `assets/audio/` | Chosen CC0 theme loop + cue stings with `CREDITS.md` (source URLs) |
| `assets/fonts/` | Bundled OFL fonts — Cinzel Decorative (display) + Inter (HUD), plus Noto Serif SC Bold / Noto Sans SC Medium CJK fallback subsets — with licenses |
| `theme/` | `palette.gd` (oxblood & gold palette), `fonts.gd` + `display_font.tres` / `hud_font.tres` (Latin faces with bundled CJK fallbacks), `court_theme.tres` (`Theme`), `seat_layout.gd` (shared 1920×1080 ring/hub coordinates), borderless controls (`lit_button.gd`, `seal_button.gd`, `code_entry.gd`, `check_mark.gd`), `hero_art.gd` (code-drawn rose hero), `table_drawer.gd` (non-modal Chronicle/Chat drawer), `verdict_backdrop.gd`, plus older court widgets (`court_style.gd`, `court_backdrop.gd`/shader, `ornate_frame.gd`, `table_surface.gd`, `token_seals.gd`, `seat_medallion.gd`) |
| `net/` | Wire protocol packet classes (`packets.gd`) and WebSocket transport (`net.gd`) |
| `game/` | Typed view model + reducer (`view.gd`), ingestion (`view_fold.gd`), card names EN+ZH (`cards.gd`), locale dictionaries EN+ZH + Godot extras (`messages.gd`), log formatting/strip merge (`log_format.gd`), moment grouping + held-draw ledger (`moments.gd`), pure table interaction state (`interaction.gd`), TableDirector (`table_director.gd`), moment duration budget + base contract (`moment_durations.gd`, `moment_base.gd`) |
| `game/moments/` | Reusable moment `.tscn` pieces (deal, draw, play, discard, reveal, peek, guard, baron, prince, king, eliminate, round/match banners, token fly) |
| `scripts/` | `export_macos.sh` (unsigned `.app` + zip into gitignored `builds/`) and `build_cjk_fonts.py` (regenerates the bundled Noto CJK subsets from google/fonts via fonttools) |
| `tests/` | Zero-addon headless runner (`run.gd`), base class (`test_case.gd`), transport stub (`stub_transport.gd`), moment stub (`stub_moment.gd`), `test_*.gd` suites |
| `tests/fixtures/` | Server-generated JSON wire fixtures, expected views (TS reducer oracle), and the TS message/card dictionaries in `messages-en.json` / `messages-zh.json` |
| `.godot/`, `builds/` | Gitignored import cache and export artifacts |

## Tests

Each `tests/test_*.gd` extends `tests/test_case.gd` and declares zero-argument
`test_*` methods using `assert_true`, `assert_false`, `assert_eq`, `assert_ne`,
`assert_contains`, and `fail`. The runner discovers every `tests/test_*.gd`
(except `test_case.gd`), runs each test on a fresh instance, prints PASS/FAIL
lines, treats a test with no assertions as a failure, and exits non-zero when
anything fails.

## Exporting for friends (macOS / Windows)

The project ships export presets (`export_presets.cfg`) for macOS and Windows.
The zipped artifacts live in `builds/` and are gitignored — never commit builds.

1. Install the Godot 4.x export templates for your engine version
   (Editor → Manage Export Templates, or `brew install --cask godot` plus the
   matching templates download).
2. Build and zip the platform you need:

   ```bash
   # macOS — writes packages/client-godot/builds/LoveLetter-macOS.zip
   packages/client-godot/scripts/export_macos.sh

   # Windows — writes packages/client-godot/builds/LoveLetter-Windows.zip
   packages/client-godot/scripts/export_windows.sh
   ```

   Or from the repo root: `npm run godot:export` / `npm run godot:export:windows`.

The Windows build is a single unsigned `LoveLetter.exe` (embedded PCK,
64-bit x86). Cross-exporting from macOS works; the default Godot icon is used
because `application/modify_resources` is off. Set it to `true` and configure
`rcedit` in Godot's editor settings if you want the game logo and version
metadata baked into the `.exe`.

### Sending it to a friend

**macOS:**

1. Send `LoveLetter-macOS.zip` and unzip it.
2. Right-click `Love Letter.app` → **Open**, then confirm **Open** (it is
   unsigned, so the first launch needs this instead of a double-click).

**Windows:**

1. Send `LoveLetter-Windows.zip` and unzip it.
2. Run `LoveLetter.exe`. Windows SmartScreen may warn about an unknown
   publisher — **More info** → **Run anyway** (it is unsigned).

**Both platforms:**

3. Start the server (`npm run dev` or the tunnel command), and in the app's
   Home screen enter the server URL — for a local LAN server that is
   `ws://<your-mac-ip>:3001/ws`; for a cloudflared tunnel use the `https://`
   tunnel link (the app converts it to `wss://…/ws` automatically).
4. Enter a name, then create a room, join an open table from the directory,
   or join by the 4-letter code.

The web client remains the zero-install fallback: open the server URL in a
browser and play from there.
