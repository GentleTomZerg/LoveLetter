# 5 — Core: the strong robot brain (belief-state search)

**Effort:** love-letter-bots

**Type:** task

**What to build:** the `'strong'` kind (ADR-0012, grilling session 2026-08-30): the B4 follow-up revised from "light heuristics" to a belief-state searcher behind the existing `robotIntent` seam — a pure `state → Intent` function, RNG-injected, deterministic under seed. `'random'` stays as the test double; `'strong'` becomes the default brain for every Robot seat.

**Blocked by:** none

**Status:** ready-for-agent

## Scope

- **Belief engine (shared)** — the exact posterior over hidden cards (each opponent's hand, the deck order, the burned card) from public information only: own hand, face-up discards, deck composition, hand sizes, and play-history weights (a card that came and went through a seat isn't still held). Checkable against published belief outputs (the fosskers "Love Letter Tracker" family).
- **2 seats — exact expectimax** — enumerate hidden worlds at their true posterior probability; both seats choose optimally (recursion, "plays to win"); terminal value = P(win the *match*) from the live token state (target 7/5/4, who's leading). On-the-fly memoization; no shipped value table — the published 2p figure (~72% vs random) is a validation anchor, not a dependency.
- **3–4 seats — belief-weighted MCTS** — sample worlds *from the posterior* (never uniform/naive — ADR-0012 consequence), tree-search where all seats pick the tree's best-so-far move; average to expected match-win per move. Time-bounded (~150ms per turn, fail-soft to best-so-far), synchronous, deterministic under seeded rng.
- **Anti-exploitation** — randomize among near-equal moves (seeded rng); never a fully deterministic policy (ADR-0012; the documented Huibers flaw).
- **Peek-delta probe (test-only)** — a hook that swaps the belief engine for the true hidden state, living in core test helpers only; never reachable from server config or protocol (ADR-0009 honesty boundary). Measures how much strength honest play gives up and certifies the belief engine.
- **No surface change** — zero protocol, UI, or pacing change (ADR-0011 stands); the brain only changes which intent `robotIntent` returns. No lobby difficulty picker.

## Tests

- **Belief units** — posterior correctness (counts, play-history weights, burned-card effect), reference-checked against published belief outputs.
- **2-seat ladder** — seeded full-match sim vs `'random'`: target ≈ 72% round-vs-round win (published anchor), match-win ladder at the 7-token target.
- **3–4 seat ladders** — vs `'random'` and vs a rule-core baseline, at both 3 and 4 seats.
- **Invariant corridor** — `'strong'`-vs-`'strong'` seeded full matches through the ticket-04 harness at 2/3/4 seats: no rejected legal intent, no throw, no deadlock.
- **Scenario units** — Baron math, Princess safety, Prince self-v-opponent, Guard guesses from the posterior, King timing, forced-Countess hands.
- **Peek-delta** — same brain in clairvoyant mode at each seat count; record the honest-play delta in this issue on resolution.
- **Determinism** — same seed → same intents; near-equal-move randomization varies only via seed.

## Comments

- Session: `/grill-with-docs` (2026-08-30) — goal "as strong as possible", public info only, opponents assumed to play to win, match-win objective, all seat counts, `'random'` kept as test kind. Research brief at `.scratch/love-letter-bots/research-robot-brain.md`.