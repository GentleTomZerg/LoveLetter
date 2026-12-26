# 5 — Game table: Heart hub, seat ring, unified drawer and verdicts

**Effort:** love-letter-redesign

**What to build:** move the shared kitty to the table centre, ring the seats
per player count, reflow the narration band, replace the chat/log modals with
the unified drawer, and restyle the end/leave overlays.

**Status:** resolved

## Scope

- [x] `theme/seat_layout.gd` shared ring coordinates (2p top-centre; 3p
  upper-left/right; 4p upper-left, top-centre, upper-right) and hub/own/hand
  anchors; `game/table_layer.gd` uses them and can hide the hub under verdicts.
- [x] `screens/game.tscn`/`game.gd`: Heart hub (deck stack, burned card, 2p
  face-up row, count numeral, round label) fixed at table centre; narration
  band above the hub; remove `Room / Round / Deck` meta rail; keep hand fan,
  click/select + confirm, drag, Guard fan and choice prompts intact.
- [x] `theme/table_drawer.gd` wired as `%Drawer`: tabs Chronicle | Chat,
  non-modal parchment ledger; LogStrip/ribbon opens Story; Chat toggle opens
  Chat with unread dot; narration band reflows into the free width while open;
  4p right seat sits behind the open drawer (accepted).
- [x] `theme/verdict_backdrop.gd`: round/match verdict on felt (wax seal +
  calligraphic text; hub/narration/ribbon hidden for a clean table); leave
  confirm as a parchment letter with ink Close + wax-seal action.
- [x] Escape closes leave → drawer → cancels interaction; Space skip and
  Enter confirm ignore the focused chat input.
- [x] Tests updated in `tests/test_game.gd`, `tests/test_game_flow.gd`,
  `tests/test_reconnect.gd`.

## Tests

- 166 headless Godot tests green (suite total), incl. zh game prompts/card
  names/drawer behaviour.
