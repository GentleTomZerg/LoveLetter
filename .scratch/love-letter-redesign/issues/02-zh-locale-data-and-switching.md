# 2 — zh locale data, parity fixtures and locale preference

**Effort:** love-letter-redesign

**What to build:** port the web zh dictionary + zh card names + zh log
formatting into the Godot client, make the locale a persisted client
preference with OS auto-detection, and add the parity fixture.

**Status:** resolved

## Scope

- [x] `game/messages.gd`: full `ZH` dictionary (verbatim from
  `packages/client/src/i18n/messages.ts`), `ZH_EXTRA` for Godot-only strings
  (settings sheet, hub short captions, language row, invite text, prompts),
  `MESSAGES["zh"]` / `MESSAGES_EXTRA["zh"]`.
- [x] `game/cards.gd`: zh card names (守卫/祭司/男爵/侍女/王子/国王/伯爵夫人/公主).
- [x] `game/log_format.gd`: draw lines resolve the wire's English card name
  against the display locale (fallback to en lookup) and format in zh.
- [x] `app/prefs.gd`: `locale` override persisted (empty = auto).
- [x] `app/session.gd`: `locale` resolved on init (override or
  `system_locale()` from `OS.get_locale()`), `set_locale(value)` persists and
  emits `changed` even when the override equals the auto-detected locale.
- [x] Exporter writes `tests/fixtures/messages-zh.json` from the TS zh
  dictionary + zh card names; TS drift test checks it; Godot fixtures list and
  message tests compare `Messages.ZH`/zh card names.
- [x] Tests for locale resolution/persistence and zh log lines.

## Tests

- `tests/test_messages.gd` (zh parity + card names + log format),
  `tests/test_session.gd` (locale auto-detect + override), server
  `test/fixtures.test.ts`.
