# 2-action-hub-sentence — Action C — hub sentence

**Effort:** love-letter-animation

**Status:** resolved

**What to build:** every card-action moment (play, discard, peek, guard, baron, prince, king) opens with the played card flying to the hub and a localized inscription <Actor> [card] → <Target> (HERSELF/FORCED/OUT/no target; You/你 for self); hub masked; caption band owned by the moment; new prince/king pieces; godot-only message extras; tests.

## Tests

`test_animations::test_hub_sentence_parts_for_every_card_action`, `test_draw_rank_resolves_wire_name_in_both_locales`, `test_godot_extra_messages_cover_both_locales`; `test_director::test_every_moment_piece_scene_instantiates_and_honours_the_contract`; `test_game_flow::test_band_caption_hands_off_to_the_moment_while_one_plays`.
