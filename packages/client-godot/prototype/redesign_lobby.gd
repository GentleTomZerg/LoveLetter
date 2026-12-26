## THROWAWAY PROTOTYPE — Lobby / waiting room ("the table before the deal").
## Variant 0: room code inlaid in the felt at table centre.
## Variant 1: code + invite as a wax-sealed parchment letter at table centre.
## Seats sit at their final game positions; empty seats are face-down card backs.
extends Control

const Paint = preload("res://prototype/redesign_paint.gd")
const Strings = preload("res://prototype/redesign_strings.gd")
const Drawer = preload("res://prototype/redesign_drawer.gd")

var app = null
var _hits: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _hovering(rect: Rect2) -> bool:
	return app != null and rect.has_point(app.hover)

func _letter_of(name: String) -> String:
	var t := name.strip_edges()
	return t.substr(0, 1).to_upper() if t != "" else "?"

func _draw() -> void:
	if app == null:
		return
	_hits = {}
	var loc: String = app.locale
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 2.2)
	var count := int(app.players)
	var p := Strings.names(loc)
	# --- Top-right quiet controls ---
	var leave_label: String = Strings.t(loc, "leave")
	var lw := Paint.width(leave_label, 21, "hud")
	var leave_rect := Paint.lit_text(self, leave_label, Vector2(1876.0 - lw * 0.5, 48.0), 21, "hud", _hovering(Rect2(1876.0 - lw - 16, 26, lw + 32, 44)), true, Paint.GOLD)
	_hits["leave"] = leave_rect
	var chat_label: String = Strings.t(loc, "chat")
	var cw := Paint.width(chat_label, 21, "hud")
	var chat_x := leave_rect.position.x - 26.0 - cw * 0.5
	var chat_rect := Paint.lit_text(self, chat_label, Vector2(chat_x, 48.0), 21, "hud", _hovering(Rect2(chat_x - cw * 0.5 - 16, 26, cw + 32, 44)), true, Paint.GOLD)
	_hits["chat"] = chat_rect
	# --- Seats (preview of the game ring) ---
	_draw_seats(loc, count, p)
	# --- Centre content ---
	var seated := _seated_count(count)
	if int(app.variant()) == 0:
		_draw_table_set(loc, pulse)
	else:
		_draw_sealed_letter(loc, pulse)
	# status + start with robots
	var status: String = Strings.t(loc, "statusWaiting", {"seated": seated, "capacity": count})
	Paint.text_c(self, status, Vector2(960, 792), 24, Paint.PARCHMENT, "hud", 6)
	var btn := Paint.primary_button(self, Vector2(960, 860), Strings.t(loc, "startRobots"), 27, "display", _hovering(Rect2(960 - 210, 826, 420, 68)), pulse, 22.0)
	_hits["robots"] = btn
	# --- Drawer (chat only in the waiting room) ---
	if int(app.drawer) > 0:
		Drawer.paint(self, app, ["chat"], "chat", _hits)

func _seated_count(count: int) -> int:
	# 2p: self only; 3p: self + robot; 4p: self + human + robot
	if count == 2:
		return 1
	if count == 3:
		return 2
	return 3

func _opponents(loc: String, count: int) -> Array:
	var p := Strings.names(loc)
	var out: Array = []
	if count == 2:
		out.append({"pos": Paint.SEAT_POS[2][0], "empty": true})
	elif count == 3:
		out.append({"pos": Paint.SEAT_POS[3][0], "name": p.wren, "robot": true})
		out.append({"pos": Paint.SEAT_POS[3][1], "empty": true})
	else:
		out.append({"pos": Paint.SEAT_POS[4][0], "name": p.priya, "robot": false})
		out.append({"pos": Paint.SEAT_POS[4][1], "name": p.wren, "robot": true})
		out.append({"pos": Paint.SEAT_POS[4][2], "empty": true})
	return out

func _draw_seats(loc: String, count: int, p: Dictionary) -> void:
	for seat in _opponents(loc, count):
		var pos: Vector2 = seat.pos
		if seat.get("empty", false):
			Paint.card_back(self, pos, 86, 124, -0.06)
			Paint.text_c(self, Strings.t(loc, "waiting"), pos + Vector2(0, 90), 23, Paint.PARCHMENT_DIM, "hud", 4)
		else:
			Paint.medallion(self, pos, 46.0, _letter_of(str(seat.name)), bool(seat.robot), false)
			Paint.text_c(self, str(seat.name), pos + Vector2(0, 78), 30, Paint.PARCHMENT, "display", 5)
			if bool(seat.robot):
				Paint.text_c(self, Strings.t(loc, "robot"), pos + Vector2(0, 106), 18, Paint.GOLD_DIM, "hud", 3)
	# Own seat (always shown at the game's bottom-left dock position)
	var me: String = p.self
	Paint.medallion(self, Paint.SELF_POS, 34.0, _letter_of(me), false, true)
	Paint.text_c(self, me, Paint.SELF_POS + Vector2(0, 58), 26, Paint.GOLD_BRIGHT, "display", 5)
	Paint.text_c(self, Strings.t(loc, "selfTag"), Paint.SELF_POS + Vector2(0, 84), 18, Paint.GOLD_DIM, "hud", 3)

func _draw_table_set(loc: String, pulse: float) -> void:
	# Room code inlaid in the felt: no plaque, no border.
	Paint.glow(self, Vector2(960, 468), 340, 190, Paint.GOLD_BRIGHT, 0.12 + 0.03 * pulse)
	Paint.text_c(self, Strings.t(loc, "roomCode"), Vector2(960, 380), 19, Paint.GOLD_DIM, "hud")
	Paint.embossed_code(self, Strings.t(loc, "lobbyCode"), Vector2(960, 458), 112, 28.0, pulse)
	Paint.wrapped(self, Strings.t(loc, "lobbyTagline"), 960, 548, 820, 22, Paint.PARCHMENT_DIM, "hud", "center", 1.4)
	_copy_actions(960, 664)

func _draw_sealed_letter(loc: String, pulse: float) -> void:
	Paint.parchment(self, Vector2(960, 470), Vector2(780, 370), -0.022, true)
	Paint.wax_seal(self, Vector2(1310, 622), 38, "heart")
	Paint.text_c(self, Strings.t(loc, "roomCode"), Vector2(960, 388), 20, Paint.INK_SEPIA, "hud")
	Paint.text_c(self, Strings.t(loc, "lobbyCode"), Vector2(960, 456), 88, Paint.INK_RED, "display")
	Paint.diamond(self, Vector2(960, 508), 6, Color(Paint.INK_RED, 0.45))
	Paint.wrapped(self, Strings.t(loc, "lobbyTagline"), 960, 528, 620, 22, Paint.INK, "hud", "center", 1.4)
	_copy_actions(960, 716)

func _copy_actions(cx: float, cy: float) -> void:
	var loc: String = app.locale
	var a: String = Strings.t(loc, "copyCode")
	var b: String = Strings.t(loc, "copyInvite")
	var wa := Paint.width(a, 24, "hud")
	var wb := Paint.width(b, 24, "hud")
	var gap := 58.0
	var total := wa + wb + gap
	var xa := cx - total * 0.5 + wa * 0.5
	var xb := cx + total * 0.5 - wb * 0.5
	var ra := Paint.lit_text(self, a, Vector2(xa, cy), 24, "hud", _hovering(Rect2(xa - wa * 0.5 - 16, cy - 22, wa + 32, 44)), true, Paint.GOLD)
	var rb := Paint.lit_text(self, b, Vector2(xb, cy), 24, "hud", _hovering(Rect2(xb - wb * 0.5 - 16, cy - 22, wb + 32, 44)), true, Paint.GOLD)
	_hits["copyCode"] = ra
	_hits["copyInvite"] = rb
	# tiny separator
	Paint.diamond(self, Vector2(cx, cy), 4, Color(Paint.GOLD, 0.55))

func handle_click(pos: Vector2) -> bool:
	if app == null:
		return false
	if int(app.drawer) > 0:
		for key in _hits.keys():
			if (_hits[key] as Rect2).has_point(pos):
				var dk: String = str(key)
				if dk == "drawerClose":
					app.drawer = 0
				return true
		# click outside the sheet closes it
		var sheet := Drawer.RECT
		if not sheet.has_point(pos):
			app.drawer = 0
		return true
	for key in _hits.keys():
		if (_hits[key] as Rect2).has_point(pos):
			var k: String = str(key)
			if k == "chat":
				app.drawer = 2
			return true
	return false
