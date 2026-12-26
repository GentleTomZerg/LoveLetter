## Home hero: the code-drawn rose (gold-rimmed layered bloom on a curved stem
## with leaves, thorns and drifting petals) above the "Love Letter" wordmark.
## No bitmap crest. The drifting petals freeze when reduced motion is on.
extends Control

const Paint = preload("res://theme/table_paint.gd")

var animate: bool = true:
	set(value):
		animate = value
		queue_redraw()

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	set_process(true)

func _process(_delta: float) -> void:
	if visible and animate:
		queue_redraw()

func _draw() -> void:
	var time: float = (Time.get_ticks_msec() / 1000.0) if animate else 0.0
	var pulse: float = 0.5 + 0.5 * sin(time * 2.2) if animate else 0.5
	var cx := size.x * 0.5
	_draw_rose(Vector2(cx, 92.0), 0.92, time, pulse)
	# Wordmark
	Paint.glow(self, Vector2(cx, 220.0), 250.0, 62.0, Paint.GOLD_BRIGHT, 0.16)
	Paint.text_c(self, "Love Letter", Vector2(cx, 220.0), 56, Paint.GOLD_BRIGHT, "display", 6)

func _draw_rose(c: Vector2, s: float, time: float, pulse: float) -> void:
	Paint.glow(self, c + Vector2(6, -40) * s, 150.0 * s, 140.0 * s, Paint.GOLD_BRIGHT, 0.15 + 0.03 * pulse)
	# Stem
	var stem := PackedVector2Array()
	for i in 25:
		var t := float(i) / 24.0
		var p := Vector2(5.0, -6.0).lerp(Vector2(-16.0, 96.0), t) + Vector2(26.0, 18.0) * sin(t * PI)
		stem.append(c + p * s)
	draw_polyline(stem, Color("#39301d"), 7.0 * s, true)
	draw_polyline(stem, Color("#9c8839"), 3.0 * s, true)
	# Thorns
	draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 40) * s, c + Vector2(-24, 32) * s, c + Vector2(-9, 49) * s]), Color("#39301d"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(8, 68) * s, c + Vector2(25, 64) * s, c + Vector2(8, 78) * s]), Color("#39301d"))
	# Leaves
	_leaf(c + Vector2(14, 30) * s, deg_to_rad(-36.0), 62.0 * s, 25.0 * s)
	_leaf(c + Vector2(-6, 64) * s, deg_to_rad(198.0), 56.0 * s, 23.0 * s)
	# Bloom
	var bloom := c + Vector2(6, -40) * s
	var r := 44.0 * s
	Paint.glow(self, bloom, r * 2.1, r * 2.1, Paint.GOLD_BRIGHT, 0.16)
	for i in 5:
		var a := deg_to_rad(54.0 + i * 72.0)
		_petal(bloom, a, r * 1.0, r * 0.38, Color("#565227"), Color("#ab963f"), 1.5 * s, 0.05)
	for i in 5:
		var a2 := deg_to_rad(-90.0 + i * 72.0 + 8.0)
		_petal(bloom, a2, r * 1.06, r * 0.55, Color("#6c171f"), Color("#c9a227"), 2.0 * s, 0.02)
	for i in 5:
		var a3 := deg_to_rad(-54.0 + i * 72.0)
		_petal(bloom, a3, r * 0.74, r * 0.42, Color("#8c2028"), Color("#e6c862"), 1.8 * s, -0.03)
	for i in 4:
		var a4 := deg_to_rad(-20.0 + i * 90.0)
		_petal(bloom, a4, r * 0.44, r * 0.3, Color("#aa2a30"), Color("#e6c862"), 1.4 * s, 0.03)
	draw_circle(bloom, r * 0.17, Color("#4c1015"))
	var spiral := PackedVector2Array()
	for i in 24:
		var tt := float(i) / 23.0
		var ang := tt * TAU * 1.5 - 0.6
		var rad := r * (0.06 + 0.16 * tt)
		spiral.append(bloom + Vector2(cos(ang), sin(ang)) * rad)
	draw_polyline(spiral, Paint.GOLD_BRIGHT, 2.2 * s, true)
	# Drifting petals (frozen when reduced motion is on)
	if animate:
		for i in 5:
			var t2 := fmod(time * 0.13 + i * 0.2, 1.0)
			var x := -72.0 + i * 36.0 + sin(t2 * TAU + i * 1.3) * 16.0
			var y := -54.0 + t2 * 146.0
			var alpha := sin(t2 * PI) * 0.72
			_petal(c + Vector2(x, y) * s, time * 0.45 + i * 1.1, 15.0 * s, 6.5 * s,
				Color(0.78, 0.30, 0.32, alpha), Color(0.9, 0.78, 0.38, alpha * 0.85), 1.3 * s, 0.1)

func _petal_shape(base: Vector2, angle: float, length: float, half_w: float, curl: float = 0.0, n: int = 14) -> PackedVector2Array:
	var dir := Vector2(cos(angle), sin(angle))
	var perp := Vector2(-dir.y, dir.x)
	var right: Array = []
	var left: Array = []
	for i in n + 1:
		var t := float(i) / float(n)
		var c := base + dir * (length * t) + perp * (curl * length * sin(t * PI))
		var w := sin(t * PI) * half_w
		right.append(c + perp * w)
		left.append(c - perp * w)
	var out := PackedVector2Array()
	for p in right:
		out.append(p)
	for i in range(left.size() - 1, -1, -1):
		out.append(left[i])
	return out

func _petal(base: Vector2, angle: float, length: float, half_w: float, fill: Color, outline: Color, line_w: float = 2.0, curl: float = 0.0) -> void:
	var pts := _petal_shape(base, angle, length, half_w, curl)
	draw_colored_polygon(pts, fill)
	if line_w > 0.0 and outline.a > 0.01:
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, outline, line_w, true)

func _leaf(base: Vector2, angle: float, length: float, width: float) -> void:
	var fill := Color("#565227")
	var outline := Color("#ab963f")
	_petal(base, angle, length, width * 0.5, fill, outline, maxf(1.4, width * 0.09), 0.16)
	var dir := Vector2(cos(angle), sin(angle))
	draw_line(base + dir * length * 0.08, base + dir * length * 0.86, Color(outline, 0.7), maxf(1.2, width * 0.06), true)
