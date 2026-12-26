## THROWAWAY PROTOTYPE chrome — the dark pill at the top-left, NOT part of any
## design. Clickable surface tabs, variant cycle, locale toggle.
extends Control

const Paint = preload("res://prototype/redesign_paint.gd")
const Strings = preload("res://prototype/redesign_strings.gd")

var app = null
var hits: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	if app == null:
		return
	hits = {}
	var loc: String = app.locale
	var y := 30.0
	var x := 36.0
	var base := Paint.font("hud")
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Measure first so the pill fits
	var parts: Array = []
	parts.append({"text": Strings.t(loc, "proto.label"), "action": "", "color": Color("#8fa2c4"), "size": 14})
	for s in ["home", "lobby", "table", "overlays"]:
		var idx: int = ["home", "lobby", "table", "overlays"].find(s) + 1
		parts.append({
			"text": "%d %s" % [idx, Strings.t(loc, "surface." + s)],
			"action": "surface:" + s,
			"color": Color("#ffffff") if app.surface == s else Color("#b4c0d8"),
			"size": 15,
		})
	parts.append({"text": "·", "action": "", "color": Color("#6b7a99"), "size": 15})
	var vname: String = Strings.t(loc, "variant.%s.%d" % [app.surface, int(app.variant())])
	var vcount: int = int(app.variant_count())
	parts.append({"text": "%s %d/%d" % [vname, int(app.variant()) + 1, vcount], "action": "variant", "color": Color("#ffd88a"), "size": 15})
	parts.append({"text": "·", "action": "", "color": Color("#6b7a99"), "size": 15})
	if app.surface == "home":
		parts.append({"text": Strings.t(loc, "hero.%d" % int(app.hero)), "action": "hero", "color": Color("#ffd88a"), "size": 15})
		parts.append({"text": "·", "action": "", "color": Color("#6b7a99"), "size": 15})
	parts.append({"text": Strings.t(loc, "locale." + loc), "action": "lang", "color": Color("#b4c0d8"), "size": 15})
	var total := 0.0
	for p in parts:
		total += Paint.width(str(p.text), int(p.size), "hud") + 18.0
	total += 14.0
	# Pill
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.035, 0.055, 0.105, 0.86)
	box.border_color = Color(0.62, 0.72, 0.9, 0.16)
	box.set_border_width_all(1)
	box.set_corner_radius_all(17)
	draw_style_box(box, Rect2(20, 12, total + 16, 34))
	x = 36.0
	for p in parts:
		var txt := str(p.text)
		var w := Paint.width(txt, int(p.size), "hud")
		var rect := Rect2(x - 6, 15, w + 12, 28)
		var hov: bool = (p.action != "") and rect.has_point(app.hover)
		var col: Color = p.color
		if hov:
			col = Color("#ffffff")
		draw_string(base, Vector2(x, y - 2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(p.size), col)
		if hov:
			draw_line(Vector2(x, y + 7), Vector2(x + w, y + 7), Color(col, 0.7), 1.0)
		if p.action != "":
			hits[p.action] = rect
		x += w + 18.0
