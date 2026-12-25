# 3 — View-state port

**Effort:** love-letter-godot

**What to build:** an exact GDScript port of the client-side view fold
(`buildView`/`reduceView` semantics in `packages/core/src/view.ts`), tested
against the protocol fixtures.

**Blocked by:** 02

**Status:** ready-for-agent

## Scope

- Typed GDScript models: `Card`, `Choice`, `PendingChoice`, `PlayerView`,
  `LogEntry`/`LogKind`/`LogParams`, `ViewState`, `Roster`.
- `reduce_view(view, event, self_id)` covering every `Event` type with the
  same outcomes as the TS reducer: hand counts, discard piles, protection
  (Handmaid, cleared on `turnStarted`), `pendingChoice`, private payloads
  folded only for `selfId`, `handTraded` empty-hand rebuild, burned-card draw
  count, `playerLeft` seat removal with roster retention, round/match tokens
  and winners, log entries + `logSeq` (including the `draw` entry and privacy
  on `peek`/`draw` names).
- Snapshot ingestion: a fresh client starts from `snapshot.view` and folds
  only events with `id > lastEventId`; a stored view folds replayed events on
  top (same rule as the web client).
- Headless tests replaying the fixtures: one sequence per event type, privacy
  (other seats see `card: null`), Countess collision, empty-king-trade, leave,
  and full-match fold parity with the TS side.

## Tests

- Every fixture's snapshot + event stream folds to expected views; fold
  parity against expected views exported with the fixtures.
- Re-delivered events (`id <= lastEventId`) are ignored.
- Privacy: a non-owner seat's fold never contains another seat's private card.
