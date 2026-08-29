# 2 — Core: `robotIntent` driver (random legal play)

**Effort:** love-letter-bots

**What to build:** the v1 robot brain (B2/B4) — a pure `state → Intent`
function in `core` for a Robot seat's turn, extracting the random picker from
the ticket-04 sim (`packages/core/test/sim.ts`) into `core/src/bot.ts`.

**Blocked by:** none

**Status:** resolved

## Scope

- `robotIntent(state, playerId, rng?): Intent` returns a legal move for the
  given robot seat: a `playCard` on the robot's turn, or a `choice`
  answering its open `pendingChoice`. It never issues `nextRound` or
  `rematch` — round advancement is server-side (B8), rematch is
  human-driven.
- The sim's `randomIntent` folds under/alongside the bot: the sim reuses the
  bot's picker, not the other way around, and the ticket-04 invariant suite
  must pass unchanged (no behavioral delta).
- A `kind` parameter is the seam: `'random'` v1; `'heuristic'` later (B4) —
  same signature, swap the brain.
- Target/rank legality comes from the state, not the rules: pick from
  `pendingChoice.targets` and `namedOptions`; hand index from the robot seat's
  own hand. This is what keeps the driver honest against new rulings.
- RNG is injected (`() => number`, like the engine) — deterministic tests;
  the server supplies its per-room source (B-prose: unseeded in production).

## Tests

- Units per state: each `pendingChoice` kind returns a choice inside
  `pc.targets` (and a Guard rank inside `pc.namedOptions`); a plain turn
  returns an in-hand index; never `nextRound`/`rematch` for any phase.
- Full-match bots-vs-bots sim: drive matches where every seat plays through
  `robotIntent` (seeded RNG, thousands of matches across 2/3/4 seats) — no
  rejected legal intent, no throw, no deadlock, matches always terminate
  (mirrors ticket-04's scale expectations, bounded test runtime).

**Status flipped to resolved (2026-03):** implementation and verification are recorded in the commits; the tracker status lagged the commits (see `git log` for the ticket-02 commits).
