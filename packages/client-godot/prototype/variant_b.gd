## THROWAWAY PROTOTYPE — Variant B: "Court Ledger".
## Narration-first: a permanent ledger column on the left carries the story
## and the directive; the table sits to the right with medallions on ribbons,
## a spotlight for the active seat, and a veil for protection.
extends "res://prototype/proto_variant_base.gd"

const SEATS := {"priya": Vector2(810, 300), "wren": Vector2(1570, 300)}
const SEAT_R := 58.0
const HAND_CARD_SIZE := Vector2(200, 288)
const HAND_CENTER := Vector2(1200, 930)
const DISCARD_SELF := Vector2(800, 1000)

var _painter: Painter
var _prompt: Label
var _prompt_header: Label
var _prompt_note: Label
var _entries: Array = []
var _hand_cards: Array = []
var _last_caption: String = ""
var _last_prompt: String = ""
var _last_note: String = ""
var _ledger_x := 56.0
var _ledger_w := 372.0

var turn_pos: Vector2 = Vector2(810, 300)
var _turn_from := {}
var _turn_to := {}
var _turn_t: float = 1.0
var _seal_scale: Dictionary = {}
var _seal_from: Dictionary = {}
var _seal_to: Dictionary = {}
var _seal_t: Dictionary = {}


func _build() -> void:
	_painter = _make_painter(_paint, true)
	# Ledger header.
	var header := _make_label("THE STORY", Vector2(_ledger_x, 52), _ledger_w, 24, Paint.GOLD_DIM, "hud", HORIZONTAL_ALIGNMENT_LEFT, false)
	header.add_theme_constant_override("outline_size", 4)
	for i in 5:
		var size_px := 30 if i == 0 else 22
		var col := Paint.PARCHMENT if i == 0 else Color(Paint.PARCHMENT_DIM, 0.82 - i * 0.12)
		var l := _make_label("", Vector2(_ledger_x, 140 if i == 0 else 300 + (i - 1) * 124), _ledger_w, size_px, col, "hud", HORIZONTAL_ALIGNMENT_LEFT)
		l.add_theme_constant_override("outline_size", 4)
		_entries.append(l)
	# Directive at the foot of the ledger.
	_prompt_header = _make_label("YOUR MOVE", Vector2(_ledger_x, 810), _ledger_w, 20, Paint.GOLD_DIM, "hud", HORIZONTAL_ALIGNMENT_LEFT, false)
	_prompt_header.add_theme_constant_override("outline_size", 4)
	_prompt_header.visible = false
	_prompt = _make_label("", Vector2(_ledger_x, 846), _ledger_w, 27, Paint.GOLD_BRIGHT, "hud", HORIZONTAL_ALIGNMENT_LEFT)
	_prompt.add_theme_constant_override("outline_size", 5)
	_prompt_note = _make_label("", Vector2(_ledger_x, 952), _ledger_w, 20, Color("#d98a8a"), "hud", HORIZONTAL_ALIGNMENT_LEFT)
	_prompt_note.add_theme_constant_override("outline_size", 4)
	var b_log := _make_flat_button("Chronicle", Vector2(1740, 28), 20)
	b_log.visible = false
	for p in state.players:
		_seal_scale[p.id] = 1.0 if p.protected else 0.0
	var a := _turn_anchor(state.turn)
	turn_pos = a
	_build_hand()
	refresh()


func _build_hand() -> void:
	for c in _hand_cards:
		c.queue_free()
	_hand_cards.clear()
	var hand: Array = state.hand
	var n := hand.size()
	var spacing := 172.0
	var x0 := HAND_CENTER.x - (n - 1) * spacing * 0.5
	var y := 1064.0 - HAND_CARD_SIZE.y - 56.0
	var own_turn: bool = state.turn == _self_player().id
	for i in n:
		var c := _make_hand_card(i, int(hand[i]), HAND_CARD_SIZE, own_turn)
		c.position = Vector2(x0 + i * spacing - HAND_CARD_SIZE.x * 0.5, y)
		c.rotation = deg_to_rad(-2.0 + i * 4.0)
		_hand_cards.append(c)


func _turn_anchor(pid: String) -> Vector2:
	if SEATS.has(pid):
		return SEATS[pid]
	return Vector2(HAND_CENTER.x, 850)


func anchor_of(pid: String) -> Vector2:
	if SEATS.has(pid):
		return SEATS[pid] + Vector2(-120, -40)
	return Vector2(HAND_CENTER.x, 890)


func _discard_anchor(pid: String) -> Vector2:
	if SEATS.has(pid):
		return SEATS[pid] + Vector2(0, 214)
	return DISCARD_SELF


func refresh() -> void:
	# Ledger entries: newest first.
	var chron: Array = state.chronicle
	for i in range(1, _entries.size()):
		var l: Label = _entries[i]
		var idx := chron.size() - i
		l.text = str(chron[idx]) if idx >= 0 else ""
	var newest: Label = _entries[0]
	if state.caption != _last_caption:
		_last_caption = state.caption
		newest.text = state.caption
		newest.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(newest, "modulate:a", 1.0, 0.4)
	if state.prompt_text != _last_prompt:
		_last_prompt = state.prompt_text
		_prompt.text = state.prompt_text
		_prompt.visible = state.prompt_text != ""
		_prompt_header.visible = state.prompt_text != ""
		_prompt.modulate.a = 0.0
		var tw2 := create_tween()
		tw2.tween_property(_prompt, "modulate:a", 1.0, 0.3)
	if state.prompt_note != _last_note:
		_last_note = state.prompt_note
		_prompt_note.text = state.prompt_note
	var own_turn: bool = state.turn == _self_player().id
	var hand: Array = state.hand
	for i in _hand_cards.size():
		var c: HandCard = _hand_cards[i]
		if i < hand.size():
			c.tex = Paint.rank_tex(int(hand[i]))
			c.selected = i == state.selected
			c.glowing = own_turn and (state.prompt_kind == "play" or state.prompt_kind == "card")
			c.hovered = hover_index == i
			c.queue_redraw()
	if _painter:
		_painter.queue_redraw()


func _process(delta: float) -> void:
	if _turn_t < 1.0:
		_turn_t = minf(1.0, _turn_t + delta / 0.55)
		var e := smoothstep(0.0, 1.0, _turn_t)
		turn_pos = (_turn_from.pos as Vector2).lerp(_turn_to.pos as Vector2, e)
		_painter.queue_redraw()
	var any_seal := false
	for pid in _seal_t.keys():
		if _seal_t[pid] < 1.0:
			_seal_t[pid] = minf(1.0, _seal_t[pid] + delta / 0.42)
			var e2: float = _seal_t[pid]
			var sf: float = _seal_from[pid]
			var st: float = _seal_to[pid]
			_seal_scale[pid] = lerpf(sf, st, 1.0 - pow(1.0 - e2, 3.0))
			any_seal = true
	if any_seal:
		_painter.queue_redraw()


func on_event(ev: Dictionary) -> void:
	_fly_card(int(ev.card), anchor_of(ev.actor), _discard_anchor(ev.actor), 92, 128)
	if ev.has("protect"):
		var pid: String = ev.protect
		_seal_from[pid] = 0.0
		_seal_to[pid] = 1.0
		_seal_t[pid] = 0.0
		_seal_scale[pid] = 0.0
	if ev.has("unprotect"):
		var pid2: String = ev.unprotect
		_seal_from[pid2] = 1.0
		_seal_to[pid2] = 0.0
		_seal_t[pid2] = 0.0
	_turn_from = {"pos": turn_pos}
	_turn_to = {"pos": _turn_anchor(state.turn)}
	_turn_t = 0.0
	_build_hand()
	refresh()


func _paint(ci: CanvasItem) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var pulse := 0.5 + 0.5 * sin(t * 2.2)
	# Quiet ink wash behind the ledger column.
	ci.draw_rect(Rect2(0, 0, 460, 1080), Color(0.035, 0.014, 0.018, 0.55))
	ci.draw_line(Vector2(460, 110), Vector2(460, 970), Color(Paint.GOLD, 0.22), 1.5)
	ci.draw_line(Vector2(_ledger_x, 100), Vector2(_ledger_x + _ledger_w, 100), Color(Paint.GOLD, 0.35), 1.5)
	# Latest story line marker.
	Paint.text_left(ci, "❖", Vector2(22, 172), 22, Paint.GOLD, "hud", false)
	# Spotlight on the active seat: a warm cone from the top of the stage.
	if SEATS.has(state.turn):
		var tc: Vector2 = turn_pos
		var cone := PackedVector2Array([Vector2(tc.x - 40, -20), Vector2(tc.x + 40, -20), Vector2(tc.x + 210, tc.y + 170), Vector2(tc.x - 210, tc.y + 170)])
		ci.draw_colored_polygon(cone, Color(Paint.GOLD_BRIGHT, 0.055 + 0.015 * pulse))
		Paint.glow(ci, tc, 230, 200, Paint.GOLD_BRIGHT, 0.32 + 0.12 * pulse)
	elif state.turn == _self_player().id:
		Paint.glow(ci, Vector2(HAND_CENTER.x, 960), 420, 150, Paint.GOLD_BRIGHT, 0.30 + 0.10 * pulse)
	# Valid target glow.
	for p in state.players:
		if p.self:
			continue
		if state.target_pid == p.id:
			var c: Vector2 = SEATS[p.id]
			var intensity := 0.55 + (0.25 if hover_seat == p.id else 0.0)
			Paint.glow(ci, c, 240, 210, Paint.GOLD_BRIGHT, intensity)
	# Seats.
	for p in state.players:
		if p.self:
			continue
		_draw_opponent(ci, p, pulse)
	# Deck, top of the table.
	Paint.card_back(ci, Vector2(1190, 190), 110, 158, -0.03)
	Paint.card_back(ci, Vector2(1196, 196), 110, 158, 0.02)
	Paint.text_centered(ci, str(state.deck), Vector2(1196, 300), 38, Paint.GOLD_BRIGHT, "display")
	Paint.text_centered(ci, "in the deck", Vector2(1196, 328), 17, Paint.PARCHMENT_DIM, "hud")
	Paint.card_back(ci, Vector2(1344, 270), 60, 86, 0.08)
	Paint.text_centered(ci, "burned", Vector2(1344, 330), 16, Paint.PARCHMENT_DIM, "hud")
	# Own seat.
	_draw_self(ci)


func _draw_opponent(ci: CanvasItem, p: Dictionary, _pulse: float) -> void:
	var c: Vector2 = SEATS[p.id]
	var is_turn: bool = state.turn == p.id
	var is_target: bool = state.target_pid == p.id
	# Discard row under the medallion (the deduction surface).
	Paint.discard_row(ci, c + Vector2(0, 214), p.discards, 66, 92, 0.62)
	# Hand count as small backs tucked behind the medallion.
	Paint.back_fan(ci, c + Vector2(118, -52), int(p.hand_count), 52, 76, 0.12, 8)
	# Medallion.
	Paint.medallion(ci, c, SEAT_R, p.letter, p.robot, p.self)
	# Protection: a pale veil draped over the medallion + a wax seal.
	if p.protected:
		var s: float = _seal_scale.get(p.id, 1.0)
		if s > 0.02:
			Paint.veil_arc(ci, c, SEAT_R, 0.85 * s)
			Paint.wax_seal(ci, c + Vector2(SEAT_R + 10, SEAT_R - 10), 24.0 * s, "shield")
	# Name ribbon under the medallion.
	var col := Paint.GOLD_BRIGHT if is_turn else Paint.PARCHMENT
	_ribbon(ci, c + Vector2(0, 92), p.name, col, is_turn)
	Paint.token_row(ci, c + Vector2(0, 136), int(p.tokens), int(p.target))
	if is_target and not p.protected:
		Paint.ellipse_wire(ci, c, 100, 100, Color(Paint.GOLD_BRIGHT, 0.65 + 0.2 * sin(Time.get_ticks_msec() / 240.0)), 2.5)


func _ribbon(ci: CanvasItem, center: Vector2, text: String, color: Color, lit: bool) -> void:
	var f: Font = Paint.display_font()
	var fs := 26
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 44.0
	var r := Rect2(center.x - w * 0.5, center.y - 20, w, 34)
	ci.draw_rect(Rect2(r.position + Vector2(0, 4), r.size), Color(0, 0, 0, 0.35))
	ci.draw_rect(r, Color("#3a1116") if not lit else Color("#5a1a1e"))
	ci.draw_rect(r, Color(Paint.GOLD, 0.7 if lit else 0.35), false, 1.5)
	# Tail notches.
	for side in [-1.0, 1.0]:
		var x: float = center.x + side * (w * 0.5)
		var notch := PackedVector2Array([Vector2(x, center.y - 20), Vector2(x + side * 16, center.y - 20), Vector2(x + side * 4, center.y - 3), Vector2(x + side * 16, center.y + 14), Vector2(x, center.y + 14)])
		ci.draw_colored_polygon(notch, Color("#3a1116") if not lit else Color("#5a1a1e"))
	Paint.text_centered(ci, text, center + Vector2(0, -3), fs, color, "display", false)


func _draw_self(ci: CanvasItem) -> void:
	var me := _self_player()
	var c := Vector2(590, 988)
	Paint.medallion(ci, c, 34.0, me.letter, me.robot, true)
	Paint.text_centered(ci, me.name, c + Vector2(0, 58), 26, Paint.GOLD_BRIGHT, "display")
	Paint.token_row(ci, c + Vector2(0, 86), int(me.tokens), int(me.target), 6.0, 3.0)
	Paint.discard_fan(ci, DISCARD_SELF, me.discards, 66, 92)
	if me.protected:
		var s: float = _seal_scale.get(me.id, 0.0)
		if s > 0.02:
			Paint.veil_arc(ci, c, 34.0, 0.8 * s)
			Paint.wax_seal(ci, c + Vector2(40, 24), 20.0 * s, "shield")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var m: Vector2 = event.position
		var found := ""
		for pid in SEATS.keys():
			if m.distance_to(SEATS[pid]) < 190.0:
				found = pid
		if found != hover_seat:
			hover_seat = found
			hover_index = -1
			if _painter:
				_painter.queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var m2: Vector2 = event.position
		for pid in SEATS.keys():
			if m2.distance_to(SEATS[pid]) < 190.0:
				emit_signal("seat_clicked", pid)
				accept_event()
				return
