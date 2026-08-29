# Narration-paced robot turns

## Context

Robots act on a server timer (B6). Originally that timer was ~0.6–1.2s — "human-paced," chosen so a solo log reads like a real game. But the client story narrates each play in ~4.2s (a 1.8s fly + 2.4s caption stage, `STAGE_MS` in the client) and a round/match banner in ~3.2s. The two never met: robot events arrived ~5× faster than any client could narrate, so the story queue grew without bound. The observable mess: held draws never release (deck and seat counts stay stale), the log strip narrates ancient history, the turn badge flashes for less than a second, and a human's own hand waits behind a robot backlog.

Why pacing was the question at all: a human is implicitly paced by their own screen (the hand stays locked until the story drains — ticket 24), so human play never outruns the narration. A robot has no client to gate it, so the server timer is the only pace control that exists for robots.

## Decision

The server schedules each robot intent **one narration slot after the previous event was applied**: robot turns at ~4.8–6.5s (floor = worst scene, fly+caption ≈ 4.2s, plus randomized jitter), the round auto-advance at ~3.5–4.5s (floor = banner ≈ 3.2s). The server cannot observe any client's queue — there is no narration feedback channel in the protocol — so it guarantees "the previous move's story has drained" by timing: narration durations are deterministic client constants, and a slot floor strictly above the longest scene keeps the client queue at ≤ 1 undrained scene structurally.

Result: every robot draw, play, and choice narrates one by one, in order, identically to a human table; the turn badge, the deck counts, and the "choosing…" hint are visible for the whole wait. Solo matches run at real-card-game pace.

## Alternatives considered

1. **Client catch-up (collapse)** — the story drops untold scenes when its queue exceeds a threshold, releasing all held draws and following the newest event. Rejected as the primary mechanism: the goal is to *show* each robot move one by one, and collapse skips moves — under sustained overload it would also skip the viewer's own turns. It remains the documented remedy for any future *deliberate* over-pacing (the deferred "fast mode" toggle): you cannot have both arbitrary speed and full narration, so fast mode would leverage the catch-up.
2. **Client-ack flow control** — a new client→server packet reporting "narrated up to event N"; the server holds the next robot intent until every seated human has acked. Rejected: new protocol surface, the room paced by its slowest viewer, a hidden/throttled tab would silently freeze the whole robot table, and the required timeout fallback is the pacing slot again — the ack buys a perfect tempo at the cost of a new failure mode.

## Consequences

- Robot/hybrid matches run at roughly human game pace — that is the point, not a defect.
- A future change to `STAGE_MS` must re-check the slot floors (`NARRATION_SLOT_MS` / `ADVANCE_SLOT_MS` in the server); the ui-smoke queue-depth guard is the tripwire that fails loudly on drift.
- The deferred B6 "fast mode" would deliberately over-pace and then rely on catch-up (alternative 1).

Status: accepted. Source: grilling session (2026-03), revising B6.