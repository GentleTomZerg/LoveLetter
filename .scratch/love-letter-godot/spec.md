# Love Letter — Godot client

**Status:** active — 1/11 tickets resolved

**Type:** spec

**Effort:** love-letter-godot

## Problem Statement

The web client plays well, but a browser cannot deliver the feel of a real
card game: card motion, table composition, a fanned hand, and the physicality
of play. The server runs correctly and is client-agnostic (raw JSON over
`/ws`, no browser coupling, static serving optional), so nothing on the server
needs to change. The goal is a native Godot 4 desktop client that plays the
same game against the same server — rules, robots, rooms, privacy, reconnect
all unchanged — with a professional "real card game" table. Decisions G1–G17
in `DESIGN.md`; ADR-0013 (second client on a frozen protocol) and ADR-0014
(Godot-native presentation over pure state).

## Solution

- **Second client on a frozen protocol** (ADR-0013) — Godot speaks the same
  `ClientPacket`/`ServerPacket` JSON over `/ws`; the web client remains the
  zero-install fallback; the Node server and `core` are unchanged.
- **Thin, online-only** — no engine, robot, or rules logic in GDScript;
  robots and rooms stay server-side.
- **Godot-native presentation** (ADR-0014) — 2D layered cards with
  pseudo-depth on an "oxblood & gold court table"; a `TableDirector` node
  queues reusable moment `.tscn` scenes (`AnimationPlayer`/`Tween`) and
  `await`s each before the next; moments stay inside the ADR-0011 robot
  pacing slot (~0.6–1.5s each).
- **Pure GDScript state core** — exact port of `buildView`/`reduceView`
  semantics, log→moment grouping, held-draw ledger, and log formatting;
  verified by JSON fixtures generated from the TypeScript server and replayed
  by a zero-addon headless GDScript test runner.
- **Screens** — Home (name, server URL, create/join, live room directory,
  auto-resume), Lobby (seats, code/copy, start-with-robots), Game (tabletop
  stage, hand fan, click-confirm + drag-to-play, tap-the-seat choices, Guard
  rank chips), overlays (log history, chat, round/match panels, errors).
- **Look & feel** — bundled OFL display + HUD fonts via a `Theme`; existing
  rank-keyed card PNGs; rich bounded card moments; click/Space skips the
  current moment; in-app Reduce motion toggle.
- **Platform** — macOS desktop first, 16:9 landscape, resolution-independent;
  unsigned `.app` export zip, friends right-click → Open; web fallback.
- **Toolchain** — GDScript on Godot 4.x stable (install via
  `brew install --cask godot`), project at `packages/client-godot/`
  (`.godot/` and export builds gitignored), hybrid `.tscn` + GDScript.

## Standing contracts

- **Server and engine stay untouched** — `/ws` protocol is the frozen contract;
  fixture replay catches drift (ADR-0013).
- **Privacy is per-viewer** — only the seat's own private payloads fold into
  their hand/peek; the reducer mirrors the web fold exactly (ADR-0014).
- **Held draws** — draws are withheld from the displayed board until their
  moment plays; Countess collision and burned-card draw edge cases carry over.
- **Pacing bound** — a moment's duration stays within the server's narration
  slot floor (ADR-0011); changing moment durations triggers a slot re-check.
- **Reduced motion / skip** — both finish the current moment instantly and
  release held draws immediately.
- **Tabletop contracts carry over** — stage never scrolls; the choice slot
  never covers the seats; the deduction surface (discard piles, hand counts,
  log) stays readable.
- **Codes, not text** — every displayed string is formatted client-side from
  server codes/params (ADR-0004/0005); en only in v1, structured for zh later.
- **Trademark-safe and private** — role titles only; existing card PNGs stay
  private/LAN-only until their license is verified or replaced (ADR-0014).
- **Zero addons, GDScript only** — pure logic tested headless with the
  project's own runner; UI verified by playtest.

## Tickets

| # | Ticket | Blocked by | Status |
|---|---|---|---|
| 01 | godot-project-scaffold | — | resolved |
| 02 | protocol-transport-and-fixtures | 01 | ready-for-agent |
| 03 | view-state-port | 02 | ready-for-agent |
| 04 | log-format-and-messages | 03 | ready-for-agent |
| 05 | moment-grouping-and-held-draws | 03 | ready-for-agent |
| 06 | table-director-and-moment-scenes | 05, 01 | ready-for-agent |
| 07 | home-and-connection | 04 | ready-for-agent |
| 08 | lobby-and-robots | 07 | ready-for-agent |
| 09 | game-table | 06, 08 | ready-for-agent |
| 10 | narration-chat-log-and-end-panels | 09 | ready-for-agent |
| 11 | reconnect-and-export | 10 | ready-for-agent |

## Out of Scope

- Rules manual, zh locale, and sound (sound is deferred to v1.1; rules manual
  and zh are tracked as follow-ups).
- 3D table, offline/local engine, hot-seat pass-and-play.
- Windows/mobile targets in v1 (layout stays resolution-independent so they
  can come later), signing/notarization.
- New card art / resolving card-art licensing.
- Any server change or new protocol packet.

## Testing strategy

- **Headless GDScript runner** (`godot --headless --path packages/client-godot
  --script res://tests/run.gd`) — reducer fold, log formatting, moment
  grouping, held-draw ledger, hand/card interaction state.
- **Fixture replay** — a `packages/server` script exports real snapshot +
  event fixtures (public and per-seat private payloads) into
  `packages/client-godot/tests/fixtures/`; TS tests assert the server still
  emits matching packets and Godot tests fold/parse the same fixtures.
- **Playtest** — Godot client against the real server: two Godot clients or
  Godot + web browser; room directory, lobby/robots, full match, chat, grace
  and reconnect, reduced motion + click-skip, macOS export launch.
