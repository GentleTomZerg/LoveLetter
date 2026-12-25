# 10 — Narration, chat, log, and end panels

**Effort:** love-letter-godot

**What to build:** wire the `TableDirector` to the live event stream and add
the game's overlays: log history, chat, round/match panels, and notices.

**Blocked by:** 09

**Status:** resolved

## Scope

- Live pipeline: incoming `event` packets fold through the reducer into the
  view; new log entries group into moments and enqueue on the director; held
  draws keep the displayed board lagged until their moment releases; the
  player's hand/selection stays locked during their own play's narration the
  same way as the web client; skip/reduced-motion instant-finish stays wired.
- Overlays: log history (structured lines from ticket 04, newest highlighted),
  chat (send `chat`, render `chat` + `chatLog`, free-text `LineEdit`, scroll),
  round-end panel (winners, reason, Next round), match-end panel (winner,
  tokens, Rematch), error banner (translated codes, auto-dismiss), roomClosed
  notice, leave confirm.
- Activity lines for `playerGone`/`playerBack` merged into the log strip by
  arrival order.
- Sync check with ADR-0011: moment durations stay within the server pacing
  slot so robot turns never show dead air or a backlog.

## Tests

- Headless: fixture event stream → view + moment queue drains in order,
  held draws release at the right moment, round/match phase switches panels,
  error codes render translated text.
- Manual playtest: full match vs robots and vs a second client — chat,
  log overlay, round end, rematch, leave, graceful error paths.


## Comments

- **2026-12-26** — implemented in `screens/game.gd` + `game.tscn`: live pipeline folds fresh log entries through `Moments.moments_for` into the `TableDirector`, renders the lagged display view from held draws, locks hand/choice interaction while the story is busy, and wires reduced-motion instant drain + click/Space skip. Overlays: top-bar log strip + full log history modal (merged activity lines by arrival order, newest highlighted), chat pill + dialog (`chat`/`chatLog`, free-text LineEdit, scroll, send), round-end and match-end panels gated on the director draining, translated error banner with dismiss/auto-dismiss, and leave confirmation. Tests: `tests/test_game_flow.gd` (fixture stream folds and moments drain in order covering every log entry, held draw withheld/released at its moment, interaction lock, round/match panels wait for story and send nextRound/rematch, reduced-motion instant panel, translated error banner, log/activity merge + highlight, chat render/send). Godot suite: 142 passed. Manual full-match playtest remains for ticket 11.
