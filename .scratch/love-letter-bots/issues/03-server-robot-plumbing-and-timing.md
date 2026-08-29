# 3 — Server: robot plumbing and timing

**Effort:** love-letter-bots

**What to build:** the server half of B3/B6/B8 — the "Start with robots"
action, robot turns, and round auto-advance. Also lands the long-open
server/03 decision (idempotent `nextRound`).

**Blocked by:** 1, 2 — needs the `addBots` intent (01) and `robotIntent` (02)

**Status:** resolved

## Scope

- **Start action** — new client→server packet `{ type: 'startWithRobots' }`:
  any seated human may send it while the room is in the lobby; the server
  stamps and applies the engine's `addBots` intent; the existing full-check
  auto-start deals the round. A stale press after start is dropped silently
  (no error banner through legal play). Seats it sends for: every empty seat.
- **Robot turns** — when a Robot seat becomes the turn owner (its
  `turnStarted`) or holds an open `choiceRequired`, the server schedules its
  `robotIntent` after a per-room randomized delay (~0.6–1.2s, B6) — the same
  `setTimeout` pattern as `graceTimer`, always `unref`'d so a pending robot
  turn never holds the process open. When the timer fires, the intent is
  applied through the normal `applyIntentAndBroadcast` path — robots are
  seats, not special actors.
- **Round auto-advance** — at `roundEnded`, after a short beat, the server
  routes a `nextRound` on behalf of a robot seat (the engine needs no
  consent; any robot id works). Rematch is never auto-issued.
- **Resolves server/03** — `nextRound` becomes server-side idempotent: a
  stale human click that races a robot's auto-advance is a silent no-op, never
  surfaced as `no_round_to_start`. (The engine's rejection stays; the server
  decides to swallow.)
- **Structurally socket-less** — robot seats never appear in
  `room.sockets`, never enter `gone`, never fold, never chat. No changes to
  the grace/decay/directory paths (B9, B10, ADR-0010).

## Tests

Server smoke, driving real WS clients:

- Create a room (capacity 4) → `startWithRobots` → every empty seat becomes a
  robot (view flag), the round starts; a second press is silent.
- A full match plays with human-paced robot turns (bounded wall time); rounds
  auto-advance with no human clicks.
- A human-plays-with-robots match reaches `matchEnded`; rematch happens only
  on the human's click and keeps the robot seats.
- 2p human+robot: human `leave` → `roomClosed` (`player_left`); human socket
  drop → grace → fold keeps the round moving, resume restores the seat.

**Status flipped to resolved (2026-03):** implementation and verification are recorded in the commits; the tracker status lagged the commits (see `git log` for the ticket-03 commits).
