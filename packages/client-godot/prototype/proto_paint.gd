## THROWAWAY PROTOTYPE paint helpers for the UI redesign variants.
## Draws physical tabletop objects (medallions, wax seals, cards, light).
extends RefCounted

const Palette = preload("res://theme/palette.gd")

const GOLD := Color("#c9a227")
const GOLD_BRIGHT := Color("#e6c862")
const GOLD_DIM := Color("#8a6e22")
const PARCHMENT := Color("#f0e2c4")
const PARCHMENT_DIM := Color("#cbb995")
const DEEP := Color("#120608")

static var _tex_cache: Dictionary = {}

static func rank_tex(rank: int) -> Texture2D:
	return _tex("res://assets/cards/%d.png" % rank)

static func back_tex() -> Texture2D:
	return _tex("res://assets/cards/back-light.png")

static func _tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path)
	return _tex_cache[path]

static func display_font() -> Font:
	return _tex_font("res://assets/fonts/CinzelDecorative-Bold.ttf")

static func hud_font() -> Font:
	return _tex_font("res://assets/fonts/Inter-Variable.ttf")

static func _tex_font(path: String) -> Font:
	var key := "font:" + path
	if not _tex_cache.has(key):
		_tex_cache[key] = load(path)
	return _tex_cache[key]

static func ellipse(center: Vector2, rx: float, ry: float, steps: int = 64) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps:
		var t := TAU * float(i) / float(steps)
		pts.append(center + Vector2(cos(t) * rx, sin(t) * ry))
	return pts

static func closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	if out.size() > 0:
		out.append(out[0])
	return out

static func ellipse_wire(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, width: float = 2.0) -> void:
	ci.draw_polyline(closed(ellipse(center, rx, ry, 72)), color, width, true)

static func glow(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, strength: float = 0.6) -> void:
	for i in range(12, 0, -1):
		var t := float(i) / 12.0
		var a := color.a * strength * 0.10 * (1.0 - t) + color.a * strength * 0.02
		ci.draw_colored_polygon(ellipse(center, rx * (0.45 + t * 0.7), ry * (0.45 + t * 0.7), 40), Color(color.r, color.g, color.b, a))

static func turn_aura(ci: CanvasItem, center: Vector2, rx: float, ry: float, pulse: float) -> void:
	glow(ci, center, rx * 1.25, ry * 1.25, Color(GOLD_BRIGHT), 0.34 + 0.14 * pulse)
	ellipse_wire(ci, center, rx, ry, Color(GOLD_BRIGHT, 0.78 + 0.18 * pulse), 3.0)
	ellipse_wire(ci, center, rx * 0.93, ry * 0.93, Color(GOLD, 0.32 + 0.12 * pulse), 1.5)

static func text_centered(ci: CanvasItem, text: String, center: Vector2, size: int, color: Color, kind: String = "hud", outline: bool = true) -> void:
	var f: Font = display_font() if kind == "display" else hud_font()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := Vector2(center.x - w * 0.5, center.y + size * 0.34)
	if outline:
		ci.draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color("#160709"))
	ci.draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

static func text_left(ci: CanvasItem, text: String, pos: Vector2, size: int, color: Color, kind: String = "hud", outline: bool = false) -> void:
	var f: Font = display_font() if kind == "display" else hud_font()
	if outline:
		ci.draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color("#160709"))
	ci.draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

static func medallion(ci: CanvasItem, c: Vector2, r: float, letter: String, robot: bool, is_self: bool) -> void:
	ci.draw_circle(c + Vector2(0, r * 0.12), r + 3.0, Color(0, 0, 0, 0.45))
	ci.draw_circle(c, r + 3.0, GOLD)
	ci.draw_circle(c, r, Color("#2a0d12") if not is_self else Color("#4b141c"))
	var fill := Color("#63202a") if not robot else Color("#352c38")
	ci.draw_circle(c, r - 4.0, fill)
	ci.draw_arc(c, r - 8.0, PI * 1.02, PI * 1.78, 20, Color(1, 1, 1, 0.16), 2.0, true)
	if robot:
		var metal := Color("#d9c79c")
		var s := r * 0.5
		ci.draw_rect(Rect2(c + Vector2(-s, -s * 0.75), Vector2(s * 2.0, s * 1.5)), metal, false, 2.5)
		ci.draw_circle(c + Vector2(-s * 0.42, -s * 0.16), s * 0.2, Color("#1a1016"))
		ci.draw_circle(c + Vector2(s * 0.42, -s * 0.16), s * 0.2, Color("#1a1016"))
		ci.draw_line(c + Vector2(0, -s * 0.75), c + Vector2(0, -s * 1.35), metal, 2.0)
		ci.draw_circle(c + Vector2(0, -s * 1.45), s * 0.18, GOLD)
	else:
		text_centered(ci, letter, c + Vector2(0, 0), int(r * 0.95), PARCHMENT, "display", false)

static func heart_points(center: Vector2, scale: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 20:
		var t := TAU * float(i) / 20.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		pts.append(center + Vector2(x, y) * scale)
	return pts

static func token_row(ci: CanvasItem, center: Vector2, tokens: int, target: int, r: float = 7.0, gap: float = 4.0) -> void:
	var total := float(target) * (r * 2.0 + gap) - gap
	var x0 := center.x - total * 0.5 + r
	for i in target:
		var p := Vector2(x0 + i * (r * 2.0 + gap), center.y)
		if i < tokens:
			ci.draw_circle(p + Vector2(0, 1.5), r + 1.5, Color(0, 0, 0, 0.45))
			ci.draw_circle(p, r + 1.5, GOLD)
			ci.draw_circle(p, r, Color("#a11d1d"))
			ci.draw_circle(p + Vector2(-r * 0.3, -r * 0.38), r * 0.45, Color(1, 1, 1, 0.16))
			ci.draw_colored_polygon(heart_points(p + Vector2(0, 0.5), r * 0.048), Color("#ffe9c9"))
		else:
			ci.draw_circle(p, r, Color(0, 0, 0, 0.28))
			ci.draw_arc(p, r, 0.0, TAU, 20, Color(GOLD, 0.45), 1.5, true)
			ci.draw_colored_polygon(heart_points(p + Vector2(0, 0.5), r * 0.04), Color(GOLD, 0.22))

static func wax_seal(ci: CanvasItem, c: Vector2, r: float, glyph: String = "shield") -> void:
	ci.draw_circle(c + Vector2(0, 2.5), r + 2.5, Color(0, 0, 0, 0.5))
	ci.draw_circle(c, r + 2.0, GOLD_BRIGHT)
	ci.draw_circle(c, r, Color("#a11d1d"))
	ci.draw_circle(c, r * 0.86, Color("#8d1717"))
	ci.draw_circle(c + Vector2(-r * 0.32, -r * 0.36), r * 0.26, Color(1, 1, 1, 0.14))
	if glyph == "shield":
		var s := r * 0.5
		var pts := PackedVector2Array([
			c + Vector2(-s, -s * 0.9), c + Vector2(s, -s * 0.9),
			c + Vector2(s, s * 0.15), c + Vector2(0, s * 1.05), c + Vector2(-s, s * 0.15),
		])
		ci.draw_colored_polygon(pts, PARCHMENT)
		ci.draw_polyline(closed(pts), Color("#6e1111"), 1.5, true)

static func card_shadow(ci: CanvasItem, center: Vector2, w: float, h: float, rot: float = 0.0) -> void:
	ci.draw_set_transform(center + Vector2(0, 10), rot, Vector2.ONE)
	ci.draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), Color(0, 0, 0, 0.38))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func card_face(ci: CanvasItem, rank: int, center: Vector2, w: float, h: float, rot: float = 0.0) -> void:
	card_shadow(ci, center, w, h, rot)
	ci.draw_set_transform(center, rot, Vector2.ONE)
	ci.draw_texture_rect(rank_tex(rank), Rect2(-w * 0.5, -h * 0.5, w, h), false)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func card_back(ci: CanvasItem, center: Vector2, w: float, h: float, rot: float = 0.0) -> void:
	card_shadow(ci, center, w, h, rot)
	ci.draw_set_transform(center, rot, Vector2.ONE)
	ci.draw_texture_rect(back_tex(), Rect2(-w * 0.5, -h * 0.5, w, h), false)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## A small stacked fan of face-up discarded cards (deduction surface).
static func discard_fan(ci: CanvasItem, anchor: Vector2, ranks: Array, w: float, h: float, step: float = 0.06) -> void:
	if ranks.is_empty():
		return
	var n := ranks.size()
	for i in n:
		var off := Vector2((i - (n - 1) * 0.5) * step * h * 1.5, 0.0)
		var rot := (i - (n - 1) * 0.5) * step
		card_face(ci, int(ranks[i]), anchor + off, w, h, rot)

## Tiny horizontal row of face-up discarded cards (compact seats).
static func discard_row(ci: CanvasItem, anchor: Vector2, ranks: Array, w: float, h: float, overlap: float = 0.55) -> void:
	if ranks.is_empty():
		return
	var step := w * overlap
	var x0 := anchor.x - step * (ranks.size() - 1) * 0.5
	for i in ranks.size():
		card_face(ci, int(ranks[i]), Vector2(x0 + i * step, anchor.y), w, h)

## Face-down fan of n cards centred on `center`.
static func back_fan(ci: CanvasItem, center: Vector2, count: int, w: float, h: float, spread: float = 0.14, gap: float = 14.0) -> void:
	for i in count:
		var ang := (i - (count - 1) * 0.5) * spread
		var off := Vector2((i - (count - 1) * 0.5) * gap, absf(i - (count - 1) * 0.5) * 4.0)
		card_back(ci, center + off, w, h, ang)

## Shopfront "veil" arc draped over a medallion (Handmaid protection, Variant B/C).
static func veil_arc(ci: CanvasItem, c: Vector2, r: float, alpha: float = 0.75) -> void:
	ci.draw_arc(c, r + 12.0, PI * 1.02, PI * 1.98, 28, Color(PARCHMENT, alpha * 0.55), 6.0, true)
	ci.draw_arc(c, r + 5.0, PI * 1.08, PI * 1.92, 24, Color(PARCHMENT, alpha * 0.35), 2.0, true)
	for i in 6:
		var a := PI * 1.15 + i * (PI * 0.7 / 5.0)
		var p := c + Vector2(cos(a), sin(a)) * (r + 12.0)
		ci.draw_circle(p, 2.4, Color(PARCHMENT, alpha * 0.7))
