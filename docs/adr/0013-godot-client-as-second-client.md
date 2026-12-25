# The Godot client is a second client on a frozen protocol

A native Godot desktop client exists **alongside** the React web client rather than replacing it: both speak the same JSON-over-WebSocket protocol at `/ws`, the Node server and `core` engine are unchanged, and the protocol is the contract. The Godot client is a thin, online-only client — no engine, robot, or rules logic is ported to GDScript. The server already treats sockets identically regardless of origin (no browser checks) and static serving is optional, so the only coupling between the two clients is the protocol.

Why: the web client remains the zero-install fallback for friends, while the Godot client is where the tactile "real card game" tabletop experience and the Godot learning happen. Keeping the server untouched avoids a second implementation of rules, robots, grace, and privacy; protocol drift is caught by JSON fixtures generated from the TypeScript server and replayed by both test suites.

## Considered Options

1. **Replace the web client** — rebuild everything in Godot and drop the browser build. Rejected: friends who will not install an app lose access, and there is no reason to delete a working client.
2. **Port the engine and robots to GDScript** — enables offline single-player or hot-seat. Rejected: duplicates the authoritative rules and the belief-search brain; offline play is its own project.
3. **Refactor the server/protocol for a native client** — rejected: `/ws` already has no browser coupling; a server change is not needed to add a client.

## Consequences

- The Godot client's wire types are hand-written GDScript, so a protocol change on the server requires updating `net/packets.gd` and the committed fixtures; the TS drift test and Godot fixture tests fail until both agree.
- The fixture exporter lives in `packages/server/scripts/` and writes into `packages/client-godot/tests/fixtures/` — a deliberate server→client test-file coupling that keeps one command as the source of the contract. It also imports the pure TS client dictionaries (`packages/client/src/i18n/messages.ts`) and core `CARD_INFO` to emit the `messages-en.json` string/card-name parity fixture.
- Adding a protocol packet means extending the fixtures and both test suites, not just the server.

Status: accepted. Source: grilling session (2026-12-25), DESIGN.md decisions G1–G3, G7, G9, G13; spec `.scratch/love-letter-godot/`.
