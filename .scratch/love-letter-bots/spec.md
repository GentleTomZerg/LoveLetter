# Love Letter — Bots (robot players)

**Status:** done — 5/5 tickets resolved (01–05); 05 implements the strong brain (ADR-0012, amended on resolution)

**Type:** spec

**Effort:** love-letter-bots

## Problem Statement

One human on a LAN who wants to practice, or two friends who want to start a
match right now, have no way to fill the table. The engine is stable (ticket
04 proved random legal play end-to-end), so the Q4 "bots later" deferral has
arrived. Robots must be honest, invisible-to-the-rules seats — the engine is
the single source of truth, and nothing about a robot may leak through the
protocol (ADR-0009, ADR-0010; decision set B1–B10 in DESIGN.md).

## Solution

- **Headless driver in `core`** — `robotIntent(state, playerId, rng?)` is a
  pure state→intent function; a Robot is a seat whose intents are minted
  server-side and applied through the engine exactly like a human's (B2,
  ADR-0009). Kind `'random'` v1 (reusing the ticket-04 sim picker, extracted
  into `core/src/bot.ts`); `'heuristic'` is an immediate follow-up (B4).
- **Entry is a lobby action** — a "Start with robots" action (any seated
  human, lobby only) maps to a server-only `addBots` engine intent that seats
  a Robot per empty seat; the existing full-check auto-start deals the round
  (B3, ADR-0010). No robot-count picker: robot count = seats humans didn't
  take. Rooms always start full, so the capacity-based token target
  (7/5/4) is never at odds with the table size.
- **Server owns timing** — robot turns ride a per-room randomized delay
  (~0.6–1.2s, B6); at `roundEnded` robots auto-advance after a beat (B8);
  rematch stays human-driven. Stale human `nextRound` clicks are a silent
  no-op, never an error banner — this is the server/03 decision, landing here.
- **Robots are seats like any other** — they have no socket, so grace, fold,
  "gone", and chat never apply; room decay and directory rules are unchanged
  (B9, B10, ADR-0010).
- **Always labeled** — `PlayerState.robot` + a fixed name pool in core;
  `PlayerView.robot` drives the client's robot marker (B7). Names are generic
  invented names, never Love Letter character names (trademark-safe naming).

## Standing contracts

- **The engine is the single source of truth** — robot intents go through
  `apply` like any intent (ADR-0009); nothing in the engine special-cases
  robots in play resolution.
- **Robots never enter Grace** — structurally socket-less (ADR-0010); the
  grace/fold subsystem must not need to know robots exist.
- **No error banner through legal play** — a stale human click against a
  robot's auto-advance is dropped, not surfaced.
- **Trademark-safe naming** — robot names and the "robot" label only; no
  character names, matching the deck's role titles.
- **ADR-0004** — new strings ("Start with robots", the robot label) exist in
  every locale; zh completeness is a compile error.

## Tickets

| # | Ticket | Blocked by | Status |
|---|---|---|---|
| 01 | core-robot-seats-and-addbots | — | resolved |
| 02 | core-robotintent-driver | — | resolved |
| 03 | server-robot-plumbing-and-timing | 01, 02 | resolved |
| 04 | client-lobby-button-and-robot-badge | 01, 03 | resolved |
| 05 | core-strong-brain | — | resolved |

## Remaining scope

- **Strong brain** (B4 revised — issue 05, ADR-0012) — the `'strong'` kind:
  belief-state search, replacing the original "light heuristics" plan —
  belief-weighted MCTS at every seat count with an exhaustive exact 1-ply
  root at 2 seats, match-win objective, public-information-only reasoning
  with a test-only peek-delta probe (ADR-0012 amended on resolution).
- **Mid-match human takeover** (B5) — explicitly not v1: seat-transfer is
  engine surgery (hand custody, pending-choice abandonment, privacy through
  the swap). Revisit only if playtesting asks.
- **Configurable pacing** (B6) — a "fast mode" toggle, trivial later.
- **Protocol-level robot e2e harness** (ADR-0009 note) — a synthetic WS
  client useful as a *test tool*, not the feature.

## Testing strategy

- **Core (Vitest)** — `addBots` unit suites; `robotIntent` units per
  pending-choice kind and hand state; full-match bots-vs-bots sim runs
  through the ticket-04 harness (seeded, thousands of matches, no
  throw/deadlock).
- **Server smoke** — boots the real server; drives a real WS client into a
  room with robots: start button → robots seat → human-paced robot turns →
  round auto-advance without clicks → stale nextRound silent → rematch stays
  human → human leaves a 2p robot room (`roomClosed`), human drops (grace
  resume still works).
- **Client ui-smoke** — button present in the lobby with an empty seat,
  absent when full/started; robot marker and names render in both locales.