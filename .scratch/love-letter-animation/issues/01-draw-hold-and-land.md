# 1-draw-hold-and-land — Draw A — hold & land

**Effort:** love-letter-animation

**Status:** resolved

**What to build:** hold the draw through the draw moment, fly deck→hand slot, flip at the slot, re-lay hand; opponent draws fly deck→seat with count tick; hand shift animation in game.gd; context supplies hand landing slot; director story_position holds draw moments until finish; tests updated.

## Tests

`test_director::test_held_draw_release_timing_matches_director_position`, `test_a_draw_moment_holds_its_draw_until_it_finishes`, `test_moment_motion_uses_deck_start_pile_end_and_draw_name_rank`; `test_game_flow::test_held_draw_withheld_while_busy_then_released_at_its_moment`; `test_game::test_moment_context_supplies_hand_landing_slot_and_own_position`.
