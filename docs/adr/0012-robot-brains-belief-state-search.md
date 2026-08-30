# Robot brains: belief-state search (public info, layered exact/sampled)

The robot brain decision B4 was revised from "light heuristics" to a strong belief-state searcher (grilling session 2026-08-30): each Robot seat's intents come from a shared **belief** over the hidden cards — built strictly from public information (own hand, face-up discards, deck composition, play-history weights) — and that belief is searched **exactly at 2 seats** (expectimax: 2-player Love Letter is effectively solved) and by **belief-weighted MCTS at 3–4 seats** (worlds sampled from the posterior, ~150ms per-turn budget), maximizing **match-win probability** from the live token state, with near-equal moves randomized (seeded RNG) against exploitation. A clairvoyant "peek" mode exists as a **test-only probe** to measure what honesty costs; it can never be reached from server config or protocol. `'strong'` is the default brain for every Robot seat; `'random'` survives as a test double and a future easy knob. Zero protocol, UI, or pacing change — ADR-0011 stands.

## Considered Options

- **Light heuristics (B4 as originally written)** — rejected once the goal sharpened to "as strong as possible": the rule core reaches ~72% vs random at 2p (published figure), but belief-plus-search is stronger at every seat count behind one shared engine.
- **Uniform belief-weighted MCTS at every count** — simpler, but leaves strength on the table at 2p where exact play is cheap; published naive MCTS at 2p measured only 52.6% vs random.
- **Capped exact-belief expectimax everywhere** — at 4 seats the depth cap quietly becomes heuristics anyway, for far more complexity and validation risk.
- **Peeking at hidden hands** — rejected: honest play is the point of a practice partner, and the peek-delta probe measures how much honest play gives up (research suggests the gap is small).

## Consequences

- The brain is invisible to the protocol and UI — it only changes which intent `robotIntent` returns; narration pacing is untouched.
- The correctness risk is the **belief, not the search**: world sampling must come from the posterior — naive state sampling made a public bot lose 0–11% vs random.
- Validation: seeded match-win ladder vs `'random'` at 2/3/4 seats anchored to the published 2p figure (~72%), the peek-delta probe, and scenario units; the ticket-04 invariant sim gains `'strong'`-vs-`'strong'` runs.
- Per-turn compute is a tunable constant (~150ms), absorbed by the ~4.8s narration slot; a shared Node event loop at LAN scale is unaffected.

Status: accepted. Source: grilling session (2026-08-30), revising B4. Implementation: `.scratch/love-letter-bots/issues/05-core-strong-brain.md`. Amended 2026-08-30 (same day, implementation): the 2-seat engine is the unified belief-weighted MCTS with an exhaustive **exact 1-ply root** over the posterior rather than an unbounded exact recursion — on-the-fly the full recursion reached ~10⁶–10⁷ memo classes and minutes per decision, while the published table shows the recursion buys ~1pp over the zero-search strategic baseline (71.8% vs 72.4% vs random); the anchored strength (5→~75–79%) is delivered by the belief plus the exact root.