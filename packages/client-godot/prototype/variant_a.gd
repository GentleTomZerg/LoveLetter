## THROWAWAY PROTOTYPE — Variant A: "Diegetic Table".
## No panels, no frames. Seats are defined by their contents on the felt;
## turn is light, protection is a wax seal that drops onto the mat.
extends "res://prototype/proto_variant_base.gd"

const SEATS := {"priya": Vector2(310, 300), "wren": Vector2(1610, 300)}
const SEAT_R := 46.0
const HAND_CARD_SIZE := Vector2(210, 302)
const DISCARD_CENTER_SELF := Vector2(345, 992)

var _painter: Painter
var _caption: Label
var _prompt: Label
var _hand_cards: Array = []
var _last_caption: String = ""
var _last_prompt: String = ""

var turn_pos: Vector2 = Vector2(310, 318)
var turn_rx: float = 200.0
var turn_ry: float = 180.0
var _turn_from := {}
var _turn_to := {}
var _turn_t: float = 1.0
var _seal_scale: Dictionary = {}
var _seal_from: Dictionary = {}
var _seal_to: Dictionary = {}
var _seal_t: Dictionary = {}


func _build() -> void:
	_painter = _make_painter(_paint, true)
	_caption = _make_label(state.caption, Vector2(280, 528), 1360, 30, Paint.PARCHMENT)
	_caption.add_theme_constant_override("outline_size", 8)
	_prompt = _make_label("", Vector2(330, 640), 1260, 27, Paint.GOLD_BRIGHT)
	_prompt.add_theme_constant_override("outline_size", 7)
	var b_log := _make_flat_button("Chronicle", Vector2(1640, 30), 21)
	b_log.pressed.connect(func(): emit_signal("overlay_requested", "log"))
	var b_chat := _make_flat_button("Chat", Vector2(1768, 30), 21)
	b_chat.pressed.connect(func(): emit_signal("overlay_requested", "chat"))
	var b_leave := _make_flat_button("Leave", Vector2(1846, 30), 21)
	b_leave.pressed.connect(func(): emit_signal("overlay_requested", "leave"))
	for p in state.players:
		_seal_scale[p.id] = 1.0 if p.protected else 0.0
	var a := _turn_anchor(state.turn)
	turn_pos = a.pos
	turn_rx = a.rx
	turn_ry = a.ry
	_build_hand()
	refresh()


func _build_hand() -> void:
	for c in _hand_cards:
		c.queue_free()
	_hand_cards.clear()
	var hand: Array = state.hand
	var n := hand.size()
	var spacing := 178.0
	var x0 := 960.0 - (n - 1) * spacing * 0.5
	var y := 706.0
	var own_turn: bool = state.turn == _self_player().id
	for i in n:
		var c := _make_hand_card(i, int(hand[i]), HAND_CARD_SIZE, own_turn)
		c.position = Vector2(x0 + i * spacing - HAND_CARD_SIZE.x * 0.5, y)
		c.rotation = deg_to_rad(-2.5 + i * 5.0)
		_hand_cards.append(c)


func _turn_anchor(pid: String) -> Dictionary:
	if SEATS.has(pid):
		return {"pos": SEATS[pid] + Vector2(0, 18), "rx": 200.0, "ry": 180.0}
	return {"pos": Vector2(960, 988), "rx": 432.0, "ry": 142.0}


func anchor_of(pid: String) -> Vector2:
	if SEATS.has(pid):
		return SEATS[pid] + Vector2(-132, -24)
	return Vector2(960, 930)


func _discard_anchor(pid: String) -> Vector2:
	if SEATS.has(pid):
		return SEATS[pid] + Vector2(132, 0)
	return DISCARD_CENTER_SELF


func refresh() -> void:
	if state.caption != _last_caption:
		_last_caption = state.caption
		_caption.text = state.caption
		_caption.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_caption, "modulate:a", 1.0, 0.35)
	var prompt_text: String = state.prompt_text
	if prompt_text != _last_prompt:
		_last_prompt = prompt_text
		_prompt.text = prompt_text
		_prompt.modulate.a = 0.0
		var tw2 := create_tween()
		tw2.tween_property(_prompt, "modulate:a", 1.0, 0.25)
	var own_turn: bool = state.turn == _self_player().id
	var hand: Array = state.hand
	for i in _hand_cards.size():
		var c: HandCard = _hand_cards[i]
		if i < hand.size():
			c.tex = Paint.rank_tex(int(hand[i]))
			c.selected = (i == state.selected)
			c.glowing = own_turn and (state.prompt_kind == "play" or state.prompt_kind == "card")
			c.hovered = hover_index == i
			c.queue_redraw()
	if _painter:
		_painter.queue_redraw()


func _process(delta: float) -> void:
	if _turn_t < 1.0:
		_turn_t = minf(1.0, _turn_t + delta / 0.55)
		var e := smoothstep(0.0, 1.0, _turn_t)
		turn_pos = (_turn_from.pos as Vector2).lerp(_turn_to.pos, e)
		turn_rx = lerpf(_turn_from.rx, _turn_to.rx, e)
		turn_ry = lerpf(_turn_from.ry, _turn_to.ry, e)
		_painter.queue_redraw()
	var any_seal := false
	for pid in _seal_t.keys():
		if _seal_t[pid] < 1.0:
			_seal_t[pid] = minf(1.0, _seal_t[pid] + delta / 0.42)
			var e2: float = _seal_t[pid]
			# ease-out-back for a satisfying seal "thunk"
			var back: float = 1.0 + 0.25 * sin(e2 * PI) * (1.0 - e2)
			var sf: float = _seal_from[pid]
			var st: float = _seal_to[pid]
			_seal_scale[pid] = lerpf(sf, st, 1.0 - pow(1.0 - e2, 3.0)) * (back if st > 0.5 else 1.0)
			any_seal = true
	if any_seal:
		_painter.queue_redraw()


func on_event(ev: Dictionary) -> void:
	_fly_card(int(ev.card), anchor_of(ev.actor), _discard_anchor(ev.actor), 96, 134)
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
	var dest := _turn_anchor(state.turn)
	_turn_from = {"pos": turn_pos, "rx": turn_rx, "ry": turn_ry}
	_turn_to = dest
	_turn_t = 0.0
	_build_hand()
	refresh()


func _paint(ci: CanvasItem) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var pulse := 0.5 + 0.5 * sin(t * 2.2)
	# Top rail (no boxes — just quiet brass inscription).
	Paint.text_left(ci, "ROOM KESTREL", Vector2(56, 58), 20, Paint.GOLD_DIM, "hud")
	Paint.text_left(ci, "ROUND 3", Vector2(238, 58), 20, Paint.GOLD_DIM, "hud")
	Paint.text_left(ci, "DECK 9", Vector2(356, 58), 20, Paint.GOLD_DIM, "hud")
	# Turn light.
	Paint.turn_aura(ci, turn_pos, turn_rx, turn_ry, pulse)
	# Opponent valid-target glow (under the seat contents).
	for p in state.players:
		if p.self:
			continue
		if state.target_pid == p.id:
			var c: Vector2 = SEATS[p.id]
			var intensity := 0.55 + (0.25 if hover_seat == p.id else 0.0)
			Paint.glow(ci, c + Vector2(0, 18), 236, 202, Paint.GOLD_BRIGHT, intensity)
	# Opponents.
	for p in state.players:
		if p.self:
			continue
		_draw_opponent(ci, p, pulse)
	# Center deck.
	Paint.card_back(ci, Vector2(954, 300), 122, 176, -0.05)
	Paint.card_back(ci, Vector2(960, 294), 122, 176, 0.0)
	Paint.text_centered(ci, str(state.deck), Vector2(960, 404), 40, Paint.GOLD_BRIGHT, "display")
	Paint.text_centered(ci, "in the deck", Vector2(960, 436), 18, Paint.PARCHMENT_DIM, "hud")
	# Burned card, face-down & small beside the deck.
	Paint.card_back(ci, Vector2(1128, 388), 64, 92, 0.08)
	Paint.text_centered(ci, "burned", Vector2(1128, 448), 17, Paint.PARCHMENT_DIM, "hud")
	# Own discard pile + own medallion.
	_draw_self(ci, pulse)


func _draw_opponent(ci: CanvasItem, p: Dictionary, _pulse: float) -> void:
	var c: Vector2 = SEATS[p.id]
	var is_turn: bool = state.turn == p.id
	var is_target: bool = state.target_pid == p.id
	# Hand count as a small face-down fan to the left of the medallion.
	Paint.back_fan(ci, c + Vector2(-132, -30), int(p.hand_count), 58, 84, 0.14, 10)
	# Discard pile to the right.
	Paint.discard_fan(ci, c + Vector2(132, 0), p.discards, 82, 114)
	# Medallion.
	Paint.medallion(ci, c, SEAT_R, p.letter, p.robot, p.self)
	# Name & seals.
	var name_col := Paint.GOLD_BRIGHT if (is_turn or is_target) else Paint.PARCHMENT
	Paint.text_centered(ci, p.name, c + Vector2(0, 78), 30, name_col, "display")
	Paint.token_row(ci, c + Vector2(0, 112), int(p.tokens), int(p.target))
	# Protection: a wax seal dropped onto the mat.
	if p.protected:
		var s: float = _seal_scale.get(p.id, 1.0)
		if s > 0.02:
			var sp := c + Vector2(60, 30)
			ci.draw_arc(sp, 29.0 * s, 0.0, TAU, 28, Color(Paint.GOLD_BRIGHT, 0.30 * s), 2.0, true)
			Paint.wax_seal(ci, sp, 26.0 * s, "shield")
			if is_turn == false and state.target_pid == "":
				pass


func _draw_self(ci: CanvasItem, _pulse: float) -> void:
	var me := _self_player()
	var c := Vector2(140, 958)
	Paint.medallion(ci, c, 34.0, me.letter, me.robot, true)
	Paint.text_centered(ci, me.name, c + Vector2(0, 58), 26, Paint.GOLD_BRIGHT, "display")
	Paint.token_row(ci, c + Vector2(0, 86), int(me.tokens), int(me.target), 6.0, 3.0)
	Paint.discard_fan(ci, DISCARD_CENTER_SELF, me.discards, 70, 98)
	if me.protected:
		var s: float = _seal_scale.get(me.id, 0.0)
		if s > 0.02:
			Paint.wax_seal(ci, c + Vector2(42, 22), 22.0 * s, "shield")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var m: Vector2 = event.position
		var found := ""
		for pid in SEATS.keys():
			if m.distance_to(SEATS[pid]) < 180.0:
				found = pid
		if found != hover_seat:
			hover_seat = found
			hover_index = -1
			if _painter:
				_painter.queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var m2: Vector2 = event.position
		for pid in SEATS.keys():
			if m2.distance_to(SEATS[pid]) < 180.0:
				emit_signal("seat_clicked", pid)
				accept_event()
				return
