extends "res://tests/test_case.gd"

## Ticket 01: the existing rank-keyed card art and the bundled OFL fonts are
## present in the Godot project (DESIGN.md G7/G16).

const EXPECTED_CARD_FILES := [
	"1.png", "2.png", "3.png", "4.png", "5.png", "6.png", "7.png", "8.png",
	"back-deep.png", "back-light.png", "logo.png",
]

const EXPECTED_FONT_FILES := [
	"res://assets/fonts/CinzelDecorative-Bold.ttf",
	"res://assets/fonts/Inter-Variable.ttf",
]

func test_every_card_asset_exists_and_loads_as_a_texture() -> void:
	for file_name in EXPECTED_CARD_FILES:
		var path := "res://assets/cards/%s" % file_name
		assert_true(FileAccess.file_exists(path), "missing %s" % path)
		var texture := load(path) as Texture2D
		assert_true(texture != null, "not a Texture2D: %s" % path)
		assert_true(texture.get_width() > 0 and texture.get_height() > 0, "empty texture: %s" % path)

func test_bundled_fonts_load() -> void:
	for path in EXPECTED_FONT_FILES:
		var font := load(path) as Font
		assert_true(font != null, "not a Font: %s" % path)

func test_ofl_license_files_are_bundled_with_the_fonts() -> void:
	assert_true(FileAccess.file_exists("res://assets/fonts/OFL-CinzelDecorative.txt"))
	assert_true(FileAccess.file_exists("res://assets/fonts/OFL-Inter.txt"))
