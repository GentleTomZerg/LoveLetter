## THROWAWAY PROTOTYPE — Home / room directory, three structural variants.
## 0 Foyer (two columns: crest + create on the left, open tables + code on the right)
## 1 Threshold (centred single column: crest, name, create | join split, list)
## 2 Directory first (open tables are the hero; start/join band below)
## No panels or borders: felt, lit inscriptions, wax-seal primaries.
extends Control

const Paint = preload("res://prototype/redesign_paint.gd")
const Strings = preload("res://prototype/redesign_strings.gd")
const Hero = preload("res://prototype/redesign_hero.gd")

var app = null
var _hits: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _rooms(loc: String) -> Array:
	var p := Strings.names(loc)
	return [
		{"code": "KEST", "names": [p.wren, p.priya], "seated": 2, "capacity": 3},
		{"code": "HART", "names": [p.tom], "seated": 1, "capacity": 2},
		{"code": "MOTH", "names": [p.priya, p.tom, p.wren], "seated": 3, "capacity": 4},
	]

func _hovering(rect: Rect2) -> bool:
	return app != null and rect.has_point(app.hover)

func _draw() -> void:
	if app == null:
		return
	_hits = {}
	var loc: String = app.locale
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 2.2)
	if app.settings_open:
		_draw_settings(ci_dummy(), loc)
		return
	_draw_top_right(loc)
	match int(app.variant()):
		0:
			_draw_foyer(loc, pulse)
		1:
			_draw_threshold(loc, pulse)
		_:
			_draw_directory_first(loc, pulse)

func ci_dummy() -> CanvasItem:
	return self

# ---------------------------------------------------------------------------
# Shared chrome: language + settings (quiet inscriptions, top-right)
# ---------------------------------------------------------------------------

func _draw_top_right(loc: String) -> void:
	var settings_label: String = Strings.t(loc, "settings")
	var sw := Paint.width(settings_label, 22, "hud")
	var settings_c := Vector2(1876.0 - sw * 0.5, 54.0)
	var r1 := Paint.lit_text(self, settings_label, settings_c, 22, "hud", _hovering(Rect2(settings_c.x - sw * 0.5 - 14, 32, sw + 28, 44)), true, Paint.GOLD)
	_hits["settings"] = r1
	var lang_label: String = Strings.t(loc, "locale." + loc)
	var lw := Paint.width(lang_label, 22, "hud")
	var lang_c := Vector2(r1.position.x - 34.0 - lw * 0.5, 54.0)
	var r2 := Paint.lit_text(self, lang_label, lang_c, 22, "hud", _hovering(Rect2(lang_c.x - lw * 0.5 - 14, 32, lw + 28, 44)), true, Paint.GOLD)
	_hits["lang"] = r2

# ---------------------------------------------------------------------------
# Variant 0 — Foyer
# ---------------------------------------------------------------------------

func _draw_foyer(loc: String, pulse: float) -> void:
	var cxL := 520.0
	var cxR := 1320.0
	Hero.paint(self, app, Vector2(cxL, 178), 0.92, 306, 56)
	Paint.wrapped(self, Strings.t(loc, "tagline"), cxL, 352, 620, 22, Paint.PARCHMENT_DIM, "hud", "center", 1.4)
	# Name calling card
	_hits["name"] = _name_block(cxL, 458, 42)
	# Players chips
	Paint.text_c(self, Strings.t(loc, "players"), Vector2(cxL, 606), 18, Paint.GOLD_DIM, "hud")
	_chips(cxL, 654, 25.0, 92.0)
	# Create room (primary)
	var create_rect := Paint.primary_button(self, Vector2(cxL, 760), Strings.t(loc, "createRoom"), 30, "display", _hovering(Rect2(cxL - 170, 724, 340, 72)), pulse)
	_hits["create"] = create_rect
	# Open tables
	Paint.text_c(self, Strings.t(loc, "openTables"), Vector2(cxR, 170), 36, Paint.GOLD, "display")
	var rooms := _rooms(loc)
	for i in rooms.size():
		_room_row_wide(cxR, 228.0 + i * 88.0, rooms[i], 330.0)
	# Join with a room code
	_code_block(cxR, 560.0, 36, 60.0)
	var join_label: String = Strings.t(loc, "joinRoom")
	var join_c := Vector2(cxR, 706.0)
	var jr := Paint.lit_text(self, join_label, join_c, 28, "display", _hovering(Rect2(cxR - 110, 678, 220, 56)), true, Paint.GOLD)
	_hits["join"] = jr

func _name_block(cx: float, cap_y: float, size: int) -> Rect2:
	var loc: String = app.locale
	Paint.text_c(self, Strings.t(loc, "yourName"), Vector2(cx, cap_y), 18, Paint.GOLD_DIM, "hud")
	var name: String = Strings.t(loc, "selfName")
	var text_c := Vector2(cx, cap_y + 54.0)
	var w := Paint.width(name, size, "display")
	var rect := Rect2(cx - 200, cap_y + 12, 400, 74)
	var hov := _hovering(rect)
	if hov:
		Paint.glow(self, text_c, maxf(150.0, w * 0.7), 46, Paint.GOLD_BRIGHT, 0.28)
	Paint.text_c(self, name, text_c, size, Paint.GOLD_BRIGHT if hov else Paint.PARCHMENT, "display", 5)
	var line_y := cap_y + 80.0
	draw_line(Vector2(cx - 170, line_y), Vector2(cx + 170, line_y), Paint.GOLD_BRIGHT if hov else Color(Paint.GOLD, 0.5), 1.5, true)
	return rect

func _chips(cx: float, cy: float, r: float, gap: float) -> void:
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 2.2)
	for i in 3:
		var n := i + 2
		var c := Vector2(cx + (i - 1) * gap, cy)
		var rect := Rect2(c.x - r - 8, c.y - r - 8, (r + 8) * 2, (r + 8) * 2)
		Paint.chip(self, c, r, str(n), int(app.capacity) == n, _hovering(rect), pulse)
		_hits["cap:%d" % n] = rect

func _room_row_wide(cx: float, ytop: float, room: Dictionary, half_w: float) -> void:
	var loc: String = app.locale
	var rect := Rect2(cx - half_w, ytop, half_w * 2.0, 82)
	var hov := _hovering(rect)
	if hov:
		Paint.glow(self, Vector2(cx, ytop + 40), half_w * 0.95, 54, Paint.GOLD_BRIGHT, 0.24)
	Paint.text_l(self, str(room.code), Vector2(cx - half_w + 26, ytop + 54), 36, Paint.GOLD_BRIGHT if hov else Paint.GOLD, "display")
	var names: String = " · ".join(PackedStringArray(room.names))
	Paint.text_l(self, names, Vector2(cx - half_w + 190, ytop + 51), 23, Paint.PARCHMENT_DIM if not hov else Paint.PARCHMENT, "hud")
	Paint.text_r(self, Strings.t(loc, "seatedFraction", {"seated": room.seated, "capacity": room.capacity}), cx + half_w - 26, ytop + 44, 21, Paint.PARCHMENT_DIM if not hov else Paint.GOLD_BRIGHT, "hud")
	draw_line(Vector2(cx - half_w + 20, ytop + 76), Vector2(cx + half_w - 20, ytop + 76), Color(Paint.GOLD, 0.16), 1.0)
	_hits["room:" + str(room.code)] = rect

func _code_block(cx: float, top_y: float, size: int, gap: float) -> void:
	var loc: String = app.locale
	Paint.text_c(self, Strings.t(loc, "haveCode"), Vector2(cx, top_y), 20, Paint.GOLD_DIM, "hud")
	var code: String = str(app.code_input)
	var n := 4
	var total := gap * (n - 1)
	var area := Rect2(cx - total * 0.5 - 44, top_y + 30, total + 88, 76)
	var hov := _hovering(area)
	if hov:
		Paint.glow(self, Vector2(cx, top_y + 64), total * 0.7, 50, Paint.GOLD_BRIGHT, 0.22)
	for i in n:
		var x := cx + (i - (n - 1) * 0.5) * gap
		var ch: String = code[i] if i < code.length() else "_"
		Paint.text_c(self, ch, Vector2(x, top_y + 56), size, Paint.GOLD_BRIGHT if hov else Paint.PARCHMENT, "display")
		draw_line(Vector2(x - 22, top_y + 78), Vector2(x + 22, top_y + 78), Paint.GOLD_BRIGHT if hov else Color(Paint.GOLD, 0.5), 1.5, true)
	_hits["code"] = area

# ---------------------------------------------------------------------------
# Variant 1 — Threshold (centred)
# ---------------------------------------------------------------------------

func _draw_threshold(loc: String, pulse: float) -> void:
	Hero.paint(self, app, Vector2(960, 130), 0.68, 228, 44)
	Paint.wrapped(self, Strings.t(loc, "tagline"), 960, 262, 900, 22, Paint.PARCHMENT_DIM, "hud", "center", 1.4)
	_hits["name"] = _name_block(960, 312, 42)
	# Create block (left)
	Paint.text_c(self, Strings.t(loc, "players"), Vector2(560, 432), 18, Paint.GOLD_DIM, "hud")
	_chips_at(560, 476, 23.0, 92.0)
	var create_rect := Paint.primary_button(self, Vector2(560, 556), Strings.t(loc, "createRoom"), 28, "display", _hovering(Rect2(550 - 160, 522, 320, 68)), pulse, 22.0)
	_hits["create"] = create_rect
	# Join block (right)
	_code_block(1360, 432, 36, 58.0)
	var join_label: String = Strings.t(loc, "joinRoom")
	var jr := Paint.lit_text(self, join_label, Vector2(1360, 572), 28, "display", _hovering(Rect2(1360 - 110, 546, 220, 52)), true, Paint.GOLD)
	_hits["join"] = jr
	# Ornament between the two blocks
	Paint.diamond(self, Vector2(960, 484), 8, Color(Paint.GOLD, 0.5))
	Paint.diamond(self, Vector2(960, 530), 5, Color(Paint.GOLD, 0.32))
	# Open tables list
	Paint.text_c(self, Strings.t(loc, "openTables"), Vector2(960, 658), 32, Paint.GOLD, "display")
	var rooms := _rooms(loc)
	for i in rooms.size():
		_room_row_narrow(960, 692.0 + i * 58.0, rooms[i])

func _chips_at(cx: float, cy: float, r: float, gap: float) -> void:
	_chips(cx, cy, r, gap)

func _room_row_narrow(cx: float, ytop: float, room: Dictionary) -> void:
	var loc: String = app.locale
	var half_w := 360.0
	var rect := Rect2(cx - half_w, ytop, half_w * 2.0, 54)
	var hov := _hovering(rect)
	if hov:
		Paint.glow(self, Vector2(cx, ytop + 27), half_w * 0.95, 36, Paint.GOLD_BRIGHT, 0.22)
	Paint.text_l(self, str(room.code), Vector2(cx - half_w + 20, ytop + 38), 30, Paint.GOLD_BRIGHT if hov else Paint.GOLD, "display")
	var names: String = " · ".join(PackedStringArray(room.names))
	Paint.text_l(self, names, Vector2(cx - half_w + 150, ytop + 36), 21, Paint.PARCHMENT_DIM if not hov else Paint.PARCHMENT, "hud")
	Paint.text_r(self, Strings.t(loc, "seatedFraction", {"seated": room.seated, "capacity": room.capacity}), cx + half_w - 20, ytop + 32, 19, Paint.PARCHMENT_DIM if not hov else Paint.GOLD_BRIGHT, "hud")
	draw_line(Vector2(cx - half_w + 14, ytop + 50), Vector2(cx + half_w - 14, ytop + 50), Color(Paint.GOLD, 0.14), 1.0)
	_hits["room:" + str(room.code)] = rect

# ---------------------------------------------------------------------------
# Variant 2 — Directory first
# ---------------------------------------------------------------------------

func _draw_directory_first(loc: String, pulse: float) -> void:
	Paint.text_c(self, Strings.t(loc, "openTables"), Vector2(960, 130), 46, Paint.GOLD, "display")
	var rooms := _rooms(loc)
	for i in rooms.size():
		_room_row_hero(960, 172.0 + i * 108.0, rooms[i])
	Paint.diamond(self, Vector2(960, 540), 7, Color(Paint.GOLD, 0.45))
	Paint.diamond(self, Vector2(900, 540), 4, Color(Paint.GOLD, 0.25))
	Paint.diamond(self, Vector2(1020, 540), 4, Color(Paint.GOLD, 0.25))
	# Left: start a table
	Paint.text_c(self, Strings.t(loc, "startTitle"), Vector2(560, 596), 30, Paint.GOLD, "display")
	_hits["name"] = _name_block(560, 634, 38)
	Paint.text_c(self, Strings.t(loc, "players"), Vector2(560, 752), 18, Paint.GOLD_DIM, "hud")
	_chips(560, 794, 22.0, 86.0)
	var create_rect := Paint.primary_button(self, Vector2(560, 880), Strings.t(loc, "createRoom"), 27, "display", _hovering(Rect2(560 - 150, 848, 300, 64)), pulse, 21.0)
	_hits["create"] = create_rect
	# Right: join a table
	Paint.text_c(self, Strings.t(loc, "joinTitle"), Vector2(1360, 596), 30, Paint.GOLD, "display")
	_code_block(1360, 642, 36, 58.0)
	var join_label: String = Strings.t(loc, "joinRoom")
	var jr := Paint.lit_text(self, join_label, Vector2(1360, 788), 28, "display", _hovering(Rect2(1360 - 110, 760, 220, 56)), true, Paint.GOLD)
	_hits["join"] = jr

func _room_row_hero(cx: float, ytop: float, room: Dictionary) -> void:
	var loc: String = app.locale
	var half_w := 430.0
	var rect := Rect2(cx - half_w, ytop, half_w * 2.0, 100)
	var hov := _hovering(rect)
	if hov:
		Paint.glow(self, Vector2(cx, ytop + 50), half_w * 0.95, 64, Paint.GOLD_BRIGHT, 0.24)
	Paint.text_l(self, str(room.code), Vector2(cx - half_w + 50, ytop + 70), 42, Paint.GOLD_BRIGHT if hov else Paint.GOLD, "display")
	var names: String = " · ".join(PackedStringArray(room.names))
	Paint.text_l(self, names, Vector2(cx - half_w + 240, ytop + 66), 24, Paint.PARCHMENT_DIM if not hov else Paint.PARCHMENT, "hud")
	Paint.text_r(self, Strings.t(loc, "seatedFraction", {"seated": room.seated, "capacity": room.capacity}), cx + half_w - 50, ytop + 60, 22, Paint.PARCHMENT_DIM if not hov else Paint.GOLD_BRIGHT, "hud")
	draw_line(Vector2(cx - half_w + 40, ytop + 96), Vector2(cx + half_w - 40, ytop + 96), Color(Paint.GOLD, 0.16), 1.0)
	_hits["room:" + str(room.code)] = rect

# ---------------------------------------------------------------------------
# Settings sheet (parchment, ink) — server URL, reduced motion, language
# ---------------------------------------------------------------------------

func _draw_settings(_ci: CanvasItem, loc: String) -> void:
	var sheet := Rect2(960 - 360, 540 - 215, 720, 430)
	Paint.parchment(self, Vector2(960, 540), sheet.size, -0.008, true)
	Paint.wax_seal(self, Vector2(sheet.position.x + sheet.size.x - 66, sheet.position.y + sheet.size.y - 58), 34, "heart")
	Paint.text_c(self, Strings.t(loc, "settings"), Vector2(960, 392), 34, Paint.INK_RED, "display")
	var left := 660.0
	var right := 1260.0
	# Server URL row
	Paint.text_l(self, Strings.t(loc, "serverUrl"), Vector2(left, 480), 24, Paint.INK, "hud")
	Paint.text_r(self, Strings.t(loc, "serverUrlValue"), right, 476, 21, Paint.INK_SEPIA, "hud")
	draw_line(Vector2(left, 494), Vector2(right, 494), Color(Paint.INK_SEPIA, 0.45), 1.0)
	# Reduced motion row
	Paint.text_l(self, Strings.t(loc, "reducedMotion"), Vector2(left, 556), 24, Paint.INK, "hud")
	var box := Rect2(right - 26, 536, 26, 26)
	draw_rect(box, Color(Paint.INK, 0.75), false, 2.0)
	draw_polyline(PackedVector2Array([Vector2(box.position.x + 5, box.position.y + 13), Vector2(box.position.x + 11, box.position.y + 20), Vector2(box.position.x + 23, box.position.y + 5)]), Paint.INK_RED, 3.0, true)
	# Language row
	Paint.text_l(self, Strings.t(loc, "language"), Vector2(left, 632), 24, Paint.INK, "hud")
	var lang_area := Rect2(right - 190, 604, 196, 46)
	var hov := _hovering(lang_area)
	var text := "EN  ·  中文"
	if loc == "en":
		text = "EN  ·  中文"
	var w := Paint.width(text, 22, "hud")
	Paint.text_l(self, text, Vector2(right - w, 639), 22, Paint.INK if hov else Paint.INK_SEPIA, "hud")
	_hits["lang2"] = lang_area
	draw_line(Vector2(left, 664), Vector2(right - 190, 664), Color(Paint.INK_SEPIA, 0.25), 1.0)
	# Close
	var close_label: String = Strings.t(loc, "close")
	var cw := Paint.width(close_label, 26, "display")
	var close_rect := Rect2(960 - cw * 0.5 - 24, 690, cw + 48, 48)
	var close_hov := _hovering(close_rect)
	Paint.text_c(self, close_label, Vector2(960, 714), 26, Paint.INK_RED if close_hov else Paint.INK_SEPIA, "display")
	_hits["settings-off"] = close_rect

# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func handle_click(pos: Vector2) -> bool:
	if app == null:
		return false
	if app.settings_open:
		for key in _hits.keys():
			if (_hits[key] as Rect2).has_point(pos):
				if key == "lang2":
					app.toggle_locale()
					return true
				if key == "settings-off":
					app.settings_open = false
					return true
				return true
		app.settings_open = false
		return true
	for key in _hits.keys():
		if (_hits[key] as Rect2).has_point(pos):
			var k: String = str(key)
			if k == "lang":
				app.toggle_locale()
			elif k == "settings":
				app.settings_open = true
			elif k.begins_with("cap:"):
				app.capacity = int(k.substr(4))
			elif k.begins_with("room:"):
				app.code_input = k.substr(5)
			return true
	return false
