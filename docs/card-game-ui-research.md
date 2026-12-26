# Card & tabletop game UI research

How polished digital card / tabletop games present **state** and **actions**, for a Godot 4 2D
Love Letter table (2–4 seats, fixed 16-card deck, own hand at bottom, click-then-confirm, seat
targeting, structured event log).

**Scope & method.** Web access was available. Claims come from primary pages (accessibility and
typography guidance) and primary GDC/developer talks about specific games, fetched as YouTube
auto-captions (timestamps approximate; quotes normalised because captions are machine-generated).
No verifiable primary talk was found for Gwent, Riot/Runeterra, Tabletop Simulator or Board Game
Arena, so they are not covered; Marvel Snap is covered via Ben Brode's GDC 2023 talk. Repo
decisions already settled are cited (ADR-0007/0010/0011/0014, DESIGN.md G4–G16).

## 1. Turn / active-player signalling — light, motion, framing, locality

- **Make the active seat the brightest thing on the table, not the loudest label.** Marvel Snap's
  mobile targeting mode works by changing the whole scene first — "the screen darkens and
  desaturates" — then lighting only what matters ([Marvel Snap, 41:43](https://www.youtube.com/watch?v=HjhsY2Zuo-c&t=2503s)).
  For a turn game, invert it: the active seat's play area gets a warm key light / lift, non-active
  seats drop a stop in value. Keep the accent for the actor, not for every panel.
- **Put the state on the object, locally.** Slay the Spire's intent system puts a per-enemy symbol
  *above the enemy itself*; its rejected predecessor hid the same info behind a click on each
  enemy, so players forgot it and spectators could not follow ([Slay the Spire, 5:08](https://www.youtube.com/watch?v=r_BPJzNPF6M&t=308s),
  [6:08](https://www.youtube.com/watch?v=r_BPJzNPF6M&t=368s)). Turn ownership belongs on the
  seat's own tableau (medallion, cards, discard), not in a global banner.
- **Use whole-scene framing and negative space.** Epic's UX talk documents Gestalt closure,
  symmetry, continuity and *common fate* steering the eye, plus negative space, lighting and
  contrast isolating the important action ([Bridging UX & Design, 10:20](https://www.youtube.com/watch?v=73Pqsk74Jc0&t=620s),
  [11:45](https://www.youtube.com/watch?v=73Pqsk74Jc0&t=705s)). A pool of light and a gap in
  clutter are turn signals; a repeated badge is not.
- **Motion is a state cue, not decoration.** "Motion … call[s] attention to elements"
  ([AAA UI art, 53:16](https://www.youtube.com/watch?v=kjbxxbmJCh0&t=3196s)); animated HUD can
  communicate timing and urgency when pinned to the action ([Immersive UI, 15:00](https://www.youtube.com/watch?v=ONYmBBZiBj8&t=900s)).
  For an async turn game, a slow breathing glow on the active seat's play area is enough —
  one moving thing on the table.
- **Redundancy, and never lie.** Pair light with position/scale/shape, never colour alone ([GAG: fixed colour alone](https://gameaccessibilityguidelines.com/ensure-no-essential-information-is-conveyed-by-a-fixed-colour-alone/), [WCAG 1.4.1](https://www.w3.org/WAI/WCAG21/Understanding/use-of-color.html)). Whatever "lit = actionable" means must stay true everywhere: "if something looks like cover it has to actually be cover … we can't let the game lie to them" ([Bridging UX & Design, 16:10](https://www.youtube.com/watch?v=73Pqsk74Jc0&t=970s)). Hearthstone keeps turns atomic — "when it's my turn, it's my turn" ([Hearthstone UI, 29:50](https://www.youtube.com/watch?v=axkPXCNjOh8&t=1790s)).

## 2. Target selection and valid-action affordance

- **A forced choice should read as a distinct mode.** In Marvel Snap's mobile rebuild, once a targeting card is out the screen darkens/desaturates and "the potential targets are lit up in color that float above the board" ([41:43](https://www.youtube.com/watch?v=HjhsY2Zuo-c&t=2503s)). Template for `pendingChoice`: dim the table, lift/light legal seats only, prompt at the focus of action.
- **Reduce the choice when the rules allow.** Snap removed targeting where a target could be
  implied by location or card order, and "the game felt much better" ([42:01](https://www.youtube.com/watch?v=HjhsY2Zuo-c&t=2521s)).
  In Love Letter: for Guard, show the rank choice as a compact set near the target; when public
  info narrows possibilities, order/shortlist rather than presenting a wall of options (Hick's
  law: more options = more decision time, [UNO, 8:14](https://www.youtube.com/watch?v=XTu1_EDwWYs&t=494s)).
- **Hover / select / confirm, with generous, predictable targets.** Interactive elements need
  clear, consistent differences in style, contrast or signifiers (hover effect, glow, icon)
  ([GAG: interactive elements](https://gameaccessibilityguidelines.com/give-a-clear-indication-that-interactive-elements-are-interactive/)),
  and should stay stationary while clickable
  ([GAG: stationary targets](https://gameaccessibilityguidelines.com/make-interactive-elements-that-require-accuracy-eg-cursor-touch-controlled-menu-options-stationary/)).
  Keep the confirm step: a "cooldown" between accepted inputs is a recognised safeguard against
  accidental double-presses ([GAG: 0.5s cool-down](https://gameaccessibilityguidelines.com/include-a-cool-down-period-post-acceptance-delay-of-0-5-seconds-between-inputs/)).
- **Put the instruction at the point of use.** Root's "affordance props" print the prompt where
  the hand performs the action, because focal range is narrow; instructions written elsewhere on
  the board get missed ([Root postmortem, 14:00](https://www.youtube.com/watch?v=g0da1KBHZW0&t=840s)).
  Physical restrictions work even better — Scythe's cut-out player boards only accept the right
  piece in the right place ([13:13](https://www.youtube.com/watch?v=g0da1KBHZW0&t=793s)).
  In a 2D client: illegal seats should refuse hover/selection (cursor, dimming), not accept then
  reject.
- **Make the cancel path as obvious as the commit path.** Snap's Hearthstone-style drag-arrow
  targeting broke on mobile because there was no cursor and no clear "you are in targeting mode";
  players repeatedly tapped their hand to cancel ([41:16](https://www.youtube.com/watch?v=HjhsY2Zuo-c&t=2476s)).
  If click-select + confirm is primary, keep Escape / right-click / click-selected-card as
  consistent cancel, and show the selected card physically lifted and committed on a second,
  explicit act.

## 3. Status (Handmaid protection) and elimination as in-world state

- **Status belongs on the seat as a thing, not a chip with a word.** Root showed that icons fail
  when the distinguishing detail is the smallest element: their redesigned mouse was readable on
  a card but at board scale on a darker background its whiskers vanished and it read as the
  rabbit ([2:22](https://www.youtube.com/watch?v=g0da1KBHZW0&t=142s), [4:54](https://www.youtube.com/watch?v=g0da1KBHZW0&t=294s), [6:00](https://www.youtube.com/watch?v=g0da1KBHZW0&t=360s)).
  Design the protected state to survive at its smallest rendered size and against the actual
  table background.
- **Physical metaphor gives you redundancy for free.** Hearthstone's core argument is that
  physical objects — gold, gems, wood, trays — feel valuable and "unify the experience" across
  screens ([7:49](https://www.youtube.com/watch?v=axkPXCNjOh8&t=469s), [9:20](https://www.youtube.com/watch?v=axkPXCNjOh8&t=560s)).
  Translate state into objects on the seat:
  - **Protected (Handmaid):** a seal/veil token laid *over* the seat's medallion or hand (it is covered because it cannot be chosen), hand fanned face-down or under glass; wax stamp presses down when resolved; tooltip/label as fallback.
  - **Eliminated (out):** the seat's lights go out, its remaining card turns face-down/slides away, a revealed losing hand stays briefly where it fell; log keeps the word.
- **Shape + position + pattern, not colour alone.** Colour Universal Design explicitly asks for
  "a combination of different shapes, positions, line types and coloring patterns"; red/green
  pairs are the classic failure ([Okabe & Ito, CUD](https://jfly.uni-koeln.de/color/)). Slay the
  Spire's attack icons work because the *silhouette* escalates (dagger → sword → axe), so
  colour is never the only signal ([6:57](https://www.youtube.com/watch?v=r_BPJzNPF6M&t=417s)).
  For protection, combine cover position + seal shape + desaturated/dimmed hand; for out, combine
  dimming + face-down card + absence of glow. Avoid red/green as the only pairing; blue/orange
  is the robust pair for two-state signals ([GDC colour-blindness, 31:57](https://www.youtube.com/watch?v=KbFs9ghIIEI&t=1917s)).
- **Test status icons in context, at size.** Build a reusable palette/tag preset for semantic
  states (protected, out, active) and test it with colour-blind users/simulators rather than each
  screen re-inventing hues ([GDC colour-blindness, 34:39](https://www.youtube.com/watch?v=KbFs9ghIIEI&t=2079s)).
  Icons that stay ambiguous need adjacent text or a tooltip ([AAA UI art, 38:01](https://www.youtube.com/watch?v=kjbxxbmJCh0&t=2281s)).

## 4. Action narration, "what just happened and why", history, pacing

- **Sequence one card moment in the order a person would tell it: who → what → target → outcome.**
  The repo already settles this as Use → Travel & archive → Effect with a verdict caption
  (`docs/adr/0007-card-moment-animations.md`); keep the verdict close to the affected
  seat (Root: put the prompt at the point of use, [14:00](https://www.youtube.com/watch?v=g0da1KBHZW0&t=840s)).
  A caption parked in a corner makes the eye leave the outcome.
- **Captions must be short, specific, and truthful.** Brode cites the "more than eight words on
  the screen and players will not read them" rule and shows tooltip word counts; cards were
  auditioned so nobody had to read one twice ([16:17](https://www.youtube.com/watch?v=HjhsY2Zuo-c&t=977s), [17:15](https://www.youtube.com/watch?v=HjhsY2Zuo-c&t=1035s)).
  Use verb-led, outcome-first phrasing with highlighted nouns: *"Guard misses — Bob has no
  Priest"* / *"Baron wins — Alice discards Princess"* (highlighting important words is a
  documented comprehension aid, [GAG: highlight important words](https://gameaccessibilityguidelines.com/highlight-important-words/)).
  Avoid leaking hidden cards (repo rule) and avoid vague captions.
- **Don't modal-interrupt with a dialog mid-action.** Snap's doubling-cube prompt was a modal
  dialog in the middle of your turn and "pretty jarring because it interrupted you"; moving the
  decision to the end of the turn fixed it ([18:02](https://www.youtube.com/watch?v=HjhsY2Zuo-c&t=1082s)).
  For Love Letter, choices are required by the rules, but keep them on the table (seat light +
  prompt line) rather than a blocking popup that hides the board.
- **Keep a persistent, structured history that is the deduction surface.** A structured log that
  is complete per resolution (ADR-0007 ticket 26) makes "why did that happen?" answerable after
  the scene ends. Show the same actor → card → target → outcome grammar in the log; highlight
  key tokens; keep it scannable and let players reopen it. Don't animate the log like a ticker —
  users read at their own pace ([GAG: text prompts at own pace](https://gameaccessibilityguidelines.com/allow-players-to-progress-through-text-prompts-at-their-own-pace/)).
- **Pace robot turns so one story drains before the next.** NN/g's classic limits: ~0.1 s feels
  instant, ~1 s keeps flow of thought, ~10 s is the limit for holding attention; feedback is
  needed when delay is variable ([NN/g response times](https://www.nngroup.com/articles/response-times-3-important-limits/)).
  The server's 4.8–6.5 s narration slot (ADR-0011) sits inside that attention window and
  guarantees the queue never exceeds one scene. Also provide an adjust-speed setting and instant
  skip (already G10/G11); adaptive pacing is an accessibility expectation
  ([GAG: adjust game speed](https://gameaccessibilityguidelines.com/include-an-option-to-adjust-the-game-speed/),
  [GAG: avoid sudden unexpected movement](https://gameaccessibilityguidelines.com/avoid-any-sudden-unexpected-movement-or-events/)).
- **A resolved event must be visible as a state change, not just an animation.** Users must be
  kept informed of what is going on through feedback in reasonable time
  ([NN/g heuristic 1](https://www.nngroup.com/articles/ten-usability-heuristics/)). After a Guard
  misses, the table should still read "missed" (log entry + no elimination) so a player who
  glanced away can reconstruct the state.

## 5. Tactile / diegetic UI: seated in the scene vs pasted on

- **One seed, one material world.** Hearthstone's "find your seed" was a single physical image
  (box → table → tavern) that made every screen — board, collection, store, loading — feel like
  one object; the team warns it is resource-expensive, hard to expand, and can hurt navigation
  efficiency, so they compromise under "gameplay first" ([3:26](https://www.youtube.com/watch?v=axkPXCNjOh8&t=206s),
  [13:11](https://www.youtube.com/watch?v=axkPXCNjOh8&t=791s), [15:54](https://www.youtube.com/watch?v=axkPXCNjOh8&t=954s)).
  Our seed is already chosen (oxblood & gold court table, wax seals, tokens); everything should
  look made of the same few materials rather than generic panels placed on top.
- **What makes an overlay feel seated:** consistent shape language (same corner radii, angles,
  stroke weights), same light direction, contact shadows, and matching texture/colour family
  ([AAA UI art, 32:38](https://www.youtube.com/watch?v=kjbxxbmJCh0&t=1958s),
  [47:04](https://www.youtube.com/watch?v=kjbxxbmJCh0&t=2824s)). Younas notes that shadows, blur
  and shader treatment make UI feel connected rather than flat, and that a detached 2D HUD over a
  3D scene disconnects the player from the world ([48:03](https://www.youtube.com/watch?v=kjbxxbmJCh0&t=2883s)).
  In our 2D pseudo-depth client: panels that belong to the table (seat plaques, choice prompt,
  scoring seals) should sit on the table plane with the same drop shadow, perspective/rotation
  and material as cards; only chat/log/end-of-round panels may be screen-space glass.
- **Diegetic is good for simple, first-nature tasks; clear non-diegetic layers are good for
  complex ones.** Steph Chow: diegetic UI can bury crucial info or add friction when tasks are
  complex; League of Legends / Persona keep non-diegetic layers for complexity, and mixing both
  must be done consistently ([9:24](https://www.youtube.com/watch?v=ONYmBBZiBj8&t=564s), [10:17](https://www.youtube.com/watch?v=ONYmBBZiBj8&t=617s),
  [11:43](https://www.youtube.com/watch?v=ONYmBBZiBj8&t=703s)). A card game's simple actions
  (play, select, protect) belong in-world; the deduction log, chat and settings are legitimate
  utility layers.
- **Readability trumps decoration.** "Am I sacrificing readability for style? … consider the
  risk you could be over designing your UI … in the decoration you could be distracting the
  player from the content" ([16:38](https://www.youtube.com/watch?v=ONYmBBZiBj8&t=998s)).
  Interactive elements must be distinct from non-interactive ones ([17:21](https://www.youtube.com/watch?v=ONYmBBZiBj8&t=1041s)).
  So: a border, shadow, emboss or glow is a *signal*, not wallpaper — if every panel has gold
  trim and a drop shadow, none of it marks "this can be clicked."
- **Cards are physical objects with viewing geometry.** UNO's redesign moved from a rigid tiled
  grid ("makes you feel like you're playing with a robot") to fanned, 3D cards on a table after
  watching real players hold cards in an arc, and lets a tapped card and its neighbours lift for
  comparison ([2:05](https://www.youtube.com/watch?v=XTu1_EDwWYs&t=125s), [3:28](https://www.youtube.com/watch?v=XTu1_EDwWYs&t=208s),
  [5:13](https://www.youtube.com/watch?v=XTu1_EDwWYs&t=313s)). Our fanned hand, bezier arcs and
  flip moments are the same move (G4/G10) — keep hover/selection motion in that same physical
  vocabulary (tilt, lift, settle) rather than swapping to a flat UI hover box.

## 6. Typography & hierarchy for dense tabletop info, and prompt phrasing

- **Type for scan-and-refer, not for reading paragraphs.**
  - Body/HUD: roughly 15–25 px on screen, 120–145 % line spacing, 45–90 characters per line,
    left-aligned; bold/italic sparingly; all caps only for short (< 1 line) labels; centred text
    sparingly ([Butterick, key rules](https://practicaltypography.com/summary-of-key-rules.html)).
  - Font choice: large x-height and open counters for legibility at distance; heavier weights at
    small sizes to avoid aliasing; **no more than two font variations**; never stretch a font;
    60–120 characters per line; allow ~40 % extra width for localisation and test the longest
    strings ([AAA UI art, 26:14](https://www.youtube.com/watch?v=kjbxxbmJCh0&t=1574s), [28:15](https://www.youtube.com/watch?v=kjbxxbmJCh0&t=1695s),
    [28:40](https://www.youtube.com/watch?v=kjbxxbmJCh0&t=1720s), [29:41](https://www.youtube.com/watch?v=kjbxxbmJCh0&t=1781s)).
  - Keep the calligraphic face (Cinzel Decorative) for identity moments — names, banners, seals —
    and a clean humanist sans (Inter) for captions, prompts and log.
- **Hierarchy is one focus area at a time.** Most important info near the viewer's focus,
  secondary info toward the periphery; a Western reading hierarchy starting top-left; "buttons
  look like buttons" ([AAA UI art, 17:34](https://www.youtube.com/watch?v=kjbxxbmJCh0&t=1054s), [18:34](https://www.youtube.com/watch?v=kjbxxbmJCh0&t=1114s)).
  On the table: (1) active/legal object, (2) prompt or outcome caption, (3) seat identity &
  tokens, (4) persistent log/utility. If everything is gold-bordered and 22–30 px, nothing is
  primary.
- **Contrast and separation.** Provide high contrast between text/UI and background; temp
  information must not sit far from the eye-line ([GAG: contrast](https://gameaccessibilityguidelines.com/provide-high-contrast-between-text-ui-and-background/),
  [GAG: eye-line](https://gameaccessibilityguidelines.com/avoid-placing-essential-temporary-information-outside-the-players-eye-line/)).
  WCAG minimum contrast is 4.5:1 for normal text ([WCAG 1.4.3](https://www.w3.org/WAI/WCAG21/Understanding/contrast-minimum.html)).
  In an oxblood/gold palette, reserve the brightest luminance and the brightest gold for the one
  thing to look at now; body parchment should be dimmer than the accent ([luminance separation, 42:21](https://www.youtube.com/watch?v=kjbxxbmJCh0&t=2541s)).
- **Prompt phrasing: imperative + concrete scope + adjacency.** Schklar's example: "Draw up" was
  vague; "Draw up to five max cards / Move all your monsters" tells you what to do
  ([16:22](https://www.youtube.com/watch?v=911ZXqX3cSU&t=982s)). Root adds that prompts must not
  imply the reverse rule or the wrong actor — a prompt that read as an instruction was assumed
  to stack, and players inferred points were lost when they undid it ([15:22](https://www.youtube.com/watch?v=g0da1KBHZW0&t=922s)).
  Use plain, real-world language ([NN/g heuristic 2](https://www.nngroup.com/articles/ten-usability-heuristics/))
  and name the choice:
  - `Choose a seat to Guard` / `Name the card you think <Name> holds`
  - `Choose who receives the Prince`
  - `Play a card, or drag it to the table` (when a hand card is selected)
  - Keep the prompt next to the target area or the hand, not in a distant header; keep it under
    ~8 words where possible ([Marvel Snap, 16:17](https://www.youtube.com/watch?v=HjhsY2Zuo-c&t=977s)).
- **Special care for dense logs.** Each log line: actor in strong weight, card rank/name in
  accent, target in strong weight, outcome as a short verb phrase; never bury the outcome. Use
  consistent grammar so players learn the pattern in one round ([NN/g consistency / recognition](https://www.nngroup.com/articles/ten-usability-heuristics/)).

## 7. Common failure modes / anti-patterns

1. **Gold-bordered boxes on everything.** A uniform border/shadow/weight on every panel, button
   and seat removes the hierarchy that tells the eye where to go; decoration can distract from
   content ([Immersive UI, 16:38](https://www.youtube.com/watch?v=ONYmBBZiBj8&t=998s),
   [AAA UI art, 17:43](https://www.youtube.com/watch?v=kjbxxbmJCh0&t=1063s)).
2. **Badge soup.** A chip for "turn", "protected", "out", "robot", "reconnecting" on every seat
   makes state something to *read* instead of *see*: Hearthstone removed on-screen text because
   "nobody reads", and too many numbers clutter the play space and even forced mechanic changes
   ([18:01](https://www.youtube.com/watch?v=axkPXCNjOh8&t=1081s), [19:29](https://www.youtube.com/watch?v=axkPXCNjOh8&t=1169s)).
3. **Modal prompts that cover the board.** Mid-turn dialog boxes interrupt flow and hide the
   context needed to answer; resolve choices on the table and at the end of the beat
   ([Marvel Snap, 18:02](https://www.youtube.com/watch?v=HjhsY2Zuo-c&t=1082s)).
4. **Unreadable log tickers.** Auto-scrolling, unformatted lines; details hidden behind click;
   text that vanishes before it can be read. Users read at different speeds; highlight key words
   and preserve history ([GAG: own pace](https://gameaccessibilityguidelines.com/allow-players-to-progress-through-text-prompts-at-their-own-pace/),
   [GAG: highlight important words](https://gameaccessibilityguidelines.com/highlight-important-words/)).
5. **Click-to-reveal critical state.** Slay the Spire's "next move" required selecting each enemy;
   players forgot it and viewers couldn't follow — replacing it with always-visible intent icons
   was the fix ([5:08](https://www.youtube.com/watch?v=r_BPJzNPF6M&t=308s)).
6. **Status by colour only.** Red/green "protected/out" chips fail red-green colour blindness and
   low-contrast displays; add shape/position/pattern and a text or tooltip fallback
   ([WCAG 1.4.1](https://www.w3.org/WAI/WCAG21/Understanding/use-of-color.html), [Okabe & Ito](https://jfly.uni-koeln.de/color/)).
7. **Icon flavour that invents rules.** Skulls, guns and knives on a board made playtesters
   assume death and combat mechanics that didn't exist ([Board UX, 10:19](https://www.youtube.com/watch?v=911ZXqX3cSU&t=619s)).
   Decorative iconography that reads as a rule is a functional bug.
8. **Over-built diegesis at the cost of play.** Physical/skeuomorphic UI is expensive and can
   slow navigation; when it hurts players, "gameplay first" ([13:11](https://www.youtube.com/watch?v=axkPXCNjOh8&t=791s),
   [15:54](https://www.youtube.com/watch?v=axkPXCNjOh8&t=954s)).
9. **Controls that move or require precision.** Auto-advancing prompts, tiny targets, or
   moving targets cause misclicks; keep targets stationary and spaced
   ([GAG: stationary](https://gameaccessibilityguidelines.com/make-interactive-elements-that-require-accuracy-eg-cursor-touch-controlled-menu-options-stationary/),
   [GAG: large & spaced](https://gameaccessibilityguidelines.com/ensure-interactive-elements-virtual-controls-are-large-and-well-spaced-particularly-on-small-or-touch-screens/)).
10. **Copying a mode's chrome instead of its signal.** A pill labelled "Your turn" is not a turn
    indicator; the signal is the lit, elevated, actionable seat. Likewise a "select a target"
    label is weaker than dimming the table and lighting the legal seats ([Marvel Snap, 41:43](https://www.youtube.com/watch?v=HjhsY2Zuo-c&t=2503s)).

## Implications for our Godot Love Letter client

1. **Replace the badge row with a lit-seat system.** `screens/game.gd` currently adds `_badge()`
   chips for turn, protected, out, reconnecting and robot (around lines 591–609 and 638–654) plus
   a global `_turn_banner`. Move turn to the table: warm pool/key light + slight lift on the
   active seat's tableau and hand, non-active seats dimmed; keep wording only in tooltips/log.
   Implement as a `TableLighting`/`SeatState` helper using `modulate`/`CanvasModulate`/
   `PointLight2D` (see [Godot 2D lights](https://docs.godotengine.org/en/stable/tutorials/2d/2d_lights_and_shadows.html)),
   not extra panels.
2. **Give every seat one physical status prop.** Handmaid protection = a wax-seal token/veil
   seated on the medallion (cover position + distinct silhouette + brief stamp motion when
   applied; hand fanned down). Out = seat lights extinguished, remaining card face-down/slid
   away. Reuse `theme/token_seals.gd` and `theme/seat_medallion.gd` material vocabulary so these
   read as table objects, not chips.
3. **Make `pendingChoice` a table mode.** In `game.gd`/`interaction.gd`, when
   `interaction.is_my_choice()`: darken/desaturate the table slightly, brighten and gently float
   only seats where `is_target_selectable()` is true, dim or inert the rest (no hover/selection),
   and put the prompt line beside the legal targets. Guard's rank step then shows a compact
   rank-chip row at the target. Keep click-select + confirm and add a short input cool-down after
   commit to prevent double-submits.
4. **Keep card moments in one grammar and caption them at the point of impact.** Use ADR-0007's
   Use → Travel → Effect order; put a ≤8-word verdict caption next to the target/seat ("Guard
   misses — no Priest", "Baron wins — Princess discarded") with actor/card/target emphasised in
   type. Never leak hidden cards; on a miss, show the miss state at the target and log it.
5. **Treat the log as the persistent deduction surface, not a ticker.** Render structured
   entries with a fixed grammar and emphasis weights (actor, card, target, outcome), keep it
   scrollable/reopenable, and mirror the same phrasing as captions. Don't auto-advance it.
6. **Preserve pacing but let the reader drive.** Keep the server's narration slots (ADR-0011) so
   robot turns drain one scene at a time; keep click/Space instant-finish and the reduced-motion
   path identical (G10/G11). Show a stable "waiting on <Name>" state on the active seat during
   robot beats rather than flashing a banner.
7. **Codify type and colour roles in `theme/court_style.gd` / `palette.gd`.** One body face
   (Inter) at ~20–24 px equivalent, ~1.25–1.4 line height, left-aligned; Cinzel only for names,
   seals and banners; gold border only for interactive/focus/primary objects, and a dimmer,
   lower-contrast treatment for passive panels. Reserve the brightest luminance for the one
   actionable thing; check contrast against the oxblood table and test at 16:9 minimum size.
8. **Fix prompt copy and placement.** Replace generic hints with concrete imperatives naming
   the action and target ("Choose a seat to Guard", "Name the card you think <Name> holds",
   "Choose who receives the Prince"); place the prompt near the hand/target area; keep cancel
   (Escape/right-click/re-click) visible in the prompt's affordance.
9. **Use motion only where it carries state.** Add one slow, low-amplitude "breathing" glow for
   the active seat and a one-shot settle when a card lands; no ambient moving decoration. All
   state cues must remain readable as a static frame (motion-off / reduced motion).
10. **Test icons/props at real size on the real table background.** Before shipping a seal or
    glyph, render it at its smallest in-game size against the oxblood/walnut surface and run the
    "squint test"; prefer a simple, distinct silhouette over fine detail (Root's whiskers).

