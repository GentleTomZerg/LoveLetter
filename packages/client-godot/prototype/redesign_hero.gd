## THROWAWAY PROTOTYPE — Home hero art replacing the bitmap crest.
## Three options, cycled with H (or --hero=N):
##   0 Rose      — a layered gold-rimmed rose with drifting petals
##   1 Proposal  — a court cameo: a suitor on one knee offering a rose to a princess
##   2 Wordmark  — just the "Love Letter" lettering with a flourish, no picture
extends RefCounted

const Paint = preload("res://prototype/redesign_paint.gd")

static func paint(ci: CanvasItem, app, art_center: Vector2, scale: float, title_cy: float, title_size: int) -> void:
	var hero: int = int(app.hero) if app != null else 0
	if hero == 0:
		_draw_rose_scene(ci, art_center, scale)
		_wordmark(ci, art_center.x, title_cy, title_size, false)
	elif hero == 1:
		_draw_proposal(ci, art_center, scale)
		_wordmark(ci, art_center.x, title_cy, title_size, false)
	else:
		var wy: float = (art_center.y + title_cy) * 0.5 + 14.0 * scale
		_wordmark(ci, art_center.x, wy, int(title_size * 1.28), true)

# ---------------------------------------------------------------------------
# Wordmark
# ---------------------------------------------------------------------------

static func _wordmark(ci: CanvasItem, cx: float, cy: float, size: int, flourish: bool) -> void:
	Paint.glow(ci, Vector2(cx, cy), 250, 62, Paint.GOLD_BRIGHT, 0.16)
	Paint.text_c(ci, "Love Letter", Vector2(cx, cy), size, Paint.GOLD_BRIGHT, "display", 6)
	if not flourish:
		return
	var fy := cy + float(size) * 0.64
	# mirrored gold flourishes under the lettering
	for dir in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for i in 17:
			var t := float(i) / 16.0
			var x: float = dir * (22.0 + t * 168.0)
			var y: float = fy + sin(t * PI) * 15.0 - t * 7.0
			pts.append(Vector2(cx + x, y))
		ci.draw_polyline(pts, Color(Paint.GOLD, 0.85), 2.2, true)
		var end_p := pts[pts.size() - 1]
		Paint.diamond(ci, end_p, 4.0, Paint.GOLD_BRIGHT)
		# small leaf sprig mid-flourish
		_leaf(ci, Vector2(cx + dir * 104.0, fy + 8.0), deg_to_rad(-40.0 if dir > 0 else -140.0), 22.0, 9.0)
	Paint.diamond(ci, Vector2(cx, fy), 6.0, Paint.GOLD_BRIGHT)
	ci.draw_circle(Vector2(cx, fy), 2.6, Paint.WAX)

# ---------------------------------------------------------------------------
# Hero 0 — Rose
# ---------------------------------------------------------------------------

static func _draw_rose_scene(ci: CanvasItem, c: Vector2, s: float) -> void:
	var time := Time.get_ticks_msec() / 1000.0
	Paint.glow(ci, c + Vector2(6, -40) * s, 150 * s, 140 * s, Paint.GOLD_BRIGHT, 0.15 + 0.03 * sin(time * 1.4))
	# Stem (quadratic curve from bloom base to bottom)
	var stem := PackedVector2Array()
	for i in 25:
		var t := float(i) / 24.0
		var p := Vector2(5.0, -6.0).lerp(Vector2(-16.0, 96.0), t) + Vector2(26.0, 18.0) * sin(t * PI)
		stem.append(c + p * s)
	ci.draw_polyline(stem, Color("#39301d"), 7.0 * s, true)
	ci.draw_polyline(stem, Color("#9c8839"), 3.0 * s, true)
	# Thorns
	var thorn1 := PackedVector2Array([c + Vector2(-7, 40) * s, c + Vector2(-24, 32) * s, c + Vector2(-9, 49) * s])
	ci.draw_colored_polygon(thorn1, Color("#39301d"))
	var thorn2 := PackedVector2Array([c + Vector2(8, 68) * s, c + Vector2(25, 64) * s, c + Vector2(8, 78) * s])
	ci.draw_colored_polygon(thorn2, Color("#39301d"))
	# Leaves
	_leaf(ci, c + Vector2(14, 30) * s, deg_to_rad(-36.0), 62.0 * s, 25.0 * s)
	_leaf(ci, c + Vector2(-6, 64) * s, deg_to_rad(198.0), 56.0 * s, 23.0 * s)
	# Bloom
	var bloom := c + Vector2(6, -40) * s
	var r := 44.0 * s
	Paint.glow(ci, bloom, r * 2.1, r * 2.1, Paint.GOLD_BRIGHT, 0.16)
	# Sepals behind petals
	for i in 5:
		var a := deg_to_rad(54.0 + i * 72.0)
		_petal(ci, bloom, a, r * 1.0, r * 0.38, Color("#565227"), Color("#ab963f"), 1.5 * s, 0.05)
	# Outer petals
	for i in 5:
		var a2 := deg_to_rad(-90.0 + i * 72.0 + 8.0)
		_petal(ci, bloom, a2, r * 1.06, r * 0.55, Color("#6c171f"), Color("#c9a227"), 2.0 * s, 0.02)
	# Mid petals
	for i in 5:
		var a3 := deg_to_rad(-54.0 + i * 72.0)
		_petal(ci, bloom, a3, r * 0.74, r * 0.42, Color("#8c2028"), Color("#e6c862"), 1.8 * s, -0.03)
	# Inner petals
	for i in 4:
		var a4 := deg_to_rad(-20.0 + i * 90.0)
		_petal(ci, bloom, a4, r * 0.44, r * 0.3, Color("#aa2a30"), Color("#e6c862"), 1.4 * s, 0.03)
	# Centre spiral
	ci.draw_circle(bloom, r * 0.17, Color("#4c1015"))
	var spiral := PackedVector2Array()
	for i in 24:
		var tt := float(i) / 23.0
		var ang := tt * TAU * 1.5 - 0.6
		var rad := r * (0.06 + 0.16 * tt)
		spiral.append(bloom + Vector2(cos(ang), sin(ang)) * rad)
	ci.draw_polyline(spiral, Paint.GOLD_BRIGHT, 2.2 * s, true)
	# Drifting petals
	for i in 5:
		var t2 := fmod(time * 0.13 + i * 0.2, 1.0)
		var x := -72.0 + i * 36.0 + sin(t2 * TAU + i * 1.3) * 16.0
		var y := -54.0 + t2 * 146.0
		var alpha := sin(t2 * PI) * 0.72
		_petal(ci, c + Vector2(x, y) * s, time * 0.45 + i * 1.1, 15.0 * s, 6.5 * s,
			Color(0.78, 0.30, 0.32, alpha), Color(0.9, 0.78, 0.38, alpha * 0.85), 1.3 * s, 0.1)

# ---------------------------------------------------------------------------
# Hero 1 — Proposal (court cameo)
# ---------------------------------------------------------------------------

static func _draw_proposal(ci: CanvasItem, c: Vector2, s: float) -> void:
	var time := Time.get_ticks_msec() / 1000.0
	# Warm lit pool behind the silhouettes
	Paint.glow(ci, c + Vector2(0, -4) * s, 220 * s, 150 * s, Paint.GOLD_BRIGHT, 0.30 + 0.04 * sin(time * 1.2))
	for i in range(14, 0, -1):
		var t := float(i) / 14.0
		var a := 0.07 * (1.0 - t) + 0.012
		ci.draw_colored_polygon(Paint.ellipse(c + Vector2(0, -4) * s, 172.0 * s * (0.5 + 0.55 * t), 104.0 * s * (0.5 + 0.55 * t), 44), Color(0.84, 0.66, 0.40, a))
	# ground shadow
	ci.draw_colored_polygon(Paint.ellipse(c + Vector2(0, 88) * s, 150.0 * s, 14.0 * s, 32), Color(0, 0, 0, 0.32))
	var ink := Color("#1b090c")
	# ---------------- Princess (right) ----------------
	# flowing hair behind head
	_poly(ci, _xf([Vector2(64, -74), Vector2(80, -58), Vector2(78, -34), Vector2(69, -44), Vector2(64, -60)], c, s), ink)
	# gown (bodice + A-line skirt)
	_poly(ci, _xf([
		Vector2(46, -48), Vector2(69, -48), Vector2(73, -22), Vector2(82, 10),
		Vector2(100, 50), Vector2(122, 86), Vector2(104, 92), Vector2(20, 92),
		Vector2(2, 86), Vector2(16, 56), Vector2(36, 16), Vector2(48, -14),
	], c, s), ink)
	# head + bun
	ci.draw_circle(c + Vector2(58, -66) * s, 14.0 * s, ink)
	ci.draw_circle(c + Vector2(66, -79) * s, 7.5 * s, ink)
	# crown (gold accent)
	_poly(ci, _xf([
		Vector2(48, -80), Vector2(47, -90), Vector2(53, -84), Vector2(58, -94),
		Vector2(63, -84), Vector2(69, -90), Vector2(68, -80),
	], c, s), Paint.GOLD_BRIGHT)
	# arm reaching for the rose
	ci.draw_polyline(_xf([Vector2(47, -41), Vector2(30, -31), Vector2(14, -26)], c, s), ink, 7.0 * s, true)
	ci.draw_circle(c + Vector2(47, -41) * s, 4.2 * s, ink)
	ci.draw_circle(c + Vector2(13, -26) * s, 4.2 * s, ink)
	# ---------------- Suitor (left, on one knee) ----------------
	# cape
	_poly(ci, _xf([Vector2(-58, -34), Vector2(-84, -14), Vector2(-94, 26), Vector2(-78, 26), Vector2(-54, -2)], c, s), ink)
	# kneeling back leg
	ci.draw_polyline(_xf([Vector2(-52, 8), Vector2(-68, 62), Vector2(-100, 74)], c, s), ink, 16.0 * s, true)
	ci.draw_circle(c + Vector2(-68, 62) * s, 8.2 * s, ink)
	ci.draw_circle(c + Vector2(-100, 74) * s, 7.0 * s, ink)
	# front leg bent, foot on the ground
	ci.draw_polyline(_xf([Vector2(-50, 8), Vector2(-18, 18), Vector2(-20, 72)], c, s), ink, 13.0 * s, true)
	ci.draw_circle(c + Vector2(-18, 18) * s, 7.0 * s, ink)
	_poly(ci, _xf([Vector2(-26, 76), Vector2(-26, 66), Vector2(2, 72), Vector2(2, 82), Vector2(-26, 82)], c, s), ink)
	# torso leaning forward
	_poly(ci, _xf([
		Vector2(-66, -6), Vector2(-48, -36), Vector2(-30, -30),
		Vector2(-26, -4), Vector2(-38, 14), Vector2(-62, 14),
	], c, s), ink)
	# head
	ci.draw_circle(c + Vector2(-36, -44) * s, 13.5 * s, ink)
	# cap + brim + plume
	_poly(ci, _xf([Vector2(-52, -50), Vector2(-46, -60), Vector2(-28, -58), Vector2(-22, -50)], c, s), ink)
	_poly(ci, _xf([Vector2(-54, -50), Vector2(-20, -50), Vector2(-20, -45), Vector2(-54, -45)], c, s), ink)
	ci.draw_polyline(_xf([Vector2(-44, -60), Vector2(-52, -74), Vector2(-64, -82)], c, s), Paint.GOLD, 2.4 * s, true)
	# extended arm with the rose
	ci.draw_polyline(_xf([Vector2(-44, -30), Vector2(-18, -28), Vector2(4, -30)], c, s), ink, 7.0 * s, true)
	ci.draw_circle(c + Vector2(-44, -30) * s, 4.0 * s, ink)
	ci.draw_circle(c + Vector2(5, -30) * s, 4.4 * s, ink)
	ci.draw_line(c + Vector2(5, -30) * s, c + Vector2(17, -49) * s, Color("#8d7c3c"), 2.6 * s, true)
	_leaf(ci, c + Vector2(10, -40) * s, deg_to_rad(-18.0), 15.0 * s, 6.5 * s)
	_small_rose(ci, c + Vector2(18, -54) * s, 10.5 * s, time)
	# gold rim light on a few edges
	ci.draw_polyline(_xf([Vector2(46, -48), Vector2(48, -14), Vector2(36, 16), Vector2(16, 56), Vector2(2, 86)], c, s), Color(0.9, 0.78, 0.38, 0.62), 1.6 * s, true)
	ci.draw_polyline(_xf([Vector2(-58, -34), Vector2(-84, -14), Vector2(-94, 26)], c, s), Color(0.9, 0.78, 0.38, 0.55), 1.6 * s, true)
	ci.draw_arc(c + Vector2(58, -66) * s, 14.0 * s, -1.2, 0.5, 12, Color(0.9, 0.78, 0.38, 0.55), 1.5 * s, true)
	# drifting petals
	for i in 3:
		var t2 := fmod(time * 0.11 + i * 0.33, 1.0)
		var x := -96.0 + i * 92.0 + sin(t2 * TAU + i * 1.7) * 14.0
		var y := -64.0 + t2 * 128.0
		var alpha := sin(t2 * PI) * 0.66
		_petal(ci, c + Vector2(x, y) * s, time * 0.35 + i * 1.4, 12.0 * s, 5.2 * s,
			Color(0.78, 0.30, 0.32, alpha), Color(0.9, 0.78, 0.38, alpha * 0.85), 1.2 * s, 0.1)

static func _small_rose(ci: CanvasItem, c: Vector2, r: float, _time: float) -> void:
	Paint.glow(ci, c, r * 2.4, r * 2.4, Paint.GOLD_BRIGHT, 0.25)
	for i in 5:
		_petal(ci, c, deg_to_rad(-90.0 + i * 72.0 + 8.0), r * 1.05, r * 0.55, Color("#8d2128"), Color("#e6c862"), 1.4, 0.02)
	for i in 5:
		_petal(ci, c, deg_to_rad(-54.0 + i * 72.0), r * 0.64, r * 0.38, Color("#b02d32"), Color("#e6c862"), 1.2, -0.03)
	ci.draw_circle(c, r * 0.2, Color("#4c1015"))
	ci.draw_arc(c, r * 0.32, 0.1, 3.2, 12, Paint.GOLD_BRIGHT, 1.4, true)

# ---------------------------------------------------------------------------
# Shape helpers
# ---------------------------------------------------------------------------

static func _xf(pts: Array, c: Vector2, s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		var v: Vector2 = p
		out.append(c + v * s)
	return out

static func _poly(ci: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
	if pts.size() >= 3:
		ci.draw_colored_polygon(pts, color)

static func _petal_shape(base: Vector2, angle: float, length: float, half_w: float, curl: float = 0.0, n: int = 14) -> PackedVector2Array:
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

static func _petal(ci: CanvasItem, base: Vector2, angle: float, length: float, half_w: float, fill: Color, outline: Color, line_w: float = 2.0, curl: float = 0.0) -> void:
	var pts := _petal_shape(base, angle, length, half_w, curl)
	ci.draw_colored_polygon(pts, fill)
	if line_w > 0.0 and outline.a > 0.01:
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		ci.draw_polyline(closed, outline, line_w, true)

static func _leaf(ci: CanvasItem, base: Vector2, angle: float, length: float, width: float) -> void:
	var fill := Color("#565227")
	var outline := Color("#ab963f")
	_petal(ci, base, angle, length, width * 0.5, fill, outline, maxf(1.4, width * 0.09), 0.16)
	var dir := Vector2(cos(angle), sin(angle))
	ci.draw_line(base + dir * length * 0.08, base + dir * length * 0.86, Color(outline, 0.7), maxf(1.2, width * 0.06), true)
