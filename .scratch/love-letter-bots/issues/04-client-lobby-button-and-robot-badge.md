# 4 — Client + i18n: start button and robot badge

**Effort:** love-letter-bots

**What to build:** the two client surfaces of B3/B7 — the lobby "Start with
robots" action and the always-labeled robot seats.

**Blocked by:** 1, 3 — needs the `robot` view flag (01) and the
`startWithRobots` packet (03)

**Status:** resolved

## Scope

- **Lobby** — a "Start with robots" action visible to any seated human while
  the room is in the lobby with at least one empty seat; hidden once the
  room is full or started. Fire-and-forget `startWithRobots` (the server
  enforces the guards).
- **Game table** — robot seats render the robot marker alongside the robot's
  pool name (B7), driven by `robot` on `PlayerView` (the source of truth —
  snapshots and replay both carry it). Human seats are unchanged.
- **Locale (ADR-0004)** — the button label and the robot label/name
  treatment across every locale; zh completeness is a compile error. The
  robot name pool itself never ships as display strings.

## Tests

Client ui-smoke:

- Button present in the lobby with an empty seat; absent when full or
  started; a press starts the room and seats robots.
- Robot seats show the marker and their pool names in both locales; human
  seats render exactly as before.
- After the room starts, robot turns play through (paced) and round
  auto-advance does not require the human to click.

**Status flipped to resolved (2026-03):** implementation and verification are recorded in the commits; the tracker status lagged the commits (see `git log` for the ticket-04 commits and ADR-0011 for the follow-up pacing decision).
