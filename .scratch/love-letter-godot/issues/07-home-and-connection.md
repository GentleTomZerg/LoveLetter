# 7 — Home screen and connection

**Effort:** love-letter-godot

**What to build:** the Home screen in the oxblood & gold theme: server URL,
name, create/join, live open-room directory, and identity auto-resume.

**Blocked by:** 04

**Status:** ready-for-agent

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
