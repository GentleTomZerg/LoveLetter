## Thin gold frame and corner flourishes layered above the backdrop so every
## screen feels framed like a painted card-game board.
extends Control

const GOLD := Color("#c9a227")
const GOLD_BRIGHT := Color("#e6c862")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	if size.x < 120.0 or size.y < 120.0:
		return
	var outer := Rect2(Vector2(18, 18), size - Vector2(36, 36))
	draw_rect(outer, Color(GOLD, 0.34), false, 2.0)
	var inner := outer.grow(-7.0)
	draw_rect(inner, Color(GOLD, 0.14), false, 1.0)
	# Corner flourishes: a filled diamond + short L-shaped filigree lines.
	var corners := [
		Vector2(outer.position.x, outer.position.y),
		Vector2(outer.end.x, outer.position.y),
		Vector2(outer.end.x, outer.end.y),
		Vector2(outer.position.x, outer.end.y),
	]
	var dirs := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
	for i in 4:
		var c: Vector2 = corners[i]
		var d: Vector2 = dirs[i]
		var diamond := PackedVector2Array([
			c + Vector2(0, -7),
			c + Vector2(7, 0),
			c + Vector2(0, 7),
			c + Vector2(-7, 0),
		])
		draw_colored_polygon(diamond, Color(GOLD_BRIGHT, 0.75))
		draw_line(c, c + d * Vector2(86, 0), Color(GOLD, 0.55), 2.0)
		draw_line(c, c + d * Vector2(0, 56), Color(GOLD, 0.55), 2.0)
		draw_line(c + d * Vector2(16, 16), c + d * Vector2(46, 16), Color(GOLD, 0.28), 1.0)
		draw_line(c + d * Vector2(16, 16), c + d * Vector2(16, 34), Color(GOLD, 0.28), 1.0)
