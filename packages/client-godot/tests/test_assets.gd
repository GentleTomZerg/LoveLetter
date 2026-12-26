extends "res://tests/test_case.gd"

## Ticket 01 + zh: the existing rank-keyed card art and the bundled OFL fonts
## (display + HUD + CJK fallbacks) are present in the Godot project.

const Fonts = preload("res://theme/fonts.gd")

const EXPECTED_CARD_FILES := [
	"1.png", "2.png", "3.png", "4.png", "5.png", "6.png", "7.png", "8.png",
	"back-deep.png", "back-light.png", "logo.png",
]

const EXPECTED_AUDIO_FILES := [
	"res://assets/audio/music/minstrel-dance.mp3",
	"res://assets/audio/sfx/card-slide-1.ogg",
	"res://assets/audio/sfx/card-place-1.ogg",
	"res://assets/audio/sfx/card-shove-2.ogg",
	"res://assets/audio/sfx/bell-ding-1.mp3",
	"res://assets/audio/sfx/heavy-bell-002.ogg",
	"res://assets/audio/sfx/jingle-steel-01.ogg",
	"res://assets/audio/sfx/lose-game-short.ogg",
	"res://assets/audio/sfx/victory-theme.mp3",
	"res://assets/audio/sfx/defeat-theme.mp3",
]

const EXPECTED_FONT_FILES := [
	"res://assets/fonts/CinzelDecorative-Bold.ttf",
	"res://assets/fonts/Inter-Variable.ttf",
	"res://assets/fonts/NotoSerifSC-Bold.ttf",
	"res://assets/fonts/NotoSansSC-Medium.ttf",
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
	assert_true(FileAccess.file_exists("res://assets/fonts/OFL-NotoSerifSC.txt"))
	assert_true(FileAccess.file_exists("res://assets/fonts/OFL-NotoSansSC.txt"))

func test_bundled_fonts_render_chinese_through_fallbacks() -> void:
	var display := Fonts.display()
	var hud := Fonts.hud()
	# Latin faces keep their glyphs; Chinese comes from the Noto fallbacks.
	assert_true(display.has_char("L".unicode_at(0)))
	assert_true(display.has_char("侍".unicode_at(0)))
	assert_true(display.has_char("爵".unicode_at(0)))
	assert_true(hud.has_char("A".unicode_at(0)))
	assert_true(hud.has_char("你".unicode_at(0)))
	assert_true(hud.has_char("房".unicode_at(0)))
	assert_true(display.get_string_size("侍女", HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x > 30.0)
	assert_true(hud.get_string_size("房间代码", HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x > 40.0)

func test_selected_audio_assets_exist_load_and_carry_credits() -> void:
	for path in EXPECTED_AUDIO_FILES:
		assert_true(FileAccess.file_exists(path), "missing %s" % path)
		var stream := load(path) as AudioStream
		assert_true(stream != null, "not an AudioStream: %s" % path)
		if stream != null:
			assert_true(stream.get_length() > 0.05, "empty audio: %s" % path)
	assert_true(FileAccess.file_exists("res://assets/audio/CREDITS.md"), "audio credits must be bundled")
	var credits := FileAccess.get_file_as_string("res://assets/audio/CREDITS.md")
	assert_contains(credits, "CC0")
	assert_contains(credits, "Minstrel Dance")
