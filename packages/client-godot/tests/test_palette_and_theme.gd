extends "res://tests/test_case.gd"

## Ticket 01: the theme skeleton establishes the "oxblood & gold court table"
## palette (DESIGN.md G5/G16) with a bundled HUD face and display face.

const Palette = preload("res://theme/palette.gd")
const CourtTheme = preload("res://theme/court_theme.tres")

func test_court_theme_loads_with_a_default_hud_font() -> void:
	var theme: Theme = CourtTheme
	assert_true(theme != null, "court_theme.tres must load as a Theme")
	assert_true(theme.default_font != null, "theme needs a default HUD font")
	assert_eq(theme.default_font_size, 20)
	assert_true(theme.default_font.has_char("你".unicode_at(0)), "HUD default font needs the zh fallback")
	assert_true(theme.default_font.has_char("房".unicode_at(0)))

func test_title_label_uses_the_display_face() -> void:
	var theme: Theme = CourtTheme
	assert_eq(theme.get_type_variation_base("TitleLabel"), "Label")
	var title_font := theme.get_font("font", "TitleLabel")
	assert_true(title_font != null, "TitleLabel needs a display font")
	assert_true(title_font != theme.default_font, "display face must differ from the HUD face")
	assert_true(title_font.has_char("侍".unicode_at(0)), "display face needs the zh fallback")
	assert_eq(theme.get_color("font_color", "TitleLabel"), Palette.GOLD)

func test_theme_colours_match_the_palette() -> void:
	var theme: Theme = CourtTheme
	assert_eq(theme.get_color("font_color", "Label"), Palette.PARCHMENT)
	assert_eq(theme.get_color("font_color", "Button"), Palette.PARCHMENT)
	var button_normal := theme.get_stylebox("normal", "Button") as StyleBoxFlat
	assert_true(button_normal != null, "Button normal stylebox is missing")
	assert_eq(button_normal.bg_color, Palette.WALNUT)
	assert_eq(button_normal.border_color, Palette.GOLD)
	var button_hover := theme.get_stylebox("hover", "Button") as StyleBoxFlat
	assert_eq(button_hover.bg_color, Palette.OXBLOOD)
	var button_pressed := theme.get_stylebox("pressed", "Button") as StyleBoxFlat
	assert_eq(button_pressed.bg_color, Palette.WAX_SEAL)
	var panel := theme.get_stylebox("panel", "Panel") as StyleBoxFlat
	assert_true(panel != null, "Panel stylebox is missing")
	assert_eq(panel.bg_color, Palette.WALNUT)
	assert_eq(panel.border_color, Palette.GOLD)
	assert_eq(theme.get_type_variation_base("ParchmentLabel"), "Label")
	assert_eq(theme.get_color("font_color", "ParchmentLabel"), Palette.INK)
