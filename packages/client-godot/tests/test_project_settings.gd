extends "res://tests/test_case.gd"

## Ticket 01: the project is configured for a 1920x1080 16:9 stage that
## stretches cleanly to any desktop window (DESIGN.md G15/G17).

func test_base_viewport_is_1920x1080() -> void:
	assert_eq(ProjectSettings.get_setting("display/window/size/viewport_width"), 1920)
	assert_eq(ProjectSettings.get_setting("display/window/size/viewport_height"), 1080)

func test_stretch_mode_is_canvas_items_keeping_16_9() -> void:
	assert_eq(ProjectSettings.get_setting("display/window/stretch/mode"), "canvas_items")
	assert_eq(ProjectSettings.get_setting("display/window/stretch/aspect"), "keep")

func test_project_is_named_love_letter() -> void:
	assert_eq(ProjectSettings.get_setting("application/config/name"), "Love Letter")
