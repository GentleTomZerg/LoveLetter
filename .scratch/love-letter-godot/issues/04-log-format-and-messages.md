# 4 — Log formatting and messages

**Effort:** love-letter-godot

**What to build:** GDScript ports of `packages/client/src/i18n/logFormat.ts`
and the en message dictionary, so all displayed game text renders from codes
and params.

**Blocked by:** 03

**Status:** resolved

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

## Comments

- **2026-12-25** — implemented: `game/messages.gd` (191-key en dictionary generated from `messages.ts`, locale-keyed `MESSAGES`, `t`, `t_code`, `interpolate`, `join_localized_list`), `game/cards.gd` (card names/rank lookup), `game/log_format.gd` (full `format_log_entry` port for every LogKind/info sub-key/activity line, `entry_rank`, `merge_log`, `latest_log_entry`). Exporter now emits `messages-en.json` as an exact-string parity fixture; TS drift test asserts it matches `messages.ts`, Godot test asserts `Messages.EN` matches it. `t_code` resolves roomClosed codes via `error.roomClosed.<code>` as well as `error.<code>`. Godot suite: 69 passed, 10631 assertions (golden strings for every log kind/info/what/activity line, all error/roomClosed codes, fixture log entries format without placeholders).

- **2026-12-25 (review)** — `t_code` roomClosed lookup documented as intentional improvement over web `tCode` (web only checks `error.<code>`); removed prefixed-code test; `format_log_entry` now requires `locale` and `self_id` (no silent self-form loss) and routes through a `LogContext` matching TS; card names locale-keyed (`Cards.NAMES["en"]`) and pinned to a fixture generated from core `CARD_INFO`; tests now assert the explicit server+engine protocol error-code list and roomClosed codes have messages. Godot suite: 71 passed, 10768 assertions; server drift tests + typecheck pass.
