# 6 — Table director and moment scenes

**Effort:** love-letter-godot

**What to build:** the `TableDirector` node and reusable moment `.tscn` scenes
with authored motion, plus the instant-finish path shared by skip and reduced
motion.

**Blocked by:** 05, 01

**Status:** ready-for-agent

## Scope

- `TableDirector` (Node): queue of moments from ticket 05; `play(moment)`
  `await`s the moment's `finished` signal before draining the next; exposes
  `finish_current_now()` (instant completion) and a `reduced_motion` flag.
- Base `Moment` scene contract: `play(context)`, `finish_now()`, signal
  `finished`; context carries view, seats/layout targets, and the moment's
  entry ids.
- Reusable moment pieces (`.tscn` built in the editor, `AnimationPlayer`
  timelines + `Tween`/`Path2D` for target-dependent flights), each
  ~0.6–1.5s and within the ADR-0011 pacing slot: deal, draw (arc + flip from
  deck), play (lift/regret), discard (fly to pile), reveal, peek (zoom/turn),
  Guard result (hit/miss), Baron face-off, eliminate (reveal + sweep), round
  banner, match banner, token fly.
- Click/Space anywhere during a moment calls `finish_current_now()`; when
  `reduced_motion` is on, moments complete immediately and held draws release
  right away.
- Headless tests with stub moment scenes: queue order, await sequencing,
  skip finishes only the current moment, reduced motion instant-drains,
  held-draw release timing matches the director position.

## Tests

- Director never overlaps moments and never drops a moment.
- Skip/reduced-motion release held draws immediately.
- Moment duration constants stay under the ADR-0011 slot budget (assert in a
  test so drift fails loudly).
- Visual motion verified by hand in the editor/export.
