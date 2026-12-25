# 11 — Reconnect and macOS export

**Effort:** love-letter-godot

**What to build:** the socket-drop/reconnect experience, the macOS export
build, and the end-to-end playtest.

**Blocked by:** 10

**Status:** ready-for-agent

## Scope

- Reconnect UX: socket drop while seated shows connection status/grace
  ("reconnecting…"), `playerGone`/`playerBack` away badges on seats, auto
  resume on reconnect with stored `playerId` and the last applied event id
  (snapshot + missed events folded without double-apply), clean fallback to
  Home when the room is gone; deliberate `leave` never auto-resumes.
- macOS export preset (unsigned `.app`, zipped artifact in `builds/`, not
  committed): app name/icon (from `logo.png`), default window size 16:9
  resizable with minimum size, macOS desktop category; README section with
  the friend-facing instructions (unzip, right-click → Open, connect to the
  server URL / tunnel URL; web client as fallback).
- End-to-end playtest against the real server: two Godot clients or Godot +
  web browser; room directory, lobby with robots, full match, chat, grace
  reconnect mid-match, leave/roomClosed, reduced motion toggle, click/Space
  skip, export launch on a clean macOS user account.
- Fix any issues found and record the playtest result on this ticket.

## Tests

- Headless: resume fold with fixtures (lastEventId semantics, snapshot +
  replay), identity persistence and clearing.
- Manual: reconnect mid-match keeps the seat and hand; export launches on
  another Mac with right-click → Open; full match vs a web-client friend.

## Comments

- **2026-12-25 (note from ticket 02)** — Godot 4.8's `WebSocketPeer` can drop a data packet that arrives in the same poll as a close frame: observed against the real server, which sends `roomClosed` and calls `ws.close()` immediately, the browser/Node client receives `roomClosed` but Godot sees only a close (probe with raw `WebSocketPeer` lost a `nextRound` packet sent right before close). `Net.poll()` drains buffered packets before reporting the close, but ticket 11 must not assume `roomClosed` always arrives. Planned fallback: on an unexpected disconnect while seated, reconnect a fresh socket and send `resume {playerId, lastEventId}`; `no_seat_found` proves the room is gone → show the closed notice / return Home.
