# 5 — Moment grouping and held draws

**Effort:** love-letter-godot

**What to build:** the pure GDScript logic that turns fresh log entries into
moments and keeps draws held until their moment plays — the correctness
contract of the web `story.ts`, with none of `scenes.ts`'s DOM staging.

**Blocked by:** 03

**Status:** ready-for-agent

## Scope

- `Moment` type: `entryIds`, `kind` (e.g. card play, draw, peek, baron
  compare, elimination, round end, simple line), and the subset of events a
  moment narrates. Group the log's new entries into moments in order.
- Held-draw ledger: `heldAndReleased(draws, position)` with the same edge
  cases as `story.ts` — Countess discard collision (identity match for the
  drawer, latest-held-draw fallback for other streams), burned-card draw
  (`shrunk: false`), release-on-drain, mount baseline skips history.
- Pure API: `moments_for(new_entries, state)` → moments; `held_draws(state,
  position)`; no Node/scene dependencies.
- Headless tests mirroring `story.test.ts` cases (draw held until position
  passes, countess collision, burned draw, reconnect/empty ledger, reduced
  motion releases immediately).

## Tests

- Draw is withheld from the displayed board until its moment is reached, then
  released once.
- Countess collision never underflows hand count on either stream.
- Burned draw never inflates deck count.
- Moment ordering preserves log order for every fixture stream.
