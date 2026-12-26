# Love Letter — Godot pre-game, chat, table topology & Chinese

**Status:** active — 6/6 tickets resolved

**Type:** spec

**Effort:** love-letter-redesign

## Problem Statement

The Candlelit Parlour table itself landed, but the surfaces around it still
read like a web dashboard: Home and Lobby are bordered panels, boxed buttons,
a dropdown, a checkbox and form labels; chat is a dimmed modal that closes on
every send; the game table's top-left `Room / Round / Deck: n` rail duplicates
the deck count and its deck group collides with the left seat in 3p/4p. The
Godot client also shipped English-only (G14 deferred zh), while the web client
already speaks Simplified Chinese.

## Solution

"**The table before the deal**" — one candlelit-grammar vocabulary for every
Godot screen, no panels or borders:

- **Home — Foyer**: code-drawn rose hero + `Love Letter` wordmark (no bitmap
  crest); calling-card name; seal-chip capacity 2·3·4; wax-seal Create; live
  open tables as place-card rows; a four-slot inlaid code plaque; `EN/中文`
  and `Settings` inscriptions. Settings (server URL, Reduce motion, Language)
  live on a parchment sheet.
- **Lobby — Table set**: room code inlaid in the felt at table centre; copy
  code / copy invite inscriptions; seats already at the game's own ring
  positions (empty seats are face-down card backs); status line; wax-seal
  Start with robots; quiet Leave / Chat; the shared chat drawer.
- **Game — Heart hub**: shared kitty (deck stack, burned card, 2p face-up
  removals, count, round) fixed at table centre; opponent ring on the top arc
  for 2/3/4 players; narration/choice band above the hub; no meta rail; story
  ribbon bottom-right opens the unified drawer.
- **Chronicle | Chat drawer**: one non-modal parchment ledger sheet on the
  right with two tabs, shared by Lobby (chat only) and Game; chat input is
  pinned at the bottom and Enter sends without closing.
- **Verdicts**: round-end / match-end verdicts sit on the dimmed felt (seal +
  calligraphic text + wax-seal action, clean table behind); leave confirm is a
  parchment letter with ink text and an ink Close.
- **Chinese (zh-Hans)**: the full web `zh` dictionary ported verbatim plus zh
  Godot-only strings, zh card names and zh log formatting; bundled OFL CJK
  fallback subsets (Noto Serif SC Bold for display, Noto Sans SC Medium for
  HUD) behind the Latin faces; OS-locale detection on first launch with a
  persisted manual override; `EN/中文` chip on Home and a Language row in
  Settings.

## Standing contracts kept

- Server and engine untouched; `/ws` protocol frozen (ADR-0013); fixtures
  still guard state/log parity, now plus `messages-zh.json`.
- Fixed non-scrolling 1920×1080 stage; the only scroll in Game is the
  right-hand drawer; choice slot never covers seats; the drawer reflows the
  narration band into the free width while open.
- Card art stays the rank-keyed PNGs (baked English rules text unchanged,
  ADR-0006); every rendered card name, log line and chrome string localizes.
- Player names are never localized or altered; only UI copy and mock names.
- Breakpoints on Home/Lobby: settings/controls remain keyboard focusable
  (LitButton / SealButton / CodeEntry / CheckMark accept focus + Enter/Space).

## Decisions

See `DESIGN.md` G18–G24 and `docs/adr/0015-godot-chinese-typography.md`.
