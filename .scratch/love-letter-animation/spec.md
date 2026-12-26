# Love Letter — Godot card-moment animation polish

**Status:** active — 5/5 tickets resolved

**Type:** spec

**Effort:** love-letter-animation

## Problem Statement

Playtest of the Candlelit Parlour Godot client found five presentation
problems in the card moments:

1. **Drawn card collides with the hand.** A draw moment releases its held draw
   at the moment start, so the hand already shows the new card while a card
   sprite flies from the deck and vanishes. Draws also need to flip face-up
   only when they land as your card.
2. **"Who did what to whom" is lost for non-actors.** The actor's played card
   flies to their own discard pile; other players only learn the actor/target
   link from the narration text.
3. **Guard and Baron are narrated by words only.** A Guard accusation needs a
   visible claim on the accused seat; a Baron comparison must show the loser's
   revealed card without ever leaking the hidden winner's hand.
4. **Elimination signal is weak.** When someone is out, the seat simply dims;
   there is no clear "fell out" animation.
5. **The on-card Play chip is clutter.** Click-select + confirm shows a Play
   chip; the wanted interaction is click-select then click-again
   (double-click) to play, with drag-to-table and Enter kept.

## Solution

Decisions G25–G31 (see `DESIGN.md`, ADR-0016):

- **Draw A — hold & land** (G25): the drawn card stays withheld from the
  display for the whole draw moment. The moment flies it deck→hand slot while
  face-down, flips face-up at the slot (own stream only knows the rank), and
  the hand re-lays out when the moment finishes (existing cards slide aside).
  Opponents' draws fly deck→seat face-down and their hand count ticks on
  landing. The round-start deal is unchanged (no synthetic moment).
- **Action C — hub sentence** (G26): every card action opens with the played
  card flying from the actor's hand to the hub, where an inscription reads
  `<Actor> [card] → <Target>` (self cards: `HERSELF` / `FORCED` / `OUT` / no
  target). The sentence holds through the effect and then the card goes to the
  actor's discard. Self actor renders as `You`/`你`.
- **Guard A — claim at the accused seat** (G27): the named card appears at the
  accused seat, the accused seat lights, their card back flies to meet it and
  flips only on a hit; a miss dims/tilts the claim and returns the hidden card.
- **Baron B — verdict at the loser's seat** (G28): winner's seat glows gold;
  the loser's revealed card flips beside the loser's seat; the verdict caption
  sits at the point of impact. Only the public revealed loser card is shown;
  never the winner's hidden hand; a tie reveals nothing.
- **Elimination B — candle dies** (G29): warm glow fades, medallion dims to
  dark, hand fan vanishes, smoke rises, OUT wax seal lands, name greys. Plays
  for every elimination cause (card, fold) with the cause's caption.
- **Double-click to play** (G30): remove the Play chip; single click selects
  and lifts, clicking the selected card again plays it, drag-to-table and
  Enter still work, right-click/Esc cancels.
- **Pacing** (G31): card-play moments up to ~2.2 s with overlapped Action C
  phases; non-target plays ~1.3 s; draw ≤1.5 s; elimination ≤2.0 s; banners
  2.8 s — all under the server's 3.5 s advance slot floor (ADR-0011).

## Standing contracts

- Server, engine and `/ws` protocol untouched; log entries stay the single
  source of truth; privacy holds (peek rank only on the actor's stream, Guard
  miss reveals nothing, Baron shows only the revealed loser card).
- Reduced motion and click/Space skip finish the moment instantly; held draws
  release immediately; no moment exceeds the advance slot floor.
- Every caption and label localizes (en + zh) through the message dictionaries
  (`EN_EXTRA`/`ZH_EXTRA` for Godot-only strings).
- Fixed non-scrolling 1920×1080 stage; no new art assets; card PNGs unchanged.

## Decisions

See `DESIGN.md` G25–G31 and `docs/adr/0016-godot-moment-animation-grammar.md`; chosen via prototype round 5 (`prototype/anim_prototype.tscn`: Draw A, Guard A, Baron B, Elimination B, Action C).
