## THROWAWAY PROTOTYPE — Game table topology for 2 / 3 / 4 players.
## Variant 0 "Heart hub": shared hub (deck + burned + 2p face-up row + count)
##                         fixed at the table centre, narration band above it.
## Variant 1 "Rim hub":   same hub moved to the left rim of the table.
## Seat ring sits on the top arc at the same coordinates for every count;
## own dock bottom-left, hand bottom-centre, story ribbon bottom-right.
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

func _draw() -> void:
	if app == null:
		return
	_hits = {}
	paint_table(self, app, int(app.variant()), true, _hits)

# ---------------------------------------------------------------------------
# Mock roster
# ---------------------------------------------------------------------------

static func roster(loc: String, count: int) -> Dictionary:
	var p := Strings.names(loc)
	var target := 7 if count == 2 else (5 if count == 3 else 4)
	var self_seat := {
		"id": "self", "name": p.self, "letter": _first_letter(p.self), "robot": false,
		"tokens": 2, "target": target, "discards": [1], "hand_count": 2, "hand": [1, 5], "protected": false,
	}
	var opps: Array = []
	if count == 2:
		opps.append(_opp("wren", p.wren, true, 1, target, [2, 4], 1, true))
	elif count == 3:
		opps.append(_opp("wren", p.wren, true, 1, target, [2], 1, true))
		opps.append(_opp("priya", p.priya, false, 0, target, [1, 4], 2, false))
	else:
		opps.append(_opp("priya", p.priya, false, 0, target, [2], 1, true))
		opps.append(_opp("wren", p.wren, true, 1, target, [1], 1, false))
		opps.append(_opp("tom", p.tom, false, 0, target, [4, 1], 2, false))
	return {
		"self": self_seat,
		"opponents": opps,
		"deck_count": 9,
		"burned": 1,
		"face_up": [2, 3, 5] if count == 2 else [],
		"round": 2,
	}

static func _first_letter(n: String) -> String:
	var t := n.strip_edges()
	return t.substr(0, 1).to_upper() if t != "" else "?"

static func _opp(id: String, name: String, robot: bool, tokens: int, target: int, discards: Array, hand_count: int, protected: bool) -> Dictionary:
	return {
		"id": id, "name": name, "letter": _first_letter(name), "robot": robot,
		"tokens": tokens, "target": target, "discards": discards, "hand_count": hand_count, "protected": protected,
	}

# ---------------------------------------------------------------------------
# Painting
# ---------------------------------------------------------------------------

static func paint_table(ci: CanvasItem, app, variant: int, interactive: bool, hits: Dictionary, force_no_drawer: bool = false, force_no_guard: bool = false, overlay_bg: bool = false) -> void:
	var loc: String = app.locale
	var count: int = int(app.players)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 2.2)
	var data := roster(loc, count)
	var opps: Array = data.opponents
	var positions: Array = Paint.SEAT_POS[count]
	var hover: Vector2 = app.hover if interactive else Vector2(-99999, -99999)
	var guard_on: bool = bool(app.guard) and not force_no_guard
	var turn_id: String = str(app.turn_id)
	var has_turn := turn_id == "self"
	for o in opps:
		if o.id == turn_id:
			has_turn = true
	if not has_turn:
		turn_id = str(opps[0].id) if opps.size() > 0 else "self"
	var target_id: String = str(opps[0].id) if opps.size() > 0 else ""
	# 1) Opponent seats
	for i in opps.size():
		_draw_seat(ci, positions[i], opps[i], turn_id == str(opps[i].id))
		if interactive:
			hits["seat:" + str(opps[i].id)] = Rect2(positions[i].x - 170, positions[i].y - 120, 340, 268)
	# 2) Hub
	if not overlay_bg:
		_draw_hub(ci, variant, data, loc, pulse)
		# 3) Turn light (dim table, light the actor)
		if turn_id == "self":
			Paint.glow(ci, Vector2(960, 1000), 440, 130, Paint.GOLD_BRIGHT, 0.32 + 0.10 * pulse)
		else:
			ci.draw_rect(Rect2(0, 0, 1920, 1080), Color(0.02, 0.012, 0.016, 0.20))
			var turn_pos: Vector2 = _seat_pos(opps, positions, turn_id)
			Paint.glow(ci, turn_pos + Vector2(0, 18), 256, 220, Paint.GOLD_BRIGHT, 0.36 + 0.12 * pulse)
			for i in opps.size():
				if str(opps[i].id) == turn_id:
					_draw_seat(ci, positions[i], opps[i], true)
		# 4) Guard target mode: dim everything, light the accused seat
		if guard_on:
			ci.draw_rect(Rect2(0, 0, 1920, 1080), Color(0.02, 0.012, 0.016, 0.34))
			var tpos: Vector2 = _seat_pos(opps, positions, target_id)
			Paint.glow(ci, tpos + Vector2(0, 18), 256, 220, Paint.GOLD_BRIGHT, 0.46 + 0.10 * pulse)
			for i in opps.size():
				if str(opps[i].id) == target_id:
					_draw_seat(ci, positions[i], opps[i], true)
	# 5) Own dock
	var me: Dictionary = data.self
	Paint.medallion(ci, Paint.SELF_POS, 34.0, str(me.letter), false, true)
	Paint.text_c(ci, str(me.name), Paint.SELF_POS + Vector2(0, 58), 26, Paint.GOLD_BRIGHT, "display", 6)
	Paint.token_row(ci, Paint.SELF_POS + Vector2(0, 86), int(me.tokens), int(me.target), 6.0, 3.0)
	Paint.discard_fan(ci, Paint.SELF_DISCARD, me.discards, 70, 98)
	if interactive:
		hits["self"] = Rect2(0, 900, 320, 140)
	# 6) Hand fan
	var hand: Array = me.hand
	var hover_i := -1
	for i in hand.size():
		var hc := Paint.HAND_CENTER + Vector2((i - (hand.size() - 1) * 0.5) * 192.0, 0)
		if Rect2(hc.x - 110, hc.y - 158, 220, 316).has_point(hover):
			hover_i = i
	for i in hand.size():
		var c := Paint.HAND_CENTER + Vector2((i - (hand.size() - 1) * 0.5) * 192.0, 0)
		var rot := -0.055 if i == 0 else 0.055
		if i == hover_i:
			c += Vector2(0, -18)
			rot = 0.0
			Paint.glow(ci, c, 150, 196, Paint.GOLD_BRIGHT, 0.34 + 0.06 * pulse)
		Paint.card_face(ci, int(hand[i]), c, 220, 316, rot)
		if i == hover_i:
			Paint.text_c(ci, Strings.card_name(loc, int(hand[i])), c + Vector2(0, 176), 23, Paint.PARCHMENT, "hud", 6)
	# 7) Narrative / choice band (y ≈ 330..412)
	if guard_on:
		var target_name := "?"
		for o in opps:
			if str(o.id) == target_id:
				target_name = str(o.name)
		Paint.text_c(ci, Strings.t(loc, "guardHint", {"name": target_name}), Vector2(960, 344), 28, Paint.GOLD_BRIGHT, "hud", 7)
		Paint.text_c(ci, Strings.t(loc, "guardNote"), Vector2(960, 390), 20, Paint.PARCHMENT_DIM, "hud", 5)
	elif not overlay_bg:
		Paint.wrapped(ci, Strings.t(loc, "captionMock"), 960, 336, 1040, 29, Paint.PARCHMENT, "hud", "center", 1.35, 8)
	# 8) Story ribbon (when the drawer is closed)
	var drawer_state: int = 0 if force_no_drawer else int(app.drawer)
	if drawer_state == 0 and not overlay_bg:
		_draw_ribbon(ci, loc, pulse, interactive, hits, hover)
	# 9) Top-right quiet controls (Chat · Leave game), hidden under an open drawer
	if interactive and drawer_state == 0:
		var leave_label: String = Strings.t(loc, "leave")
		var lw := Paint.width(leave_label, 21, "hud")
		var leave_center := Vector2(1876.0 - lw * 0.5, 48.0)
		var leave_rect := Rect2(1876.0 - lw - 16, 26, lw + 32, 44)
		Paint.lit_text(ci, leave_label, leave_center, 21, "hud", leave_rect.has_point(hover), true, Paint.GOLD)
		hits["leave"] = leave_rect
		var chat_label: String = Strings.t(loc, "chat")
		var cw := Paint.width(chat_label, 21, "hud")
		var chat_center := Vector2(leave_rect.position.x - 26.0 - cw * 0.5, 48.0)
		var chat_rect := Rect2(chat_center.x - cw * 0.5 - 16, 26, cw + 32, 44)
		Paint.lit_text(ci, chat_label, chat_center, 21, "hud", chat_rect.has_point(hover), true, Paint.GOLD)
		# unread glow dot beside the toggle
		ci.draw_circle(Vector2(chat_rect.position.x + chat_rect.size.x - 8, 34), 4.0, Paint.GOLD_BRIGHT)
		hits["chat"] = chat_rect
	# 10) Unified right-hand drawer (Chronicle | Chat)
	if drawer_state > 0:
		var active: String = "story" if drawer_state == 1 else "chat"
		Drawer.paint(ci, app, ["story", "chat"], active, hits)
	# 11) Guard rank fan (Fanned Accusation, unchanged) over the hub
	if guard_on:
		_draw_guard_fan(ci, interactive, hits, hover, pulse)

static func _seat_pos(opps: Array, positions: Array, id: String) -> Vector2:
	for i in opps.size():
		if str(opps[i].id) == id:
			return positions[i]
	return Vector2(960, 220)

static func _draw_seat(ci: CanvasItem, pos: Vector2, seat: Dictionary, is_turn: bool) -> void:
	Paint.discard_fan(ci, pos + Vector2(132, 0), seat.discards, 82, 114)
	Paint.back_fan(ci, pos + Vector2(-132, -28), int(seat.hand_count), 58, 84, 0.14, 10)
	Paint.medallion(ci, pos, 46.0, str(seat.letter), bool(seat.robot), false)
	if bool(seat.protected):
		Paint.veil_arc(ci, pos, 46.0, 0.85)
		Paint.wax_seal(ci, pos + Vector2(48, 29), 23.0, "shield")
	Paint.text_c(ci, str(seat.name), pos + Vector2(0, 78), 30, Paint.GOLD_BRIGHT if is_turn else Paint.PARCHMENT, "display", 6)
	Paint.token_row(ci, pos + Vector2(0, 112), int(seat.tokens), int(seat.target))

static func _draw_hub(ci: CanvasItem, variant: int, data: Dictionary, loc: String, pulse: float) -> void:
	var face_up: Array = data.face_up
	if variant == 0:
		# Heart hub: shared kitty fixed at table centre
		var dpos := Vector2(960, 486)
		Paint.glow(ci, dpos, 180, 140, Paint.GOLD_BRIGHT, 0.10 + 0.03 * pulse)
		Paint.card_back(ci, dpos + Vector2(-6, 6), 100, 144, -0.05)
		Paint.card_back(ci, dpos, 100, 144, 0.0)
		var bpos := Vector2(1094, 512)
		Paint.card_back(ci, bpos, 58, 84, 0.08)
		Paint.text_c(ci, Strings.t(loc, "burned"), bpos + Vector2(0, 62), 15, Paint.PARCHMENT_DIM, "hud", 4)
		if not face_up.is_empty():
			var xs := [878.0, 828.0, 778.0]
			Paint.text_c(ci, Strings.t(loc, "faceUp"), Vector2(828, 550), 15, Paint.PARCHMENT_DIM, "hud", 4)
			for i in face_up.size():
				Paint.card_face(ci, int(face_up[i]), Vector2(xs[i], 498), 46, 64, 0.03)
		Paint.text_c(ci, str(int(data.deck_count)), Vector2(960, 600), 46, Paint.GOLD_BRIGHT, "display", 7)
		Paint.text_c(ci, Strings.t(loc, "roundLabel", {"number": int(data.round)}), Vector2(960, 642), 19, Paint.GOLD, "display", 4)
	else:
		# Rim hub: shared kitty at the left rim of the table
		var dpos2 := Vector2(200, 560)
		Paint.glow(ci, dpos2, 140, 130, Paint.GOLD_BRIGHT, 0.08 + 0.02 * pulse)
		Paint.card_back(ci, dpos2 + Vector2(-6, 6), 100, 144, -0.05)
		Paint.card_back(ci, dpos2, 100, 144, 0.0)
		var bpos2 := Vector2(314, 576)
		Paint.card_back(ci, bpos2, 58, 84, 0.08)
		Paint.text_c(ci, Strings.t(loc, "burned"), bpos2 + Vector2(0, 62), 15, Paint.PARCHMENT_DIM, "hud", 4)
		if not face_up.is_empty():
			for i in face_up.size():
				Paint.card_face(ci, int(face_up[i]), Vector2(200, 350 + i * 34), 46, 64, -0.04 + i * 0.04)
			Paint.text_c(ci, Strings.t(loc, "faceUp"), Vector2(200, 470), 15, Paint.PARCHMENT_DIM, "hud", 4)
		Paint.text_c(ci, str(int(data.deck_count)), Vector2(200, 660), 44, Paint.GOLD_BRIGHT, "display", 7)
		Paint.text_c(ci, Strings.t(loc, "roundLabel", {"number": int(data.round)}), Vector2(200, 698), 18, Paint.GOLD, "display", 4)

static func _draw_ribbon(ci: CanvasItem, loc: String, _pulse: float, interactive: bool, hits: Dictionary, hover: Vector2) -> void:
	var lines: Array = Strings.story_lines(loc)
	var rect := Rect2(1296, 846, 574, 214)
	var hov := interactive and rect.has_point(hover)
	if interactive and hov:
		Paint.glow(ci, Vector2(1580, 930), 280, 110, Paint.GOLD_BRIGHT, 0.10)
	if lines.size() > 0:
		Paint.wrapped(ci, str(lines[0]), 1310, 858, 548, 21, Paint.PARCHMENT, "hud", "left", 1.3, 5)
	for i in range(1, mini(4, lines.size())):
		var col := Color(Paint.PARCHMENT_DIM, 0.72 - (i - 1) * 0.16)
		Paint.wrapped(ci, str(lines[i]), 1310, 936 + (i - 1) * 30, 548, 16, col, "hud", "left", 1.25, 4)
	if interactive:
		hits["ribbon"] = rect

static func _draw_guard_fan(ci: CanvasItem, interactive: bool, hits: Dictionary, hover: Vector2, pulse: float) -> void:
	var pivot := Vector2(960, 1160)
	var radius := 630.0
	var ranks := [2, 3, 4, 5, 6, 7, 8]
	var hover_i := -1
	var centers: Array = []
	for i in ranks.size():
		var a := deg_to_rad(-14.0 + 28.0 * float(i) / float(ranks.size() - 1))
		var c := pivot + Vector2(sin(a) * radius, -cos(a) * radius)
		centers.append(c)
		if interactive and Rect2(c.x - 78, c.y - 112, 156, 224).has_point(hover):
			hover_i = i
	for i in ranks.size():
		var c2: Vector2 = centers[i]
		var a2 := deg_to_rad(-14.0 + 28.0 * float(i) / float(ranks.size() - 1))
		var rot := a2 * 0.75
		if i == hover_i:
			c2 += Vector2(0, -30)
			Paint.glow(ci, c2, 140, 180, Paint.GOLD_BRIGHT, 0.42 + 0.08 * pulse)
		Paint.card_face(ci, int(ranks[i]), c2, 146, 208, rot)
		if interactive:
			hits["rank:%d" % int(ranks[i])] = Rect2(c2.x - 78, c2.y - 112, 156, 224)

# ---------------------------------------------------------------------------
# Input (table screen)
# ---------------------------------------------------------------------------

func handle_click(pos: Vector2) -> bool:
	if app == null:
		return false
	var drawer_open: bool = int(app.drawer) > 0
	if drawer_open:
		for dk in ["tab:story", "tab:chat", "drawerClose", "drawerInput", "drawerSend"]:
			if _hits.has(dk) and (_hits[dk] as Rect2).has_point(pos):
				if dk == "tab:story":
					app.drawer = 1
				elif dk == "tab:chat":
					app.drawer = 2
				elif dk == "drawerClose":
					app.drawer = 0
				return true
	# Table clicks stay live while the drawer is open (non-modal)
	for key in _hits.keys():
		if (_hits[key] as Rect2).has_point(pos):
			var k: String = str(key)
			if k.begins_with("seat:"):
				app.turn_id = k.substr(5)
				return true
			if k == "self":
				app.turn_id = "self"
				return true
			if k == "ribbon":
				app.drawer = 1
				return true
			if k == "chat":
				app.drawer = 0 if int(app.drawer) == 2 else 2
				return true
	return false
