# 6 — Docs, ADR, fixtures and full verification

**Effort:** love-letter-redesign

**What to build:** record the decisions (DESIGN.md, ADR-0015), update client
READMEs, retire the temporary QA harness, and verify all test suites.

**Status:** resolved

## Scope

- [x] `DESIGN.md` G18–G24 + amendments to G6/G14/G16.
- [x] `docs/adr/0015-godot-chinese-typography.md`.
- [x] `packages/client-godot/README.md` layout/commands; `prototype/README.md`
  documents the redesign prototype and its decisions.
- [x] Server fixture exporter + drift test include `messages-zh.json`.
- [x] `npm run godot:test`, `npm test` (core/client/server), `npm run typecheck`
  all green; visual QA screenshots for Home/Lobby/Game/Overlays in EN + zh.
