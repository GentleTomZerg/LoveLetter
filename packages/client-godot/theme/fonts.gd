## Bundled display + HUD fonts with Simplified Chinese fallbacks (G16 + zh).
##
## Both faces are Latin-first (Cinzel Decorative / Inter) with a bundled OFL
## Noto CJK subset as fallback: display text falls back to Noto Serif SC Bold,
## HUD text to Noto Sans SC Medium. `theme/display_font.tres` and
## `theme/hud_font.tres` mirror these for the `Theme` resource; the test suite
## guards both paths so no screen renders tofu for Chinese.
extends RefCounted

const DISPLAY_BASE := "res://assets/fonts/CinzelDecorative-Bold.ttf"
const HUD_BASE := "res://assets/fonts/Inter-Variable.ttf"
const DISPLAY_CJK := "res://assets/fonts/NotoSerifSC-Bold.ttf"
const HUD_CJK := "res://assets/fonts/NotoSansSC-Medium.ttf"

static var _cache: Dictionary = {}

static func display() -> Font:
	return _font("display", DISPLAY_BASE, DISPLAY_CJK)

static func hud() -> Font:
	return _font("hud", HUD_BASE, HUD_CJK)

static func _font(kind: String, base_path: String, fallback_path: String) -> Font:
	if not _cache.has(kind):
		var variation := FontVariation.new()
		variation.base_font = load(base_path)
		variation.fallbacks = [load(fallback_path)]
		_cache[kind] = variation
	return _cache[kind]
