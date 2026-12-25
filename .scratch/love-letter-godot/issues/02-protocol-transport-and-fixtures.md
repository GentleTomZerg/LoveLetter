# 2 — Protocol transport and fixtures

**Effort:** love-letter-godot

**What to build:** the Godot WebSocket client and a server-generated fixture
set that makes protocol drift a failing test in both languages.

**Blocked by:** 01

**Status:** resolved

## Scope

- Pure `Net` class in GDScript wrapping `WebSocketPeer`: `connect(url)`,
  `poll`, packet `send`, a received-packet signal, disconnected/error
  signals, URL validation/normalization (default `ws://localhost:3001/ws`,
  accept `wss://` for the cloudflared tunnel); typed encode/decode for every
  `ClientPacket` and `ServerPacket` in `packages/core/src/protocol.ts`
  (`hello`, `snapshot`, `event`, `chat`, `chatLog`, `roomList`, `playerGone`,
  `playerBack`, `roomClosed`, `error`).
- A fixture-export script in `packages/server` (run via an npm script) that
  drives the real server with real sockets and writes JSON fixtures into
  `packages/client-godot/tests/fixtures/`: snapshots + event streams for a
  2–4p room including private payloads per seat (`cardDealt`, `cardDrawn`,
  `handPeeked`, `handTraded`), chat, room directory, reconnect/resume, error
  and `roomClosed` packets.
- A TS test asserting the server still emits packets matching the committed
  fixtures (drift tripwire); Godot tests parsing the same fixtures into packet
  objects.
- Headless tests for packet round-trip encode/decode.

## Tests

- Every fixture parses into the expected Godot packet type with all fields.
- Round-trip encode of each `ClientPacket` matches the protocol shape
  (including `which: 0|1`, `choice` variants, `resume` ids).
- Fixture export is deterministic/modulo ids; TS drift test passes.

## Comments

- **2026-12-25** — implemented: `packages/client-godot/net/packets.gd` (typed Server/Client packet classes, validation, encode/decode), `net/net.gd` (WebSocketPeer transport, URL normalization, signals), `packages/server/scripts/export-fixtures.ts` + `protocol:fixtures` npm script, committed fixtures under `packages/client-godot/tests/fixtures/`, TS drift test (`packages/server/test/fixtures.test.ts`), and Godot tests (27 total passing, 7933 assertions). Verified Net end-to-end against the real server (connect → send `roomList` → poll → decoded `RoomList` received).

- **2026-12-25 (review)** — `Net.poll()` drains buffered packets before reporting closure; `packets.gd` mirrors the protocol with names `Choice`/`Chat`/`RoomListRequest`; fixtures now include a snapshot with a non-empty `away` array and full-value assertions for `away`/`params`; re-ran 28 Godot tests (8189 assertions), server drift test, typecheck.
