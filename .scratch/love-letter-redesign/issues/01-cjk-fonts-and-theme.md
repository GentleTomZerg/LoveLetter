# 1 — Bundled CJK fonts + bilingual theme faces

**Effort:** love-letter-redesign

**What to build:** bundle Simplified Chinese fallback faces so every Latin
display/HUD string can fall back to Chinese; wire the Theme and the
`theme/table_paint.gd` helpers through them.

**Status:** resolved

## Scope

- [x] Bundle weight-pinned OFL subsets: `NotoSerifSC-Bold.ttf` (display
  fallback, wght 700) and `NotoSansSC-Medium.ttf` (HUD fallback, wght 500),
  covering GB2312, CJK/fullwidth/general punctuation and every non-ASCII char
  in the dictionaries; ship both OFL license files.
- [x] Reproducible subset builder `packages/client-godot/scripts/build_cjk_fonts.py`.
- [x] `theme/fonts.gd` (`Fonts.display()/hud()` FontVariation with fallbacks)
  plus `theme/display_font.tres` / `theme/hud_font.tres` for `court_theme.tres`.
- [x] `table_paint.gd` display/HUD fonts route through `Fonts`.
- [x] Tests: fonts load, OFL licenses bundled, `has_char` checks for zh glyphs
  on both faces and the Theme's default/TitleLabel fonts.

## Tests

- `tests/test_assets.gd`, `tests/test_palette_and_theme.gd`.
