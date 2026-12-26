## Round portrait medallion for a seat: gold-rimmed crimson disc with the
## player's initial (or a small robot visage).
extends Control

const Palette = preload("res://theme/palette.gd")

var label_text: String = "?"
var robot: bool = false
var is_self: bool = false

func setup(player_name: String, p_robot: bool, p_self: bool = false) -> void:
	var trimmed := player_name.strip_edges()
	label_text = trimmed.substr(0, 1).to_upper() if trimmed != "" else "?"
	robot = p_robot
	is_self = p_self
	custom_minimum_size = Vector2(50, 50)
	queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 3.0
	draw_circle(c + Vector2(0, 3), r + 2.0, Color(0, 0, 0, 0.45))
	draw_circle(c, r + 2.0, Color("#c9a227"))
	draw_circle(c, r - 1.5, Color("#2a0d12") if not is_self else Color("#4b141c"))
	var fill := Color("#63202a") if not robot else Color("#352c38")
	draw_circle(c, r - 3.0, fill)
	draw_arc(c, r - 5.5, PI * 1.02, PI * 1.78, 18, Color(1, 1, 1, 0.16), 2.0, true)
	if robot:
		var metal := Color("#d9c79c")
		draw_rect(Rect2(c + Vector2(-12, -9), Vector2(24, 18)), metal, false, 2.5)
		draw_circle(c + Vector2(-5, -2), 2.4, Color("#1a1016"))
		draw_circle(c + Vector2(5, -2), 2.4, Color("#1a1016"))
		draw_line(c + Vector2(0, -9), c + Vector2(0, -16), metal, 2.0)
		draw_circle(c + Vector2(0, -17), 2.2, Palette.GOLD)
	else:
		var font := ThemeDB.fallback_font
		var font_size := 26
		var text_size := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		draw_string(font, c + Vector2(-text_size.x * 0.5, 9), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Palette.PARCHMENT)
