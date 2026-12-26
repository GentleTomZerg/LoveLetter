# 0016 — Godot moment animation grammar: who→whom, hold-and-land, verdict beats

Playtest of the Candlelit Parlour Godot client found five presentation gaps in
the card moments (ADR-0014): the drawn card collided with the hand (the draw
ledger released at the moment start while a sprite flew in), other players
could not see who did what to whom (the played card flew to the actor's own
discard pile), Guard and Baron outcomes were narrated by words only,
elimination just dimmed the seat, and the on-card Play chip was clutter.

Decisions (G25–G31 in `DESIGN.md`, `.scratch/love-letter-animation/`):

- **Draw A — hold & land (G25).** A playing `draw` moment holds its own draw:
  the director's story position stays at the previously told entry until the
  draw moment finishes, so the hand/deck counts lag for the whole flight. The
  moment flies the card deck→hand slot face-down, flips face-up only at the
  slot (own stream only — the draw name is private), and the draw releases on
  `moment_finished`; the hand re-lays out and existing cards slide aside.
  Opponents' draws fly deck→seat face-down and their hand count ticks on
  landing. The round-start deal is unchanged (no synthetic moment).
- **Action C — hub sentence (G26).** Every card action (`play`, `discard`,
  `peek`, `guard`, `baron`, `prince`, `king`) opens with the played card
  lifting from the actor's hand to the hub, where a localized inscription
  reads `<Actor> [card] → <Target>` (non-targeting plays use `HERSELF` /
  `FORCED` / `OUT` / `no target`; the viewer acting reads `You`/`你`). The hub
  (deck, count, round, burned, face-up) is hidden while the sentence shows;
  the sentence holds through the effect and the card settles in the actor's
  discard pile. The moment scene owns the narration band caption while it
  plays (the Game hides its own band caption during a current moment).
- **Guard A — claim at the accused seat (G27).** The named card appears
  face-up beside the accused seat, the accused seat glows, and the accused
  card back flies to meet it — flipping face-up only on a hit. A miss dims
  and tilts the claim and returns the hidden card. Captions: accuse →
  hit/miss → out.
- **Baron B — verdict at the loser's seat (G28).** The winner's seat glows
  gold; the loser's publicly revealed card flips beside the loser's seat; the
  verdict caption sits at the point of impact. Never the winner's hidden hand
  (privacy, ADR-0007); a tie reveals nothing and says so; a backfire reveals
  the actor's own card. The Godot-only verdict wordings live in
  `EN_EXTRA`/`ZH_EXTRA` (`anim.baron.*`).
- **Elimination B — candle dies (G29).** Warm glow fades, the medallion dims
  to dark, the hand fan vanishes, smoke rises, an OUT wax seal (localized)
  lands and the name greys. Plays for every elimination cause (card or fold)
  with the cause's caption (fold keeps the disconnected log line); it also
  plays inside a Prince moment when the discarded card is the Princess.
- **Double-click to play (G30).** The on-card Play chip is removed: single
  click selects/lifts the card, clicking the selected card again (a
  double-click) commits the play; drag-to-table, Enter-confirm, and
  right-click/Esc cancel are unchanged.
- **Pacing (G31).** Card-play moments (with the Action C prelude) are bounded
  at 2.2 s, draw at 1.5 s, elimination at 2.0 s, banners at 2.8 s — all under
  the server's 3.5 s advance slot floor (ADR-0011). New `prince` and `king`
  pieces are dedicated `.tscn` scenes so their specials are reachable
  (previously mapped onto `play`).

Standing contracts kept: server/engine/protocol untouched; privacy holds
(peek rank only on the actor's stream, Guard miss reveals nothing, Baron
shows only the revealed loser card); reduced motion and click/Space skip
finish the moment instantly and release held draws; every caption localizes
en + zh; stage remains fixed 1920×1080 with no new art assets.

Status: accepted. Source: grilling session + throwaway prototype
`prototype/anim_prototype.tscn` (round 5); picks Draw A, Guard A, Baron B,
Elimination B, Action C.
