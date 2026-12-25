# 3 — View-state port

**Effort:** love-letter-godot

**What to build:** an exact GDScript port of the client-side view fold
(`buildView`/`reduceView` semantics in `packages/core/src/view.ts`), tested
against the protocol fixtures.

**Blocked by:** 02

**Status:** resolved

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

## Comments

- **2026-12-25** — implemented: `game/view.gd` (typed Card/Choice/PendingChoice/PlayerView/LogEntry/ViewState models, `view_from_dict`/`view_to_dict`, exact `reduce_view` port) and `game/view_fold.gd` (fresh-snapshot vs kept-view replay ingestion, stale event ignore). Fixture exporter now emits `views` per client computed by the TS reducer (fold-parity oracle). Godot suite: 47 passed, 8686 assertions — includes replay parity for every fixture stream, kept-view resume matching a fresh snapshot, privacy, one sequence covering all 22 event types / 19 log kinds, Countess collision, empty King trade, burned draw, leave.

- **2026-12-25 (review)** — deduped the TS ingestion rule into `foldPacket` (exporter live capture + expected-view oracle share it); `view.gd` structured-clone now goes through the codec, `player_by_id` is public/shared with tests, `choice_to_dict`/`view_fold.reset` removed as unused/out-of-scope, `/LogKind`/`LogParams`/`Roster` type limits documented, `_append_log` asserts the kind is in `LOG_KINDS`. Godot suite: 47 passed, 8687 assertions; server drift test + typecheck pass.
