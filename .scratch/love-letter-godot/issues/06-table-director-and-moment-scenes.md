# 6 — Table director and moment scenes

**Effort:** love-letter-godot

**What to build:** the `TableDirector` node and reusable moment `.tscn` scenes
with authored motion, plus the instant-finish path shared by skip and reduced
motion.

**Blocked by:** 05, 01

**Status:** resolved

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


## Comments

- **2026-12-26** — implemented: `game/table_director.gd` (ordered moment queue, awaits each scene `finished` before draining, `play(moment)` await, `finish_current_now()` skip path, `reduced_motion` instant drain, `story_position`/`held_draws` timing, click/Space `_unhandled_input`, injectable factory/context provider), `game/moment_durations.gd` (piece + moment durations within the ADR-0011 3500ms advance slot), `game/moment_base.gd` (play/finish_now/finished contract, Tween flight + AnimationPlayer intro, localized caption, idempotent finish), and 12 reusable `.tscn` pieces under `game/moments/` (deal, draw, play, discard, reveal, peek, guard, baron, eliminate, round_banner, match_banner, token_fly). Headless tests `tests/test_director.gd` cover queue order/no overlap/no drops, skip-only-current, reduced-motion instant drain + draw release, held-draw timing, duration budget, scene contracts. Godot suite: 117 passed. Visual motion is authored and instantiates headless; manual editor/export motion check remains part of ticket 11 playtest.
