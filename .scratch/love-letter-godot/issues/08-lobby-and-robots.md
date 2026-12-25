# 8 — Lobby and robots

**Effort:** love-letter-godot

**What to build:** the lobby screen for a room's lobby phase — seats, room
code/copy, invite text, auto-start when full, and Start with robots.

**Blocked by:** 07

**Status:** resolved

## Scope

- Lobby UI in the oxblood & gold theme: room code with a Copy button
  (`DisplayServer.clipboard_set`) and invite text (URL/code), card-back seat
  placeholders filling in seat order with player names and robot markers,
  capacity/seat count, current player's seat highlighted.
- Actions: Start with robots (`startWithRobots`; silent on stale press),
  Leave (`leave`; clears identity and returns Home).
- Transition to Game when the engine deals a round (`phase === 'round'`) —
  driven by folded view, no special-case navigation event.
- Error handling via wire codes; roomClosed returns to Home with notice.

## Tests

- Headless controller tests: start-with-robots sends the packet, stale press
  is silent, full lobby auto-starts into the round phase.
- Manual: create a room, join with another client, fill seats and watch
  auto-start; start with robots from an empty table.


## Comments

- **2026-12-26** — implemented: `app/session.gd` gained `start_with_robots()` (silent stale press), `next_round()`, `rematch()`, `play_card()`, `send_choice()`, `send_chat()`, plus chat/chatLog/playerGone/playerBack state and arrival stamps; fixed `_on_hello` to bind `_fold.self_id` so events fold through the session. `screens/lobby.tscn` + `screens/lobby.gd` render room code, copy code/invite (`DisplayServer.clipboard_set`), card-back placeholders filling in seat order, self highlight, robot/away/you badges, capacity status, Start with robots, Leave, and translated wire errors; `main.gd` routes Home → Lobby → Game shell from the folded phase. Tests: `tests/test_session.gd` (start-with-robots, stale press silent, full lobby auto-start) and `tests/test_lobby.gd` (render/markers/leave/invite URL). Godot suite: 124 passed. Manual two-client lobby playtest remains for ticket 11.
