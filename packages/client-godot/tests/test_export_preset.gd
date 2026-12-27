extends "res://tests/test_case.gd"

## Ticket 11: macOS export preset and project settings (unsigned app, logo
## icon, Games category, builds/ output) plus the friend-facing README section.

const PRESET_PATH := "res://export_presets.cfg"

func test_macos_export_preset_is_unsigned_and_configured() -> void:
	var config := ConfigFile.new()
	assert_eq(config.load(PRESET_PATH), OK, "export_presets.cfg must load")
	assert_eq(str(config.get_value("preset.0", "name", "")), "macOS")
	assert_eq(str(config.get_value("preset.0", "platform", "")), "macOS")
	var export_path := str(config.get_value("preset.0", "export_path", ""))
	assert_true(export_path.begins_with("builds/"), "artifacts go under gitignored builds/")
	var icon := str(config.get_value("preset.0.options", "application/icon", ""))
	assert_eq(icon, "res://assets/cards/logo.png")
	var category := str(config.get_value("preset.0.options", "application/app_category", ""))
	assert_contains(category, "games")
	assert_eq(int(config.get_value("preset.0.options", "codesign/codesign", -1)), 0, "unsigned export")
	assert_eq(int(config.get_value("preset.0.options", "notarization/notarization", -1)), 0)

func test_windows_export_preset_is_unsigned_and_configured() -> void:
	var config := ConfigFile.new()
	assert_eq(config.load(PRESET_PATH), OK, "export_presets.cfg must load")
	assert_eq(str(config.get_value("preset.1", "name", "")), "Windows Desktop")
	assert_eq(str(config.get_value("preset.1", "platform", "")), "Windows Desktop")
	var export_path := str(config.get_value("preset.1", "export_path", ""))
	assert_true(export_path.begins_with("builds/"), "artifacts go under gitignored builds/")
	assert_true(export_path.ends_with(".exe"), "Windows artifact is an .exe")
	assert_true(bool(config.get_value("preset.1.options", "binary_format/embed_pck", false)), "single-file exe")
	assert_eq(str(config.get_value("preset.1.options", "binary_format/architecture", "")), "x86_64")
	assert_false(bool(config.get_value("preset.1.options", "codesign/enable", false)), "unsigned export")
	assert_true(FileAccess.file_exists("res://scripts/export_windows.sh"), "export helper exists")

func test_project_uses_the_logo_icon_and_a_16_9_resizable_window() -> void:
	assert_eq(str(ProjectSettings.get_setting("application/config/icon")), "res://assets/cards/logo.png")
	assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_width")), 1920)
	assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_height")), 1080)
	assert_eq(int(ProjectSettings.get_setting("display/window/size/window_width_override")), 1280)
	assert_eq(int(ProjectSettings.get_setting("display/window/size/window_height_override")), 720)
	assert_true(bool(ProjectSettings.get_setting("display/window/size/resizable")))

func test_readme_has_friend_facing_macos_instructions() -> void:
	var readme := FileAccess.get_file_as_string("res://README.md")
	assert_contains(readme, "Right-click")
	assert_contains(readme, "tunnel")
	assert_contains(readme, "web client")
	assert_true(FileAccess.file_exists("res://scripts/export_macos.sh"), "export helper exists")
