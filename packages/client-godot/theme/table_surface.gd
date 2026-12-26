## Painterly tabletop ellipse drawn behind the card board: dark walnut rim,
## oxblood felt, warm top-light and a thin gold border.
extends Control

const Palette = preload("res://theme/palette.gd")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	if size.x < 200.0 or size.y < 160.0:
		return
	var center := Vector2(size.x * 0.5, size.y * 0.52)
	var outer_r := Vector2(size.x * 0.43, size.y * 0.45)
	# Drop shadow under the table.
	draw_colored_polygon(_ellipse(center + Vector2(0, 10), outer_r * 1.015), Color(0, 0, 0, 0.35))
	# Walnut outer rim.
	draw_colored_polygon(_ellipse(center, outer_r), Color("#2a1014"))
	draw_polyline(_closed(_ellipse(center, outer_r)), Color("#5a2a24"), 8.0, true)
	# Oxblood felt, inset from the rim.
	var felt_r := outer_r * 0.94
	draw_colored_polygon(_ellipse(center, felt_r), Color("#3b0f17"))
	draw_colored_polygon(_ellipse(center + Vector2(-outer_r.x * 0.04, -outer_r.y * 0.05), felt_r * 0.86), Color(0.28, 0.075, 0.105, 0.55))
	draw_colored_polygon(_ellipse(center + Vector2(-outer_r.x * 0.08, -outer_r.y * 0.1), felt_r * 0.66), Color(0.34, 0.10, 0.12, 0.35))
	# Gold rim line + faint inner ring.
	draw_polyline(_closed(_ellipse(center, felt_r)), Color(Palette.GOLD, 0.72), 3.0, true)
	draw_polyline(_closed(_ellipse(center, felt_r * 0.93)), Color(Palette.GOLD, 0.16), 1.5, true)
	# Table ornament: four subtle gold diamonds at cardinal points.
	for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
		var p := center + Vector2(cos(angle) * felt_r.x * 0.81, sin(angle) * felt_r.y * 0.81)
		var d := PackedVector2Array([p + Vector2(0, -7), p + Vector2(7, 0), p + Vector2(0, 7), p + Vector2(-7, 0)])
		draw_colored_polygon(d, Color(Palette.GOLD, 0.35))

func _ellipse(center: Vector2, radii: Vector2, steps: int = 64) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps:
		var t := TAU * float(i) / float(steps)
		pts.append(center + Vector2(cos(t) * radii.x, sin(t) * radii.y))
	return pts

func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var out := points.duplicate()
	if out.size() > 0:
		out.append(out[0])
	return out
