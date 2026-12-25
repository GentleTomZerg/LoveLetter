# 4 — Log formatting and messages

**Effort:** love-letter-godot

**What to build:** GDScript ports of `packages/client/src/i18n/logFormat.ts`
and the en message dictionary, so all displayed game text renders from codes
and params.

**Blocked by:** 03

**Status:** ready-for-agent

## Scope

- `format_log_entry(view, entry, locale)` producing the same English lines as
  `logFormat.ts` for every `LogKind`/`what` sub-key (play, fizzle, choice,
  guard, baron, prince, king, peek, discard, draw, reveal, eliminate, round,
  match, join, leave, info, miss, tie) and room activity lines
  (`playerGone`/`playerBack`).
- Message table for wire codes (`error` codes and `roomClosed` codes) with
  the same English strings as `messages.ts`; structure the table as
  locale-keyed dictionaries so zh can be added later without refactoring.
- Name resolution: "You" for `selfId`, seat names from the view/roster.
- Headless tests mirroring `logFormat.test.ts` cases (and fixture log entries
  from the TS formatter if convenient).

## Tests

- Golden-string tests per log kind and `what` sub-key.
- Every error/roomClosed code in the protocol has a message (no raw code shown).
- Unknown kind/code falls back gracefully rather than erroring.
