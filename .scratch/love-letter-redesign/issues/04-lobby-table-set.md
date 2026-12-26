# 4 — Lobby as the table set before the deal

**Effort:** love-letter-redesign

**What to build:** replace the bordered Lobby with the Table-set composition:
inlaid room code, game-position seat preview, copy actions, status,
wax-seal Start with robots, Leave, and the shared chat drawer.

**Status:** resolved

## Scope

- [x] `screens/lobby.tscn`/`lobby.gd`: room code inlaid at table centre with
  copy code / copy invite inscriptions (flash Copied!); tagline; status line.
- [x] Seat preview using `theme/seat_layout.gd` (2/3/4 ring): medallions for
  seated players, face-down card backs for empty seats, robot/you/reconnecting
  labels; self at the bottom-left dock; labels as real nodes for tests.
- [x] Wax-seal Start with robots (visible only with an empty seat, disabled
  offline); quiet Leave and Chat inscriptions; translated error banner.
- [x] Shared `theme/table_drawer.gd` chat panel (tabs `["chat"]`), unread dot,
  Enter/send stays open, Esc closes.
- [x] `invite_url` / `invite_text(locale, url, code)` localized; tests
  rewritten in `tests/test_lobby.gd`.

## Tests

- `tests/test_lobby.gd` (6 tests incl. zh copy/drawer).
