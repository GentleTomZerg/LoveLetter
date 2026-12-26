# THROWAWAY PROTOTYPE — table redesign

Not production code. Answers one question: **what should the Godot table look
like next?** Fake game state, no networking, no rules engine.

Run:

```bash
npm run godot:prototype
# or: godot --path packages/client-godot res://prototype/ui_prototype.tscn
```

Controls:

- `←` / `→` — flip between three structurally different variants
- `Space` — advance the scripted game moment (Priya Handmaid → Wren Guard →
  your turn → your card played). In D/E/F: click a hand card, click the lit
  target seat, then (for Guard) pick a rank chip — choose Handmaid (4) to see
  the elimination state, any other rank to see the miss.
- `Chronicle` opens the old log restyled as parchment.
- The dark blue pill at the top is prototype chrome, not part of any variant.

The variants (same state, different structure — not just recolouring):

| | Variant | Structure |
|---|---|---|
| A | **Diegetic Table** | No panels or frames at all. Seats are defined by their contents on the felt; turn = gold light ring that travels; protection = a wax seal that drops onto the mat; prompt is one line above the hand; moment caption sits at centre. |
| B | **Court Ledger** | Narration-first: a permanent left ledger carries the story and your directive; seats are medallions on ribbons with a spotlight cone on the active seat and a veil for protection; discards are neat rows. |
| C | **Spotlight Stage** | Card-first: the played card takes a big centre stage with subtitle narration; opponents shrink to a top strip; the hand is huge; deck is bottom-right. |
| D | **Ledger & Stage** | The combination: Court Ledger story column on the left + Spotlight Stage card moment and short subtitle + **light-only turn cue (no rings)** + focused selection mode (table dims, only legal seats are lit) + Guard's rank step as compact chips. |
| E | **Ledger & Salon** | Ledger column + full tabletop seats with no centre stage; the short verdict caption appears at the point of impact beside the affected seat; prompt sits above the hand; light-only turn; focused selection; rank chips at the target. |
| F | **Candlelit Parlour** | No ledger column, no stage card — the whole screen is the felt table. Story becomes a quiet ribbon of the last lines at the foot of the table; short verdict at centre; light-only turn; focused selection; rank chips by the target seat. |

All variants B–F use the research grammar where it applies: turn is a pool of
light (no rings or circles), prompts are concrete imperatives ("Choose a seat
to Guard", "Name the card you think Wren holds"), targeting is a distinct mode
that dims the table and lights only legal seats (Marvel Snap pattern), and D/E/F
add the ranked Guard step with compact chips next to the target.

Questions to answer while flipping:

1. D vs E vs F: is the centre stage (D), the caption at the point of impact
   (E), or the story ribbon at the foot of the table (F) the right narration?
2. Does light-only turn read clearly without any ring/circle?
3. Does the dim-table + lit-legal-seat selection mode read as a distinct mode?
4. Do the rank chips beside the target make the Guard's second step obvious?
5. Do the hand cards feel playable without any button chrome?
6. What should be stolen from one variant into another?


---

# THROWAWAY PROTOTYPE — card moments & Guard choice (round 3)

Second prototype, on the chosen **F Candlelit Parlour** table:
`npm run godot:moments` (`←`/`→` switches variants G/H/I, `1`–`5` loads a card
moment, `Space` chooses the target, then interact with the choice UI; `Esc`
closes the chronicle).

Every variant plays the same missing reveal moments:

- **Priest** — the target's card floats to you face-down, flips up in a pool of
  light while you read it, then flips back and returns to them.
- **Baron** — both cards fly to the centre face-up, lean toward each other for a
  beat, the higher card flares and lifts, the loser dims and drops; a loss is
  shown as your seat's lights going out with your card revealed where it fell.
- **Prince** — the target's card flips up into their discard, then a fresh card
  slides face-down from the deck to their hand.
- **King** — two face-down cards cross the table and swap places, never shown.
- **Guard** — you name a card through the variant's choice UI, the named card
  appears, the target's card flips up; hit = elimination, miss = card flips
  back and returns.

Only the **Guard's "name a card" choice** differs, because that is the "blocks
standing there" problem:

| | Variant | The choice |
|---|---|---|
| G | **Fanned Accusation** | A fan of real card faces rises from the table in front of you; hover lifts the card in the fan, click to accuse. |
| H | **Whisper Wheel** | Seven card faces orbit the accused seat like a clock face; hover enlarges the one you point at, click to accuse. |
| I | **Lantern Shelf** | Seven face-down cards on a curved shelf; moving across them turns one face-up in the lantern light, click to accuse. |

---

# THROWAWAY PROTOTYPE — "the table before the deal" (round 4)

Decides the surfaces left as dashboard-style after the Candlelit Parlour
table: **Home, Lobby (waiting room), the chat/story drawer, the game table
topology for 2/3/4 players, and the end/leave verdicts** — in English and
Simplified Chinese (system CJK fallback; no CJK font bundled in the
prototype).

Run:

```bash
npm run godot:redesign
# or: godot --path packages/client-godot res://prototype/redesign_prototype.tscn
```

Optional CLI flags (after `--`): `--surface=home|lobby|table|overlays`,
`--variant=N`, `--players=2|3|4`, `--locale=en|zh`, `--drawer=0|1|2`,
`--guard`, `--overlay=round|match|leave`, `--settings`,
`--shot=/path/out.png [--shot-1080]`.

Controls (the dark blue pill at the top-left is prototype chrome, not design):

- `1`–`4` — Home / Lobby / Table / Overlays; `←` / `→` — variant
- `L` — toggle English ⇄ 中文 on every surface (cards, seats, log, chat, verdicts)
- `P` — players 2/3/4 (on Home: capacity 2/3/4)
- `H` — Home hero art: `0 Rose` (drawn layered rose + drifting petals) → `1 Proposal` (court cameo: suitor on one knee offering a rose to a crowned princess) → `2 Wordmark` (no picture — just the Love Letter lettering with a flourish)
- `C` — drawer: closed → Chronicle → Chat (Lobby: closed → Chat); `T` — switch tab
- `G` — Guard "name a card" fan overlay (Table); `R` — verdict kind (Overlays)
- `S` — settings sheet (Home); `Esc` — close
- Mouse: hover lifts/lights controls; click chips, rooms, tabs, seat (moves the
  turn light), hand cards; click an open room to fill the code plaque

Surface / variant map:

| Surface | Variant | Structure |
|---|---|---|
| Home | 0 **Foyer** | Left: crest + name calling card + capacity seal chips + wax-seal Create. Right: open tables as place-card rows + code plaque + Join. |
| Home | 1 **Threshold** | Centred: crest, tagline, name; split row Create (chips + seal) \| Join (code plaque); open tables list beneath. |
| Home | 2 **Directory first** | Open tables are the hero list; start/join band beneath (name + chips + seal \| code + Join). |
| Lobby | 0 **Table set** | Room code inlaid in the felt at centre; copy actions; status; Start with robots. Seats at final game positions (empty = card back). |
| Lobby | 1 **Sealed letter** | Code + invite as a wax-sealed parchment letter at table centre; action row beneath. |
| Table | 0 **Heart hub** | Shared kitty (deck, burned, 2p face-up row, count, round) fixed at table centre under the narration band; seats on the top arc for 2/3/4. |
| Table | 1 **Rim hub** | Same kitty tucked at the left rim of the table (deck + burned + count + round), everything else identical to 0. |
| Overlays | 0 **Sealed verdict** | Parchment letter with ink verdict + wax seal; primary action on the felt beneath. |
| Overlays | 1 **Verdict on felt** | No sheet: wax seal, calligraphic verdict, sub-line and action directly on the dimmed felt. |

Shared decisions baked into every variant:

- No panels, no bordered boxes, no `OptionButton` dropdown, no checkbox chrome:
  quiet gold inscriptions that brighten on hover, wax-seal primaries, inlaid
  room code, lit seal chips for capacity.
- Chat is no longer a dimmed modal that closes on send: the right-hand drawer
  is parchment, unified with Chronicle (`Chronicle | Chat` tabs), non-modal,
  input pinned at the bottom, and reachable in Lobby too.
- Chrome/meta rail is gone: the deck count sits under the deck; round joins the
  hub; room code lives in Lobby / leave confirm only.
- Empty-seat card backs in Lobby sit at the game's own seat positions, so the
  match start is the same table with cards dealt.

Things the prototype deliberately reveals for discussion:

1. The 4p right seat is covered while the right-hand drawer is open — is that
   acceptable (drawer closes with Esc / Close) or should the drawer narrow /
   move / the ring shift when open?
2. The centred narration line is clipped by the drawer when open — should the
   band reflow to the free width while the drawer is open?
3. Chinese uses the macOS system fonts (`Songti SC` for display, `PingFang SC`
   for HUD) as a stand-in; the real client needs a bundled OFL CJK font
   (G16) and a decision on which face.
4. No prototype has an editable text field; the name calling card, code
   plaque and chat input are drawn, not typed into.


## Home hero art (replaces the bitmap crest)

The bitmap `logo.png` crest is no longer used on Home. Press `H` (or pass
`--hero=0|1|2`) to flip between three code-drawn heroes in either Home layout:

| Hero | What it is |
|---|---|
| 0 **Rose** | Gold-rimmed layered rose on a curved stem with leaves and slowly drifting petals. |
| 1 **Proposal** | Court cameo: a suitor on one knee offers a rose to a standing, crowned princess, silhouetted against a warm lit pool. |
| 2 **Wordmark** | No picture at all: the "Love Letter" lettering with a gold flourish. |

All three are procedural (no new art assets); hero 2 is the fallback if the
drawn illustration is not wanted.

---

# THROWAWAY PROTOTYPE — card-moment animation polish (round 5)

Third prototype, on the **live Candlelit Parlour table** (Heart hub, 3-player
ring) with fake state — picks the card-moment animation grammar for four
problems found in playtest, plus the **Action** beat (who did what to whom
for every card when an *opponent* acts):

```bash
npm run godot:anim
# or: godot --path packages/client-godot res://prototype/anim_prototype.tscn
```

Controls (blue pill at top = prototype chrome):

- `←` / `→` — cycle the variant for the current beat
- `1` `2` `3` `4` `5` — Draw to hand / Guard result / Baron compare / Elimination / Action
- `Space` — replay the beat
- `H` — cycle outcome (Guard hit ⇄ miss; Baron Wren loses ⇄ you lose ⇄ tie; Action card Guard → Priest → Handmaid → Prince → King → Countess → Princess)
- `L` — English ⇄ 简体中文
- `Esc` — quit

CLI: `--scenario=draw|guard|baron|out|action --variant=0|1|2 --outcome=hit|miss|target|actor|tie|guard|priest|handmaid|prince|king|countess|princess --locale=en|zh --shot=/path.png [--shot-1080] [--at=seconds] [--no-loop]`

The beats and variants:

| Beat | Variant | Grammar |
|---|---|---|
| Draw to hand | A **Hold & land** | Hand stays at 2 cards; the drawn card flies deck→hand, flips face-up at the new slot, and the existing two slide aside as it settles. Deck count ticks on landing; opponents' draws fly deck→seat the same way. |
| | B **Reserved slot** | Hand is already in its 3-slot layout with a faint empty card-back outline in the new slot; the card flies into it and flips; nothing shifts. |
| Guard result | A **Claim at the seat** | Named card appears face-up beside the accused seat; the accused's card back flies out to meet it, flipping only on a hit; miss dims/tips the claim. |
| | B **Centre cross-exam** | Named card and accused's card back meet at the table centre; the accused card flips on a hit and the pair flares; on a miss the claim sours and the card returns hidden. |
| | C **Spotlight bust** | Table dims, the accused seat is lit, the named card is pinned as a tag at the seat; a hit drags the accused card to a big centre reveal; a miss collapses the tag. |
| Baron compare | A **Centre duel (winner hidden)** | Two face-down hand cards meet at centre; the loser's card flips, dims and drops; the winner's side glows gold while its card stays face-down (never revealed). |
| | B **Verdict at loser's seat** | No centre stage: the winner's seat glows, the loser's card reveals beside the loser's seat, verdict caption sits at the point of impact. |
| | C **Face-down crossing** | The two face-down cards cross at centre; the loser's card flips and drops, the winner's card returns face-down to its owner. Tie: both return unseen. |
| Elimination | A **Tip over & drop** | Hand fan drops, medallion tips over and dims, name greys, OUT wax seal stamps down. |
| | B **Candle dies** | Medallion dims to black, warm glow fades, hand fan vanishes, smoke wisps rise, OUT seal lands. |
| | C **Sweep off the table** | The seat body lifts and sweeps off the table edge; discards stay; a hollow seat ring, greyed name and OUT seal remain. |

| Action (any card) | A **Light thread** | The played card stays with the actor; a golden thread draws actor seat → target seat; the effect resolves at the target (claim + flipped card for Guard, target discard+draw for Prince, crossing hands for King...). Self cards loop a short thread back to the actor. |
| | B **Card on the target** | The played card itself flies from the actor's hand and parks at the target's seat (beside the claim/revealed card for Guard); the target seat lights. Self cards park below the actor's own seat. |
| | C **Hub sentence** | The played card flies to the hub and a sentence reads `PRIYA [Guard] → WREN` (or `PRIYA [Countess] FORCED`) for the whole resolution; the effect still resolves at the target seat. |

Action beat: actor is **Priya** (an opponent, left seat), target is **Wren**
(right seat), viewer is **Tom** — the worst case for "who did what to whom".
`H` cycles the card: Guard (hit, claim + reveal), Priest (viewer cannot see
the peeked card), Handmaid (self, protected seal), Prince (discard + redraw),
King (hands cross), Countess (forced self discard), Princess (self out).

Questions to answer while flipping:

1. Draw: A or B — should the hand make room with a shift, or reserve the slot up front?
2. Guard: A (seat), B (centre), or C (spotlight) — which reads "Wren is accused of the X" fastest to everyone?
3. Baron: A, B, or C — which shows the comparison and the loser without ever showing the hidden winner's card?
4. Out: A (tip), B (candle), or C (sweep) — which reads unmistakably as "Wren is out"?
5. Action: A (light thread), B (card on the target), or C (hub sentence) — which makes "Priya used Guard on Wren" unmistakable for every player watching someone else act?

---

# THROWAWAY PROTOTYPE — audio audition (round 6)

Picks the medieval theme music and per-cue sound effects before audio is wired
into the real client (DESIGN.md G14). All 40 candidate files are CC0 and live in
`prototype/audio/`; provenance is in `prototype/audio/CREDITS.md`.

Run:

```bash
npm run godot:audio
# or: godot --path packages/client-godot res://prototype/audio_prototype.tscn
```

Controls:

- **Click a theme row** — plays that loop; click the playing row again to pause/resume
- **Click a sound chip** — auditions it and makes it the cue for that moment
- `Space` play/pause theme · `1`–`6` pick theme
- `Enter` **Hear the table** (duck music, play draw → play → discard → reveal → out with the current choices)
- `C` **Copy choice** — copies the plain-text selection to the clipboard; paste it back to the assistant
- `Esc` quit

What is on offer:

| Section | Rows | Candidates |
|---|---|---|
| Theme music | 6 loops | Minstrel Dance, The Old Tower Inn, King's Feast, Rejoicing, A New Town (harp solo), The Lord's Court |
| Table cues | Draw · Play · Discard · Reveal · Eliminated | Kenney card foley (slide/fan/place/shove), PWL bell dings, Kenney heavy bell / wood / soft impacts |
| Round & match | Round won · Round lost · Match won · Match lost | Kenney steel/pizzicato jingles, organ fanfare, RandomMind Victory/Defeat Themes, short win/lose clips |

Each cue starts on the recommended default; the lit chip is the current choice.
`--shot=/path.png` is supported for dev screenshots like the other prototypes.

**Decided (2026-12-26):** Draw **A**, Guard **A**, Baron **B**, Elimination **B**, Action **C** — implemented in the real moment scenes (ADR-0016, DESIGN G25–G31).
