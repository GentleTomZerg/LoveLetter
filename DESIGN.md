# Love Letter Online — Design

Primary design record. Source: grilling session (stateless `/grilling` primitive, handoff `love-letter-handoff.md` — every decision Q1–Q23 was settled and approved; nothing left open). Amended 2026-08-29: Q4 (bots) revisited in a `/grill-with-docs` session — decisions B1–B10 below, recorded as ADR-0009/0010 (B4 revised 2026-08-30 — ADR-0012); implementation spec and tickets under `.scratch/love-letter-bots/`. Amended 2026-12-25: a second, native Godot desktop client added in a `/grill-with-docs` session — decisions G1–G17 below, recorded as ADR-0013/0014; implementation spec and tickets under `.scratch/love-letter-godot/`. Amended 2026-12-26: Godot pre-game, chat, table topology and Chinese support — decisions G18–G24 below, recorded as ADR-0015 and implemented under `.scratch/love-letter-redesign/`. Amended 2026-12-26: Godot card-moment animation grammar — decisions G25–G31 below, recorded as ADR-0016 and implemented under `.scratch/love-letter-animation/`. Rules details live in `docs/love-letter-rules-spec.md` (authoritative, cited); art licensing in `docs/love-letter-art-research.md`.

## The project

**"Love Letter Online"** — server-authoritative multiplayer Love Letter: original 16-card deck, 2–4 players, full multi-round matches scored by tokens of affection (target: 7/5/4 by player count), played in a web browser. Local-first (LAN play), but architected so hosting is a config step later.

## Goals (Q1)

1. **Learning project** — the user is learning TypeScript: clean, explainable code over cleverness.
2. **Playable with friends** — it must actually work for friends on a LAN.

## Locked decisions (Q1–Q23)

| # | Decision | Choice | Note |
|---|---|---|---|
| Q1 | Purpose | Learn TS **and** playable with friends | Clean code + it must actually work |
| Q2 | Ruleset | Original 16-card, 2–4 players | Engine ruleset-agnostic enough that an extended deck is a config change |
| Q3 | Client | Web browser | — |
| Q4 | Bots | **Now — decision set B1–B10 below** | Q4 revised 2026-08-29; original: later, not v1 |
| Q5 | Deployment | Local-first, deploy-ready | Single Node process, state in memory |
| Q6 | Client stack | **React + Vite** | Server owns all state → client stays thin |
| Q7 | Networking | **Raw WebSocket** (`ws` server-side, native browser `WebSocket`) | Turn-based → tiny message volume; learn the real protocol |
| Q8 | Server runtime | **Node 22** | — |
| Q9 | Repo | **npm workspaces monorepo** | `core` / `server` / `client` |
| Q10 | Match structure | **Full multi-round with tokens** (7/5/4) | Scoreboard + rematch |
| Q11 | State model | **Server-authoritative engine + event log** | Clients render from event stream; log powers reconnect/replay/debug |
| Q12 | Disconnect | **Grace + auto-fold** | 60s grace; if their turn comes and still gone → out of the round; rejoin next round |
| Q13 | Turn timer | **None** | Soft clock maybe later |
| Q14 | Chat | **Simple free-text room chat** | ~30 lines on the WS layer; friends-only |
| Q15 | UI polish | **Functional-clean** | Readable cards, log, scoreboard; no *decorative* animation — card-moment motion is functional and reduced-motion aware (ADR-0007) |
| Q16 | Testing | **Vitest on `core`** | Per-card suites + rulings + random-play full-match simulation |
| Q17 | Rules rulings | **Adopt all four** (see below) | Matches AEG later editions / Board Game Arena |
| Q18 | Lobby | Creator picks capacity (2–4), **auto-start when full** | Rooms always support 2 |
| Q19 | MVP scope | **As proposed** | Lobby → full match → chat → event log → functional UI → engine tests |
| Q20 | Deploy target | **Local + on-demand tunnel for remote play** | `scripts/play.sh`: free cloudflared quick tunnel (https URL per session, no account) over the local server — matches "open it when a friend wants to play". Always-on hosting (Vercel/Render/Bonto/Fly) deferred: Vercel WS beta caps at 300s & pins connections to one instance; Render/Bonto free tiers sleep on idle; Fly has no free tier |
| Q21 | Card art | **User-provided PNGs** (rank-keyed in `client/public/cards`) | Replaces the game-icons plan; source/license TBD |
| Q22 | Room discoverability | **Open rooms are discoverable** | Home lists every open room (lobby, free seat) live over the WS; codes stay the join handle — ADR-0008 |
| Q23 | Entry + waiting-room UX | **Two-card Home, shareable Lobby** | Home: Start/Join cards + one shared persisted name; Lobby: card-back seats, copy-code + invite link; hostless stays |


## Bots — revisits Q4 (2026-08-29)

| # | Decision | Choice | Note |
|---|---|---|---|
| B1 | Why robots | **Solo practice + friend-filling**; live QA/demo are free side-effects | the engine is stable now, so Q4's "later" arrived |
| B2 | Where robot turns come from | **Headless driver in `core`** — `robotIntent(state, kind)` (pure state→intent), applied by the server like any intent; server owns timing | ADR-0009; not a protocol client, not engine-embedded |
| B3 | How robots enter | **"Start with robots" lobby button** — fills every empty seat with a robot and deals; any seated human may press | no robot-count picker: robot count = seats humans didn't take; rooms always start full |
| B4 | Difficulty | **Random legal play v1**; follow-up revised 2026-08-30 → **`'strong'` brain**: belief-state search — exact 2p expectimax, belief-weighted MCTS 3–4p, public-info only, match-win objective | ADR-0012, issue 05 — replaces "light heuristics" |
| B5 | Human takeover | **Lobby-window only — never mid-match** | rooms stay closed to joins, robot seats or not; ADR-0010 |
| B6 | Turn pacing | **One narration slot per action** (~4.8–6.5s, ADR-0011) | so every robot move's story drains before the next — the client queue never exceeds one scene, robot and human identical; fast mode is a deferred toggle |
| B7 | Identity | **Always labeled a robot** — distinct name pool + robot marker, `robot` flag on PlayerView, locale entries (ADR-0004) | honesty with friends; matters once heuristics land |
| B8 | Round continuity | **Robots auto-advance rounds** after a beat; rematch stays human-driven | resolves server/03: server-side idempotent `nextRound` — a stale human click is a silent no-op, never an error banner |
| B9 | Room lifecycle | **Robots are seats like any other** — no socket, no grace/fold/gone, no chat; decay rules unchanged | a robot room dies when the last human socket leaves |
| B10 | Directory | **Unchanged** — open robot rooms list and wait; full started rooms never list | "Start with robots" rooms fill instantly, so they never list |

Prose: robot RNG is per-room and unseeded in production (matches feel varied), seeded in tests (ticket-04 sim unchanged); the driver lives in `core/src/bot.ts`, with the sim's random picker folded under/alongside it.

## Godot client — a second, native client (2026-12-25)

| # | Decision | Choice | Note |
|---|---|---|---|
| G1 | Purpose | Learn Godot **and** get a tactile real-card-game tabletop; the Godot client **coexists** with the web client | web stays the zero-install fallback — ADR-0013 |
| G2 | Server stance | **Zero server changes**; the `/ws` JSON protocol is a frozen contract | Godot is just another client |
| G3 | Client scope | **Thin, online-only** client — no local engine, robots, or hot-seat | engine/brain stay TS; offline is a separate project |
| G4 | Presentation medium | **2D layered with pseudo-depth** — shadows, fanned hand, bezier arcs, flips (revises Q3 for this client) | not a 3D table — ADR-0014 |
| G5 | Visual direction | **Oxblood & gold court table** — burgundy/walnut table, gold accents, parchment panels, wax-seal red; matches existing card back/logo | HUD text in bundled clean fonts, calligraphic display titles |
| G6 | Layout | Keep the web **tabletop information architecture and standing contracts** (fixed non-scrolling stage, choice slot never covers seats, readable discard piles, log/chat overlays); Godot-native layout and motion, not pixel-matching. **Amended 2026-12-26 (G18–G21):** table topology is the Heart hub; pre-game is the table before the deal; the story/chat overlays become one non-modal right-hand drawer | tabletop spec contracts carry over |
| G7 | Card art | **Reuse the existing rank-keyed PNGs** for v1; provenance/license unchanged (private/LAN only) | revisit art as its own project |
| G8 | Architecture | **Godot-native `TableDirector`** + reusable moment `.tscn` scenes (`AnimationPlayer` for authored motion, `Tween`/`Path2D` for target-dependent motion); **hybrid** authoring (`.tscn` in editor + GDScript logic/layout) | not a literal Story port — ADR-0014 |
| G9 | State core | **Exact port of `buildView`/`reduceView` semantics** + log→moment grouping + held-draw ledger in pure GDScript; **server-generated JSON fixtures** replayed in TS and Godot tests; **zero-addon headless GDScript test runner** | catches protocol drift |
| G10 | Motion | **Rich bounded card moments** (~0.6–1.5s each, inside the ADR-0011 robot narration slot); **click/Space finishes** the current moment instantly | card moments are the point |
| G11 | Reduced motion | **In-app toggle** (persisted in `user://`): the director finishes every moment instantly; held draws release immediately | same instant-finish path as skip |
| G12 | Card interaction | **Click-select + confirm** primary, **drag-to-table** alternative; choice prompts keep the web's tap-the-seat pattern (Guard's second step is rank chips) | no accidental plays |
| G13 | Connection & resume | Home has an editable **server URL** (default `ws://localhost:3001/ws`, last-used saved in `user://`); a stored `playerId` **auto-resumes** the last seat on launch, falling back to Home on failure; intentional `leave` clears it | mirrors web refresh behavior |
| G14 | v1 scope | **Playable parity**: Home + live room directory, Lobby + start-with-robots, Game + choice prompts, chat, log/history, reconnect/resume. **Defer**: rules manual, sound (v1.1). **Amended 2026-12-26 (G22–G23):** Simplified Chinese (zh) ships — full web dictionary parity + Godot extras + zh card names/log lines, auto-detected from the OS with persisted manual override. **Amended 2026-12-26 (G32):** sound (v1.1) ships — CC0 medieval theme + per-moment cue stings | zh and sound no longer deferred |
| G15 | Platform & distribution | **macOS desktop first**, 16:9 landscape, resolution-independent; unsigned `.app` zip, friends right-click → Open, web fallback | no notarization in v1 |
| G16 | Typography | **Bundle OFL fonts** in the project via a `Theme` resource (calligraphic/serif display + clean readable HUD face). **Amended 2026-12-26 (G22):** bundle weight-pinned OFL CJK fallbacks behind both faces — Noto Serif SC Bold (display) + Noto Sans SC Medium (HUD) — as generated subsets | consistent across machines, incl. Chinese |
| G17 | Toolchain | **GDScript on Godot 4.x stable** (GDScript only, zero addons, installed via `brew install --cask godot`); project lives at `packages/client-godot/` in the monorepo | `.godot/` and export builds gitignored |

## Godot redesign — pre-game, chat, table topology & Chinese (2026-12-26)

| # | Decision | Choice | Note |
|---|---|---|---|
| G18 | Pre-game language | **"The table before the deal"** — same candlelit felt and grammar as the table: no panels, borders, boxed buttons, dropdowns or checkboxes; quiet gold/ink inscriptions that brighten on hover, wax-seal primaries. Home is the **Foyer** (code-drawn Rose hero + `Love Letter` wordmark, calling-card name, seal-chip capacity 2·3·4, wax-seal Create, open-table place-card rows, four-slot inlaid code plaque, `EN/中文` + `Settings` inscriptions). Lobby is **Table set** (room code inlaid in the felt, seats already at their game positions with face-down card backs for empty seats, copy actions, wax-seal Start with robots) | bitmap `logo.png` crest no longer used on Home; prototype `.scratch`-approved; Rose hero chosen over Proposal/Wordmark |
| G19 | Game topology | **Heart hub**: shared kitty (deck stack, burned card, 2p face-up removals, count numeral, round) fixed at table centre; opponent ring on the top arc — 2p top-centre, 3p upper-left/right, 4p upper-left/top-centre/upper-right; narration/choice band above the hub; own dock bottom-left, hand bottom-centre, ribbon bottom-right | removes the top-left `Room / Round / Deck: n` rail and its 3p/4p deck/seat collision; room code lives in Lobby / leave confirm only |
| G20 | Chronicle + Chat | **One non-modal right-hand parchment drawer** (`Chronicle | Chat` tabs) shared by Lobby (chat only) and Game; chat input pinned at the bottom, Enter sends and keeps the drawer open; ribbon / Chat toggle opens it, unread dot when closed; narration compacted into the free width while open; 4p right seat sits behind the open drawer | replaces the dimmed chat modal + separate log overlay |
| G21 | Verdicts | Round/match verdicts **on the felt** (seal ornament + calligraphic verdict + wax-seal action on a clean table: hub, narration, ribbon and controls hidden); leave confirm as a **parchment letter** with ink copy, ink Close top-right and wax-seal Leave beneath | medium chosen by role (drama for results, form for confirm) |
| G22 | Chinese typography | Bundle weight-pinned **OFL Noto Serif SC Bold** (display fallback) + **Noto Sans SC Medium** (HUD fallback) as subsets (GB2312 + punctuation + dictionary chars, built by `scripts/build_cjk_fonts.py`); Latin faces stay Cinzel Decorative / Inter; `theme/fonts.gd` + `FontVariation` resources | ADR-0015 |
| G23 | Chinese UI | Port the web `zh` dictionary verbatim (`ZH`), add `ZH_EXTRA` for Godot-only strings, zh card names and zh log formatting; parity fixture `messages-zh.json` generated from TS; locale auto-detects from `OS.get_locale()` on first launch, manual override persisted in `user://`; `EN/中文` chip on Home + Language row in the Settings sheet | server never sees the locale; per-client like the web (ADR-0004) |
| G24 | Controls | Seal-chip capacity buttons; four-slot `CodeEntry` (uppercase alnum, paste, Enter); parchment Settings sheet behind the Settings inscription (Server URL, Reduce motion ink check, Language); reusable `LitButton`, `SealButton` primaries | all keyboard focusable (Enter/Space) |

## Godot card-moment animation grammar (2026-12-26)

| # | Decision | Choice | Note |
|---|---|---|---|
| G25 | Draw (Draw A · hold & land) | A playing `draw` moment **holds its own draw**: hand/deck counts stay pre-draw for the whole flight; the card flies deck→hand slot face-down, flips face-up at the slot (own stream only) and **becomes the hand card** when the draw releases at `moment_finished`; existing cards slide aside; opponent draws fly deck→seat with the count ticking on landing; round-start deal unchanged | director story position holds a `draw` moment at the previously told entry; private draw name stays actor-only |
| G26 | Action (Action C · hub sentence) | Every card action opens with the played card lifting to the hub and a localized inscription `<Actor> [card] → <Target>` (`HERSELF` / `FORCED` / `OUT` / `no target`; viewer acting = `You`/`你`); hub hides while it shows; sentence holds through the effect; card then settles in the actor's discard pile; the moment scene owns the narration-band caption while playing | covers `play`, `discard`, `peek`, `guard`, `baron`, `prince`, `king`; new `prince`/`king` pieces |
| G27 | Guard result (Guard A · claim at the seat) | Named card appears face-up beside the accused seat, seat glows, accused card back flies to meet it and flips face-up **only on a hit**; a miss dims/tilts the claim and returns the hidden card | caption sequence accuse → hit/miss → out |
| G28 | Baron result (Baron B · verdict at loser's seat) | Winner's seat glows gold; the loser's **publicly revealed** card flips beside the loser's seat; verdict caption sits at the point of impact; tie reveals nothing and says so; backfire reveals the actor's own card | never shows the winner's hidden hand; Godot-only `anim.baron.*` extras |
| G29 | Elimination (Elimination B · candle dies) | Warm glow fades, medallion dims, hand fan vanishes, smoke rises, OUT wax seal lands, name greys; plays for every elimination cause (card or fold) with the cause's caption; also runs inside a Prince moment when the Princess is discarded | own dock uses the smaller medallion geometry; seal text localized (`OUT`/`出局`) |
| G30 | Card input (double-click to play) | Remove the per-card **Play chip**: single click selects/lifts, clicking the selected card again (double-click) commits the play; drag-to-table, Enter-confirm, right-click/Esc cancel kept | no accidental plays |
| G31 | Pacing | Card-play moments (with Action C prelude) ≤ 2.2 s, draw ≤ 1.5 s, elimination ≤ 2.0 s, banners 2.8 s — all under the server's 3.5 s advance-slot floor (ADR-0011) | `moment_durations.gd` ceilings guard the bounds |
| G32 | Sound (v1.1) | **CC0 audio, selected by ear** in `prototype/audio_prototype.tscn`: RandomMind's *Minstrel Dance* loop as the table theme; cue stings for draw/play/discard/reveal/out (Kenney card foley, PWL bell, Kenney heavy bell), round win/lose (Kenney steel jingle, Robin Lamb short clip), match win/lose (RandomMind Victory/Defeat Themes). `app/audio.gd` (Node owned by `main.gd`, passed to `Game`) plays one cue per `TableDirector` moment kind and the round/match verdict sting when each overlay first appears; `Music` / `Sound effects` ink checks join the Settings sheet and persist in `Prefs` (`music_on`, `sfx_on`); action cues are suppressed under Reduce motion (a drained burst has no visual sync) while verdict stings still play. Credits/provenance in `assets/audio/CREDITS.md` | prototype folder keeps the full audition set |
| G33 | Narration speed | Settings sheet gains **Narration speed** — `Slow` 0.6× / `Normal` 1× / `Fast` 1.4×, persisted in `Prefs` (`narration_speed`). `TableDirector.speed_scale` passes it as `context["speed_scale"]`; each moment scales all authored motion through `Tween.set_speed_scale` + `AnimationPlayer.speed_scale` (helper offsets, holds and fades stay in base seconds). `round_banner` never slows below 1× so it still drains inside the server robot advance slot (ADR-0011); `match_banner` may slow. Click/Space still skips the current moment and Reduce motion still finishes instantly | slow ≈ 1.67× longer; only Godot client |

## Stack

- npm workspaces monorepo: `core` / `server` / `client`
- `core`: pure TypeScript, zero dependencies, deterministic
- `server`: Node 22 + `ws`, in-memory rooms
- `client`: React + Vite, no router
- `client-godot`: Godot 4.x (GDScript) native macOS desktop client — second client on the same `/ws` protocol (ADR-0013/0014)
- Tests: Vitest on `core`; headless GDScript runner + server-generated protocol fixtures for `client-godot`

## Repo layout

```
love-letter/
├── packages/
│   ├── core/        # engine: types, state, intents, events, rulings — no I/O
│   │   └── test/    # Vitest suites (per-card, edge rulings, full-match sim)
│   ├── server/      # http + ws, room registry, event log, reconnect, chat relay
│   ├── client/      # React app: Home → Lobby → Game, renders from event stream
│   └── client-godot/ # Godot 4.x native client: TableDirector + moment scenes (ADR-0013/0014)
└── package.json     # workspaces, dev scripts (dev = run server + client)
```

## Engine (`core`)

- **State**: `phase` (lobby → round → roundEnded → matchEnded), per-player `{hand, protected, out, tokens, discardPile}`, `deck`, `burned` (face-down removed card), `faceUpRemoved` (2-player), `currentTurn`, `pendingChoice` (when an effect needs a target/guess).
- **Flow**: clients send **intents** (`playCard`, `choice`, `rematch`, plus `createRoom`/`joinRoom`/`nextRound`) → `apply(state, intent, rng?)` validates, resolves effects step-by-step, returns `{state, events[]}`. Illegal intents rejected, never guessed at. `apply` clones the state first (callers keep their reference) and is deterministic for a given `rng` — tests inject a seeded PRNG.
- **Event log**: every transition appends events (`cardPlayed`, `choiceRequired`, `handRevealed`, `playerEliminated`, `roundEnded`, `matchEnded`, …). Log powers reconnect replay and debugging.
- **Two-phase play**: some effects need a follow-up choice (Guard: pick player + name a card; Priest/Baron/Prince/King: pick player) → model `pendingChoice` states; the turn isn't over until resolved.

## Protocol (JSON over WebSocket)

- C→S: `createRoom {name, capacity}` · `joinRoom {roomCode, name}` · `playCard {which: 0|1}` · `choice {…}` · `nextRound` · `rematch` · `resume {playerId, lastEventId}` · `chat {text}` · `roomList` (Q22 — the room directory request) · `startWithRobots` (B3 — seat a robot in every empty seat and deal)
- S→C: `hello {playerId, roomCode}` · `snapshot {view, lastEventId}` · `event {id, event}` (stream) · `chat {from, name, text}` · `chatLog {messages}` (on resume) · `roomList {rooms}` (on request, and pushed to browsing sockets on the lobby-relevant transitions — Q22) · `error`
- **Join flow**: server sends `hello` → `snapshot` (the player's private view, including their own hand) → then streams `event`s. A joiner's snapshot already reflects their own join (and any auto-start), so the join-triggered batch goes only to pre-existing sockets — no double-apply. Draw/deal/peek events are public table state (the deck count, the shrink, a Priest's look) but carry the card only to the named player — other recipients see `card: null`, while the authoritative room log keeps the full event. Every `event` packet carries its log id; `snapshot.lastEventId` is the id the snapshot covers.
- **Reconnect**: socket drops → 60s grace (configurable; the seat is held). If their turn comes and they're still gone when the window expires, the server auto-folds them out of the round (a system-issued engine intent — hand revealed like any elimination); the seat stays for the next round. `resume {playerId, lastEventId}` rebinds the seat to a new socket and replays every event after `lastEventId`, filtered per-player (private card payloads stay private through replay); a client that kept its view folds the replay onto it, a fresh client uses the snapshot. A room whose last socket left is deleted after one grace window. A duplicate resume replaces the old socket.
- **Chat**: `chat {text}` is relayed to the whole room (echo included) and kept on a bounded room-side chat log, resent as `chatLog` on resume. ~30 lines on the WS layer; the engine never sees it.

> Engine status: complete for the original 16-card deck (tickets 02 + 03). All eight cards resolve in `resolvePlayedCard` — Guard/Priest/Baron/King/Prince ask for a target (and the Guard a card name) via `pendingChoice`; Handmaid protects; the Countess forces an immediate discard while holding the King/Prince; the Princess eliminates whoever discards her. Effects are mandatory even when self-destructive. Ticket 05 adds one system-issued intent: `fold` — the server folds a dropped player whose grace window expired when their turn comes (hand revealed like any elimination, open choice abandoned, seat kept for the next round; the last in-round player is never folded).

## Server

- Node http server serving the client build + WS upgrade.
- Room registry: `Map<roomCode, Room>`; Room = `{code, state, sockets, event log}`. In-memory only.

## Client (React)

- **Home**: name + create room (capacity 2–4) or join by code.
- **Lobby**: seats fill, room code shown, auto-start when full.
- **Game**: hand (click to play), discard piles in play order, public log (who played what — deduction requires this), choice prompts (target picker, Guard guess), Handmaid protection badge, scoreboard with tokens, rematch.
- **Chat**: sidebar, free text.
- Renders from the event stream (reducer rebuilding state from events).

## Testing

- Per-card effect suites (all 8), the four rulings as named tests, 2-player setup, token targets (7/5/4).
- **Random-play simulation**: thousands of full matches with random legal moves must never throw or deadlock.

## Art (Q21)

- **Card art: user-provided PNGs** in `packages/client/public/cards/` — one 903×1296 full-card image per rank (`1.png`–`8.png`), two card backs, and a logo. Files are rank-keyed so the image filenames never leak display names. (Source/license of the PNGs: TBD — confirm with the author before any public release; see the original game-icons plan below.)
- Original plan (superseded): game-icons.net icons (CC BY 3.0) on our own card frames, with the required one-line attribution screen. Research verified no complete open-licensed Love Letter set exists.
- **No proprietary art** and trademark-safe role titles only (no character names) still apply. Note: the provided rank-2 artwork is captioned "Spy" in its filename (the 2019 Z-Man name); the game displays the original 2012 name "Priest" regardless. Confirmed with the author (2025): the art itself reads as a Spy — regenerate/replace `client/public/cards/2.png` before any public release (the file is rank-keyed, so swapping the image is a drop-in change with no code edits).
- **License status (2025):** the PNG set's provenance is unconfirmed (the author cannot verify the source; the images carry no metadata, and no verified-license complete Love Letter set exists per the art research). The set stays private — LAN play only. Any public release is blocked until the license is confirmed or the art is replaced with verified-licensed originals.

## Rules core facts

- **Deck (16)**: Guard×5 (1), Priest×2 (2), Baron×2 (3), Handmaid×2 (4), Prince×2 (5), King×1 (6), Countess×1 (7), Princess×1 (8).
- **Setup**: 1 card removed face-down; **2-player also removes 3 face-up** (visible, unused for the round).
- **Tokens to win**: 2p → **7**, 3p → **5**, 4p → **4**. Round winner = last standing, or highest hand at deck-empty (tie → higher total of *discarded* values).
- **Effects are mandatory even when self-destructive** — e.g. forced self-Prince if everyone else is Handmaid-protected (can eliminate yourself holding the Princess).
- **Prince'd Princess = out, no replacement draw** (the discard clause overrides "draw a new card").
- **Countess** (7): must discard immediately whenever holding King or Prince — including right after a King trade. Does *not* trigger on the Princess. No effect when discarded.
- **Handmaid** (4): blocks being *chosen* by others' cards until the start of your next turn; does not block your own Prince or the Countess.
- **King** (6) trading the **Princess is legal** (a trade is not a discard). Cannot trade with a protected player; if all others protected, King does nothing.
- **Guard** (1): cannot name Guard; disallowed self-targeting (adopted ruling).
- Full detail + citations: `docs/love-letter-rules-spec.md`.

## Adopted rulings (Q17 — 2012 rulebook silent on these)

1. **Full tie** at round end (equal hand value *and* equal discard totals) → **all tied players get a token**.
2. **Countess after a King trade** → discard **immediately**.
3. **Guard self-targeting** → **disallowed**.
4. **2-player Prince empty-deck draw** → the **single face-down burned card** (face-up removed cards are never drawn).

Recorded as ADR-0001 (`docs/adr/0001-four-rules-rulings.md`). Ruling 1 makes a second edge reachable — two players reaching the match target in the same round — resolved as ADR-0002 (`docs/adr/0002-match-winner-on-simultaneous-target.md`).

## Gotchas

- **Trademark-safe naming**: use generic role titles only (Guard, Priest, …). Do **not** use character names (Prince Arnaud, Princess Annette — protected). "Love Letter" title is fine for private use; flag if public release is ever considered.
- **Research gaps flagged**: 2-player Prince empty-deck draw and Countess-after-trade timing have no 2012-official FAQ text — adopted rulings above (BGA/later-edition consensus); implement them, don't relitigate.
- **Fly.io**: NOT a guaranteed free tier → deferred. Keep the server a single containerizable Node process.
- **No sensitive data** in this project; nothing to redact.

## Build order (multi-session, via tickets)

1. Scaffold monorepo + tooling (workspaces, tsconfigs, vitest, dev scripts)
2. `core` engine + rulings — **test-first** (TDD; rules bugs hide here)
3. `server`: rooms, WS, event log, reconnect/grace
4. `client`: three screens, event rendering, chat
5. End-to-end playtest (two browser tabs), fix, polish
6. Art integration (game-icons)
7. **Bots** — decision set B1–B10 above; spec and tickets under `.scratch/love-letter-bots/`
8. Later milestones (not v1): deploy decision

Tickets live under `.scratch/love-letter/issues/` (see `docs/agents/issue-tracker.md`).
