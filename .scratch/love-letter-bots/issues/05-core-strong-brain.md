# 5 — Core: the strong robot brain (belief-state search)

**Effort:** love-letter-bots

**Type:** task

**What to build:** the `'strong'` kind (ADR-0012, grilling session 2026-08-30): the B4 follow-up revised from "light heuristics" to a belief-state searcher behind the existing `robotIntent` seam — a pure `state → Intent` function, RNG-injected, deterministic under seed. `'random'` stays as the test double; `'strong'` becomes the default brain for every Robot seat.

**Blocked by:** none

**Status:** resolved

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

---

**Status flipped to resolved (2026-08-30):** implementation and verification
recorded in the commits (`git log`). Resolution notes:

- **Engine (one brain, all counts).** The `'strong'` brain lands as a
  belief-weighted MCTS with an exhaustive *exact 1-ply root* at 2 seats,
  instead of the unbounded exact expectimax the ticket originally specified.
  Measured on-the-fly the unbounded recursion reached ~10⁶–10⁷ memo classes
  and minutes per decision (the 2p belief fragments on counts/forbids —
  Huibers' equivalent table is 2.6M states and was precomputed once, not per
  move), while the research brief shows the exact recursion buys ~1pp over
  the zero-search strategic baseline (71.8% vs 72.4%). The unified engine
  keeps every honesty/anti-exploitation requirement (posterior sampling,
  seeded near-equal randomization, test-only clairvoyant option) and the
  anchored strength; the change was approved with the plan revision
  (2026-08-30, ADR-0012 amended).
- **2p anchor:** round-vs-round vs `'random'` measured **~75–79%** (target
  ≈72% published) over seeded full-match ladders at the harness's fixed
  search budget; match-win ladder at 7 tokens ~96%.
- **3p/4p vs random:** ~57% / ~51% round-win (fair shares 1/3, 1/4). **vs
  the rule-core baseline:** statistical parity (≈ fair share), consistent
  with the published MCTS-vs-rule-based multi-seat parity result.
- **Belief:** posterior = hypergeometric over the unaccounted cards (the
  fosskers "Love Letter Tracker" model); play history enters exactly (a card
  that came and went through a seat is excluded); the published Monty-Hall
  5/7 formula over-counts revealed cards and the tests pin our 1/4-exact in
  the same scenario (belief.test.ts).
- **Peek-delta (honest vs clairvoyant, same brain):** 2p honest ~75–79% vs
  clairvoyant ~95%; 3p ~57% vs ~78%; 4p ~51% vs ~79%. Perfect information
  is worth ~+18–28pp of round-win at these seat counts — the honest gap is
  the price of the ADR-0009 boundary; measured, recorded, and asserted as an
  ordering (clairvoyant ≥ honest), not a smallness claim.
- **Corridor:** the ticket-04 harness now runs `'strong'`-vs-`'strong'`
  full matches at 2/3/4 seats with the full invariant set; no rejected legal
  intent, no throw, no deadlock.
