# 8 — Lobby and robots

**Effort:** love-letter-godot

**What to build:** the lobby screen for a room's lobby phase — seats, room
code/copy, invite text, auto-start when full, and Start with robots.

**Blocked by:** 07

**Status:** ready-for-agent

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
