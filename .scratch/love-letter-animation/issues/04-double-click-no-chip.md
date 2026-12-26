# 4-double-click-no-chip — Remove the per-card Play chip

**Effort:** love-letter-animation

**Status:** resolved

**What to build:** click selects/lifts, second click on the selected card plays, drag-to-table + Enter + right-click/Esc kept; update interaction docs and game tests.

## Tests

`test_game::test_click_select_then_enter_sends_exactly_one_playcard_and_no_chip`, `test_second_click_commits_and_right_click_cancels`; `test_interaction::test_select_confirm_and_cancel_produce_exactly_one_play_or_none`, `test_drag_commit_over_table_plays_and_drag_cancel_does_not`.
