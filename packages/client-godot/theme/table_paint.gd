## Painterly tabletop objects for the "Candlelit Parlour" table: medallions,
## wax seals, tokens, card faces/backs and pools of light. Shared by the table
## layer and the Guard's Fanned Accusation.
extends RefCounted

const Palette = preload("res://theme/palette.gd")
const Fonts = preload("res://theme/fonts.gd")

const GOLD := Palette.GOLD
const GOLD_BRIGHT := Color("#e6c862")
const GOLD_DIM := Color("#8a6e22")
const PARCHMENT := Palette.PARCHMENT
const PARCHMENT_DIM := Color("#cbb995")
const DEEP := Color("#120608")

static var _cache: Dictionary = {}

static func rank_tex(rank: int) -> Texture2D:
	return _tex("res://assets/cards/%d.png" % rank)

static func back_tex() -> Texture2D:
	return _tex("res://assets/cards/back-light.png")

static func _tex(path: String) -> Texture2D:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]

static func display_font() -> Font:
	return Fonts.display()

static func hud_font() -> Font:
	return Fonts.hud()

static func _font(path: String) -> Font:
	var key := "font:" + path
	if not _cache.has(key):
		_cache[key] = load(path)
	return _cache[key]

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

static func glow(ci: CanvasItem, center: Vector2, rx: float, ry: float, color: Color, strength: float = 0.6) -> void:
	for i in range(12, 0, -1):
		var t := float(i) / 12.0
		var a := color.a * strength * 0.10 * (1.0 - t) + color.a * strength * 0.02
		ci.draw_colored_polygon(ellipse(center, rx * (0.45 + t * 0.7), ry * (0.45 + t * 0.7), 40), Color(color.r, color.g, color.b, a))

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
		text_centered(ci, letter, c, int(r * 0.95), PARCHMENT, "display", false)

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
			ci.draw_circle(p, r, Palette.WAX_SEAL)
			ci.draw_circle(p + Vector2(-r * 0.3, -r * 0.38), r * 0.45, Color(1, 1, 1, 0.16))
			ci.draw_colored_polygon(heart_points(p + Vector2(0, 0.5), r * 0.048), Color("#ffe9c9"))
		else:
			ci.draw_circle(p, r, Color(0, 0, 0, 0.28))
			ci.draw_arc(p, r, 0.0, TAU, 20, Color(GOLD, 0.45), 1.5, true)
			ci.draw_colored_polygon(heart_points(p + Vector2(0, 0.5), r * 0.04), Color(GOLD, 0.22))

static func wax_seal(ci: CanvasItem, c: Vector2, r: float, glyph: String = "shield", scale: float = 1.0) -> void:
	if scale <= 0.02:
		return
	var rr := r * scale
	ci.draw_circle(c + Vector2(0, 2.5), rr + 2.5, Color(0, 0, 0, 0.5))
	ci.draw_circle(c, rr + 2.0, GOLD_BRIGHT)
	ci.draw_circle(c, rr, Palette.WAX_SEAL)
	ci.draw_circle(c, rr * 0.86, Color("#8d1717"))
	ci.draw_circle(c + Vector2(-rr * 0.32, -rr * 0.36), rr * 0.26, Color(1, 1, 1, 0.14))
	if glyph == "shield":
		var s := rr * 0.5
		var pts := PackedVector2Array([
			c + Vector2(-s, -s * 0.9), c + Vector2(s, -s * 0.9),
			c + Vector2(s, s * 0.15), c + Vector2(0, s * 1.05), c + Vector2(-s, s * 0.15),
		])
		ci.draw_colored_polygon(pts, PARCHMENT)
		ci.draw_polyline(closed(pts), Color("#6e1111"), 1.5, true)
	elif glyph == "heart":
		ci.draw_colored_polygon(heart_points(c + Vector2(0, 0.5), rr * 0.045), Color("#ffe9c9"))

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

static func discard_fan(ci: CanvasItem, anchor: Vector2, ranks: Array, w: float, h: float, step: float = 0.06) -> void:
	if ranks.is_empty():
		return
	var n := ranks.size()
	for i in n:
		var off := Vector2((i - (n - 1) * 0.5) * step * h * 1.5, 0.0)
		var rot := (i - (n - 1) * 0.5) * step
		card_face(ci, int(ranks[i]), anchor + off, w, h, rot)

static func back_fan(ci: CanvasItem, center: Vector2, count: int, w: float, h: float, spread: float = 0.14, gap: float = 14.0) -> void:
	for i in count:
		var ang := (i - (count - 1) * 0.5) * spread
		var off := Vector2((i - (count - 1) * 0.5) * gap, absf(i - (count - 1) * 0.5) * 4.0)
		card_back(ci, center + off, w, h, ang)

static func veil_arc(ci: CanvasItem, c: Vector2, r: float, alpha: float = 0.75) -> void:
	ci.draw_arc(c, r + 12.0, PI * 1.02, PI * 1.98, 28, Color(PARCHMENT, alpha * 0.55), 6.0, true)
	ci.draw_arc(c, r + 5.0, PI * 1.08, PI * 1.92, 24, Color(PARCHMENT, alpha * 0.35), 2.0, true)
	for i in 6:
		var a := PI * 1.15 + i * (PI * 0.7 / 5.0)
		var p := c + Vector2(cos(a), sin(a)) * (r + 12.0)
		ci.draw_circle(p, 2.4, Color(PARCHMENT, alpha * 0.7))

# ---------------------------------------------------------------------------
# Text with bundled CJK fallbacks
# ---------------------------------------------------------------------------

static func text_width(text: String, size: int, kind: String = "hud") -> float:
	var f: Font = display_font() if kind == "display" else hud_font()
	return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

static func text_l(ci: CanvasItem, text: String, pos: Vector2, size: int, color: Color, kind: String = "hud", outline: int = 0, outline_color: Color = Color("#160709")) -> void:
	var f: Font = display_font() if kind == "display" else hud_font()
	if outline > 0:
		ci.draw_string_outline(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, outline_color)
	ci.draw_string(f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

static func text_c(ci: CanvasItem, text: String, center: Vector2, size: int, color: Color, kind: String = "hud", outline: int = 0, outline_color: Color = Color("#160709")) -> void:
	var w := text_width(text, size, kind)
	text_l(ci, text, Vector2(center.x - w * 0.5, center.y + size * 0.34), size, color, kind, outline, outline_color)

static func text_r(ci: CanvasItem, text: String, right_x: float, center_y: float, size: int, color: Color, kind: String = "hud", outline: int = 0, outline_color: Color = Color("#160709")) -> void:
	var w := text_width(text, size, kind)
	text_l(ci, text, Vector2(right_x - w, center_y + size * 0.34), size, color, kind, outline, outline_color)

static func wrap_lines(text: String, kind: String, size: int, max_width: float) -> Array:
	var f: Font = display_font() if kind == "display" else hud_font()
	var lines: Array = []
	for para in text.split("\n"):
		var tokens: Array = []
		var cur := ""
		for i in para.length():
			var ch := para[i]
			var code := ch.unicode_at(0)
			if ch == " ":
				if cur != "":
					tokens.append(cur)
					cur = ""
				tokens.append(" ")
			elif code >= 0x2E80:
				if cur != "":
					tokens.append(cur)
					cur = ""
				tokens.append(ch)
			else:
				cur += ch
		if cur != "":
			tokens.append(cur)
		var line := ""
		for tok in tokens:
			var trial := line + str(tok)
			if line != "" and f.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_width:
				lines.append(line.strip_edges())
				line = "" if tok == " " else str(tok)
			else:
				line = trial
		lines.append(line.strip_edges())
	return lines

## Draw wrapped text; `x_anchor` is the centre for align "center", the left
## edge for "left", the right edge for "right". Returns the height used.
static func wrapped(ci: CanvasItem, text: String, x_anchor: float, top_y: float, max_width: float, size: int, color: Color, kind: String = "hud", align: String = "center", line_gap: float = 1.35, outline: int = 0, outline_color: Color = Color("#160709")) -> float:
	var lines: Array = wrap_lines(text, kind, size, max_width)
	var line_h := float(size) * line_gap
	for i in lines.size():
		var line: String = lines[i]
		var w := text_width(line, size, kind)
		var x := x_anchor
		if align == "center":
			x = x_anchor - w * 0.5
		elif align == "right":
			x = x_anchor - w
		text_l(ci, line, Vector2(x, top_y + size * 0.82 + i * line_h), size, color, kind, outline, outline_color)
	return float(lines.size()) * line_h

# ---------------------------------------------------------------------------
# Diegetic props shared by Home / Lobby / Game
# ---------------------------------------------------------------------------

const PAPER := Color("#efe0c0")
const INK := Color("#2a1a12")
const INK_RED := Color("#7a1b1e")
const INK_SEPIA := Color("#7a5a36")

## Soft parchment sheet (letter / ledger page — no panel box).
static func parchment(ci: CanvasItem, center: Vector2, size: Vector2, rot: float = 0.0, hairline: bool = true) -> void:
	ci.draw_set_transform(center, rot, Vector2.ONE)
	var half := size * 0.5
	for i in range(7, 0, -1):
		var grow := float(i) * 3.5
		ci.draw_rect(Rect2(-half.x - grow, -half.y - grow + 12, size.x + grow * 2.0, size.y + grow * 2.0), Color(0, 0, 0, 0.045))
	ci.draw_rect(Rect2(-half.x, -half.y, size.x, size.y), PAPER)
	if hairline:
		ci.draw_rect(Rect2(-half.x, -half.y, size.x, size.y), Color(INK_SEPIA, 0.35), false, 1.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

static func diamond(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0),
	]), color)

## Inlaid room code on the felt (gold letters with a dark emboss shadow).
static func embossed_code(ci: CanvasItem, code: String, center: Vector2, size: int, spacing: float, pulse: float = 0.5) -> float:
	var f: Font = display_font()
	var chars: Array = []
	for i in code.length():
		chars.append(code[i])
	var total := 0.0
	for ch in chars:
		total += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	total += spacing * (chars.size() - 1)
	var x := center.x - total * 0.5
	glow(ci, center, total * 0.62, size * 0.9, GOLD_BRIGHT, 0.20 + 0.05 * pulse)
	for ch in chars:
		var w := f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var pos := Vector2(x, center.y + size * 0.34)
		ci.draw_string(f, pos + Vector2(3, 5), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.55))
		ci.draw_string(f, pos, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, GOLD_BRIGHT)
		x += w + spacing
	return total
