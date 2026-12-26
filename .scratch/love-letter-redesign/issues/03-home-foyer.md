# 3 — Home redesigned as the rose-hero Foyer

**Effort:** love-letter-redesign

**What to build:** replace the dashboard Home with the approved Foyer:
code-drawn rose hero + wordmark, calling-card name, seal-chip capacity,
wax-seal Create, place-card open tables, four-slot code plaque, and the
parchment Settings sheet.

**Status:** resolved

## Scope

- [x] `theme/hero_art.gd`: gold-rimmed rose, leaves/thorns, drifting petals
  (frozen under Reduce motion) + `Love Letter` wordmark; no bitmap crest.
- [x] `theme/lit_button.gd`, `theme/seal_button.gd`, `theme/code_entry.gd`,
  `theme/check_mark.gd`: reusable borderless controls (hover/focus glow, wax
  seal primaries, four-slot uppercase code entry with paste/Enter, ink check).
- [x] `screens/home.tscn`/`home.gd`: Foyer layout; live open-table rows (click
  to join); name LineEdit; capacity Buttons; Create/Join; error banner, status
  + Reconnect; room-closed parchment notice with Back to Home.
- [x] `screens/settings_sheet.gd`: parchment sheet with Server URL (commit on
  submit/focus loss, invalid URL error), Reduce motion, Language EN/中文,
  Close, click-outside/Esc close.
- [x] Top-right `EN/中文` and `Settings` inscriptions; zh copy wired.
- [x] Tests updated/added in `tests/test_home.gd`.

## Tests

- `tests/test_home.gd` (7 tests: render/directory, capacity+create, join/code,
  settings sheet, room-closed/retry, zh copy, main scene).
