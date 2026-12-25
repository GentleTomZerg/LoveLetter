# 7 — Home screen and connection

**Effort:** love-letter-godot

**What to build:** the Home screen in the oxblood & gold theme: server URL,
name, create/join, live open-room directory, and identity auto-resume.

**Blocked by:** 04

**Status:** resolved

## Scope

- `Session`/connection controller: open WebSocket to the configured URL
  (default `ws://localhost:3001/ws`, persisted last-used in `user://`),
  request `roomList` on connect, handle `hello`/`snapshot`/`roomClosed`/`error`
  and connection status; persisted player name.
- On launch: if a stored `playerId` exists, send `resume {playerId,
  lastEventId: -1}` and land in the room on success; on failure clear the
  stored identity and show Home. Intentional leave clears stored identity.
- Home UI: game logo, name field, server URL field (editable), Create room
  with capacity 2–4, Join by code, live open-room directory (open rooms
  newest-first, clickable to join; updates on `roomList` pushes), error
  banner from wire codes (translated).
- Reduced-motion setting stored in `user://` (toggle surfaced in settings/Home)
  wired to the director flag later.
- Headless tests for the session controller with the transport stubbed:
  URL normalization, resume success/failure, room-list update, identity
  clearing on leave.

## Tests

- Stored identity resumes on launch; gone room falls back to Home with no
  stuck state.
- Directory lists open rooms live and removes them when they fill/start.
- Leave clears stored identity and returns to Home.


## Comments

- **2026-12-25** — implemented: `app/prefs.gd` (`user://settings.cfg` persistence for player name, last-used server URL, playerId identity, and reduced-motion), `app/session.gd` (transport controller: URL normalization, connect + `roomList` request, auto-`resume {playerId, lastEventId: -1}`, resume-failure identity clearing, live `roomList` updates, `leave`/`roomClosed` identity clearing and fresh Home socket, connection status/retry), `screens/home.tscn` + `screens/home.gd` (logo, name, editable server URL, create with capacity 2–4, join by code, live newest-first directory, translated wire error banner, reduced-motion toggle), and `main.tscn` + `main.gd` app shell (polls the session, routes Home vs room placeholder until ticket 08). Added Godot-only UI strings in a separate `EN_EXTRA` table so the TS dictionary parity fixture stays exact. Headless tests: `tests/test_session.gd` (stub transport: URL normalization/persistence, resume success/failure, directory updates, leave/roomClosed clearing, create/join, disconnect/retry) and `tests/test_home.gd` (scene binding, directory render, create action, main scene); suite: 88 passed, 10891 assertions.
