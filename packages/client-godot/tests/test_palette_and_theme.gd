extends "res://tests/test_case.gd"

## Ticket 01: the theme skeleton establishes the "oxblood & gold court table"
## palette (DESIGN.md G5/G16) with a bundled HUD face and display face.

const Palette = preload("res://theme/palette.gd")

func test_palette_defines_the_court_table_colours() -> void:
	assert_eq(Palette.OXBLOOD, Color("#3b0d14"))
	assert_eq(Palette.WALNUT, Color("#4a2c1a"))
	assert_eq(Palette.GOLD, Color("#c9a227"))
	assert_eq(Palette.PARCHMENT, Color("#f0e2c4"))
	assert_eq(Palette.WAX_SEAL, Color("#a11d1d"))
	assert_eq(Palette.INK, Color("#2a1a12"))

func test_court_theme_loads_with_a_default_hud_font() -> void:
	var theme := load("res://theme/court_theme.tres") as Theme
	assert_true(theme != null, "court_theme.tres must load as a Theme")
	assert_true(theme.default_font != null, "theme needs a default HUD font")
	assert_eq(theme.default_font_size, 20)

func test_title_label_uses_the_display_face() -> void:
	var theme := load("res://theme/court_theme.tres") as Theme
	assert_eq(theme.get_type_variation_base("TitleLabel"), "Label")
	var title_font := theme.get_font("font", "TitleLabel")
	assert_true(title_font != null, "TitleLabel needs a display font")
	assert_true(title_font != theme.default_font, "display face must differ from the HUD face")
	assert_eq(theme.get_color("font_color", "TitleLabel"), Palette.GOLD)

func test_theme_colours_match_the_palette() -> void:
	var theme := load("res://theme/court_theme.tres") as Theme
	assert_eq(theme.get_color("font_color", "Label"), Palette.PARCHMENT)
	assert_eq(theme.get_color("font_color", "Button"), Palette.PARCHMENT)
	var button_normal := theme.get_stylebox("normal", "Button") as StyleBoxFlat
	assert_true(button_normal != null, "Button normal stylebox is missing")
	assert_eq(button_normal.bg_color, Palette.WALNUT)
	assert_eq(button_normal.border_color, Palette.GOLD)
	var panel := theme.get_stylebox("panel", "Panel") as StyleBoxFlat
	assert_true(panel != null, "Panel stylebox is missing")
	assert_eq(panel.bg_color, Palette.WALNUT)
	assert_eq(panel.border_color, Palette.GOLD)
