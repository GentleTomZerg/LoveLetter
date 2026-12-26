## Wax-seal token row: filled crimson hearts for won tokens, faint gold-rimmed
## sockets for remaining ones (painterly HUD counter).
extends Control

const Palette = preload("res://theme/palette.gd")

const SEAL_RADIUS := 6.5
const SEAL_GAP := 3.0

var tokens: int = 0
var target: int = 7

func setup(p_tokens: int, p_target: int) -> void:
	tokens = maxi(0, p_tokens)
	target = maxi(1, p_target)
	var w := float(target) * (SEAL_RADIUS * 2.0 + SEAL_GAP) + 2.0
	custom_minimum_size = Vector2(w, 22.0)
	queue_redraw()

func _draw() -> void:
	var cy := size.y * 0.5
	for i in target:
		var cx := SEAL_RADIUS + 1.0 + i * (SEAL_RADIUS * 2.0 + SEAL_GAP)
		var center := Vector2(cx, cy)
		if i < tokens:
			draw_circle(center + Vector2(0, 1.5), SEAL_RADIUS + 1.5, Color(0, 0, 0, 0.45))
			draw_circle(center, SEAL_RADIUS + 1.5, Color("#c9a227"))
			draw_circle(center, SEAL_RADIUS, Color("#a11d1d"))
			draw_circle(center + Vector2(-2.0, -2.5), SEAL_RADIUS * 0.45, Color(1, 1, 1, 0.16))
			var heart := _heart_points(center + Vector2(0, 0.5), 0.31)
			draw_colored_polygon(heart, Color("#ffe9c9"))
		else:
			draw_circle(center, SEAL_RADIUS, Color(0, 0, 0, 0.28))
			draw_arc(center, SEAL_RADIUS, 0.0, TAU, 20, Color(Palette.GOLD, 0.45), 1.5, true)
			var heart := _heart_points(center + Vector2(0, 0.5), 0.26)
			draw_colored_polygon(heart, Color(Palette.GOLD, 0.22))

func _heart_points(center: Vector2, scale: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 20:
		var t := TAU * float(i) / 20.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(center + Vector2(x, y) * scale)
	return pts
