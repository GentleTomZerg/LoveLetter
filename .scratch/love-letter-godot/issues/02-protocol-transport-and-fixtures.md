# 2 — Protocol transport and fixtures

**Effort:** love-letter-godot

**What to build:** the Godot WebSocket client and a server-generated fixture
set that makes protocol drift a failing test in both languages.

**Blocked by:** 01

**Status:** ready-for-agent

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
