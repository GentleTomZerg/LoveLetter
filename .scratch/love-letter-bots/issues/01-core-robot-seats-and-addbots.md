# 1 — Core: robot seats and the `addBots` intent

**Effort:** love-letter-bots

**What to build:** the engine's half of B3/B7 — a seat can be marked a Robot,
and a server-only intent seats robots to fill the room.

**Blocked by:** none

**Status:** resolved

## Scope

- `PlayerState` gains `robot: boolean` (default `false`; robot seats get
  `true`). It is identity metadata only — play resolution never branches on
  it (ADR-0009 standing contract).
- New server-only intent `{ type: 'addBots', playerId }`, stamped by the
  server like `fold` (the client is never trusted to name itself or its
  kind). For every empty seat, seat a Robot: name from a fixed pool,
  `robot: true`. Legal only in the lobby (phase check like `joinRoom`).
- The room fills to capacity, so the existing full-check auto-start in
  `joinRoom`'s sibling path deals the round — the "Start with robots" button's
  deal moment (B3). No new start logic.
- **Idempotent**: `addBots` with no empty seats is an ok no-op (a
  double-press never errors — part of the no-error-banner contract).
- The robot name pool lives in core as data next to `buildDeck` (deck
  composition is data; robot names are data). Generic invented names only —
  never Love Letter character names (trademark-safe role-titles rule).
- `buildView` / `reduceView` carry `robot` into `PlayerView` — the client
  badge's source of truth (B7).

## Tests

- `addBots` seats every empty seat with distinct pool names and `robot: true`;
  auto-starts (a `roundStarted` event) when the table fills.
- Rejects outside the lobby; idempotent no-op when already full.
- Humans still join freely: `joinRoom` fills a seat a robot hasn't taken; a
  human-seated room with empty seats gets robots only via `addBots`.
- Robot seats flow into views: `PlayerView.robot` true only for robot seats,
  in snapshots and after replay.

**Status flipped to resolved (2026-03):** implementation and verification are recorded in the commits; the tracker status lagged the commits (see `git log` for the ticket-01 commits).
