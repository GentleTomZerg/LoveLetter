# 11 — Reconnect and macOS export

**Effort:** love-letter-godot

**What to build:** the socket-drop/reconnect experience, the macOS export
build, and the end-to-end playtest.

**Blocked by:** 10

**Status:** resolved

## Scope

- Reconnect UX: socket drop while seated shows connection status/grace
  ("reconnecting…"), `playerGone`/`playerBack` away badges on seats, auto
  resume on reconnect with stored `playerId` and the last applied event id
  (snapshot + missed events folded without double-apply), clean fallback to
  Home when the room is gone; deliberate `leave` never auto-resumes.
- macOS export preset (unsigned `.app`, zipped artifact in `builds/`, not
  committed): app name/icon (from `logo.png`), default window size 16:9
  resizable with minimum size, macOS desktop category; README section with
  the friend-facing instructions (unzip, right-click → Open, connect to the
  server URL / tunnel URL; web client as fallback).
- End-to-end playtest against the real server: two Godot clients or Godot +
  web browser; room directory, lobby with robots, full match, chat, grace
  reconnect mid-match, leave/roomClosed, reduced motion toggle, click/Space
  skip, export launch on a clean macOS user account.
- Fix any issues found and record the playtest result on this ticket.

## Tests

- Headless: resume fold with fixtures (lastEventId semantics, snapshot +
  replay), identity persistence and clearing.
- Manual: reconnect mid-match keeps the seat and hand; export launches on
  another Mac with right-click → Open; full match vs a web-client friend.

## Comments

- **2026-12-25 (note from ticket 02)** — Godot 4.8's `WebSocketPeer` can drop a data packet that arrives in the same poll as a close frame: observed against the real server, which sends `roomClosed` and calls `ws.close()` immediately, the browser/Node client receives `roomClosed` but Godot sees only a close (probe with raw `WebSocketPeer` lost a `nextRound` packet sent right before close). `Net.poll()` drains buffered packets before reporting the close, but ticket 11 must not assume `roomClosed` always arrives. Planned fallback: on an unexpected disconnect while seated, reconnect a fresh socket and send `resume {playerId, lastEventId}`; `no_seat_found` proves the room is gone → show the closed notice / return Home.


## Comments

- **2026-12-26** — implemented reconnect/export: `app/session.gd` auto-reconnects on an unexpected drop while seated (keeps the view, status `connecting` + `reconnecting`, resumes with stored `playerId` and `last_event_id`, ignores the snapshot on the kept view and folds missed events without double-apply; failed resume clears identity/state and falls back to Home; deliberate `leave` never resumes); `screens/game.gd` shows the `reconnecting…` banner, locks input while away, and renders `playerGone`/`playerBack` away badges; `export_presets.cfg` adds the unsigned macOS preset (logo icon, Games category, `builds/` output), `project.godot` sets the logo icon, `main.gd` sets the 16:9 window title/min size, `scripts/export_macos.sh` builds/zip the artifact, and README has friend-facing unzip/right-click-Open/server-URL/tunnel/web-fallback instructions. Headless tests: `tests/test_reconnect.gd` (fixture resume with lastEventId 32 → replay 33–36 without double-apply, failed resume fallback, leave never resumes, game banner + away badges) and `tests/test_export_preset.gd` (preset/settings/README guard). Godot suite: 150 passed (after adding the in-flight reconnect-attempt guard test); TS `npm test` (196 core/client + 3 server) and `npm run typecheck` pass. `export_presets.cfg` is accepted by Godot 4.8; the actual `.app` export needs the matching export templates installed on the machine (none present here).

- **2026-12-26 (playtest)** — automated headless Godot client against the real Node server (`ws://localhost:3001/ws`, real `Net`/`Session`): connected, created a 2-seat room, `startWithRobots`, full match vs the strong robot (9 rounds, final tokens 2–7), sent and echoed chat, simulated a mid-match socket drop and auto-reconnected with `lastEventId` (kept view, no double-apply), advanced rounds, reached `matchEnded`, then intentional `leave` returned Home with the stored identity cleared. Found and fixed one real bug during the playtest: the auto-reconnect loop recreated the `WebSocketPeer` every poll while it was still CONNECTING; `session.gd` now waits on an in-flight attempt (`_connect_in_flight`) and `tests/test_reconnect.gd` guards it. Remaining manual-only checks (need a display / installed export templates): visual moment motion in the editor, two-client GUI playtest, and launching the exported `.app` on a clean macOS account.
