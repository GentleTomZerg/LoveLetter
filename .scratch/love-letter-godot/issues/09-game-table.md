# 9 — Game table

**Effort:** love-letter-godot

**What to build:** the main game stage — the fixed tabletop ring, own-seat
dock with a fanned hand, center table, choice prompts, and card interaction.

**Blocked by:** 06, 08

**Status:** resolved

## Scope

- Fixed non-scrolling stage (1920×1080 design, resolution-independent):
  opponents' seats around the top/sides, center table (deck stack + count,
  burned card, 2p face-up removals as real cards), own seat dock at the bottom
  with the fanned hand, turn highlight, tokens, protected/out/away/robot
  badges, discard piles as readable card stacks in play order.
- Card visuals from the existing PNGs: card-back, front, hover/lift, soft
  shadows, slight rotation in the fan.
- Play interaction: click-select + confirm (card lifts, on-card Play chip /
  second click / Enter commits, right-click/Escape cancels) **and**
  drag-from-hand-to-table as an alternative gesture; illegal/no-op clicks
  never send invalid intents.
- Choice prompts: tap-the-seat target tiles (legal targets lit, non-targets
  dimmed; the choice slot never covers the seats), Guard's second step as
  rank-name chips; PendingChoice state drives the prompt.
- Handles the non-round states (roundEnded/matchEnded) by yielding to ticket
  10's panels.
- Headless tests for interaction state logic (selection, confirm/cancel,
  drag commit, target selection, Guard rank choice, pendingChoice legality).

## Tests

- Selecting/confirming/cancelling produces exactly one `playCard` or none.
- Drag commit over the table plays the selected card; drag cancel does not.
- Target/rank choice sends the matching `choice` packet and only legal
  targets are selectable.
- Manual: full round renders the ring, piles, hand, and prompts without
  overlap or scrolling.


## Comments

- **2026-12-26** — implemented: `game/interaction.gd` (pure selection/drag/target/Guard-rank state, legality gating, world-change reset, at-most-one intent), `screens/game.tscn` + `screens/game.gd` (fixed non-scrolling 1920×1080 stage: opponent ring tiles with name/tokens/badges/discard piles/hand counts, center deck stack + count + burned card + face-up removals, own dock with fanned hand, click-select + Play chip/second click/Enter, right-click/Escape cancel, drag-to-table, lit/dimmed target tiles, Guard rank chips, pendingChoice prompts, leave action). `main.gd` now routes the folded phase to the Game screen. Tests: `tests/test_interaction.gd` (selection/confirm/cancel, drag commit/cancel, legal targets, Guard two-step, sync reset) and `tests/test_game.gd` (ring/center/dock render, playCard exactly once, second-click commit/right-click cancel, target choice, Guard rank chips, other-choice hint/leave). Godot suite: 135 passed. Manual overlap/scroll visual check remains for ticket 11 playtest.
