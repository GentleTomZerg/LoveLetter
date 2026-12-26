## THROWAWAY PROTOTYPE — Variant E: "Ledger & Salon".
## Story column + a full tabletop: no centre stage; the short verdict caption
## appears at the point of impact beside the affected seat. Prompt sits above
## the hand (point of use); turn is a pool of light only; selection mode dims
## the table and lights legal seats; Guard's rank step is chips at the target.
extends "res://prototype/proto_variant_base.gd"

const SEATS := {"priya": Vector2(800, 300), "wren": Vector2(1540, 300)}
const TABLE_X0 := 460.0
const HAND_CARD_SIZE := Vector2(210, 302)
const HAND_CENTER := Vector2(1190, 930)
const DISCARD_SELF := Vector2(790, 1000)
const LEDGER_X := 52.0
const LEDGER_W := 348.0

var _painter: Painter
var _prompt: Label
var _prompt_note: Label
var _impact: Label
var _hand_cards: Array = []
var _last_prompt: String = ""
var _last_note: String = ""
var _last_impact: String = ""
var _last_impact_pid: String = ""
var _impact_base := Vector2(690, 552)
var _last_rank_mode: bool = false

var _focus_pos: Vector2 = Vector2(800, 300)
var _focus_from: Vector2 = Vector2(800, 300)
var _focus_to: Vector2 = Vector2(800, 300)
var _focus_t: float = 1.0
var _seal_scale: Dictionary = {}
var _seal_from: Dictionary = {}
var _seal_to: Dictionary = {}
var _seal_t: Dictionary = {}


func _ready() -> void:
	use_rank_step = true


func _build() -> void:
	_painter = _make_painter(_paint, true)
	build_ledger(LEDGER_X, LEDGER_W)
	_impact = _make_label("", Vector2(690, 552), 500, 28, Paint.GOLD_BRIGHT)
	_impact.add_theme_constant_override("outline_size", 7)
	_prompt = _make_label("", Vector2(500, 688), 1900 - 500, 26, Paint.GOLD_BRIGHT)
	_prompt.add_theme_constant_override("outline_size", 7)
	_prompt_note = _make_label("", Vector2(500, 730), 1900 - 500, 20, Paint.PARCHMENT_DIM)
	_prompt_note.add_theme_constant_override("outline_size", 5)
	for p in state.players:
		_seal_scale[p.id] = 1.0 if p.protected else 0.0
	_focus_pos = _focus_anchor(state.turn)
	_build_hand()
	refresh()


func _build_hand() -> void:
	for c in _hand_cards:
		c.queue_free()
	_hand_cards.clear()
	var hand: Array = state.hand
	var n := hand.size()
	var spacing := 178.0
	var x0 := HAND_CENTER.x - (n - 1) * spacing * 0.5
	var y := 1064.0 - HAND_CARD_SIZE.y - 56.0
	var own_turn: bool = state.turn == _self_player().id
	for i in n:
		var c := _make_hand_card(i, int(hand[i]), HAND_CARD_SIZE, own_turn)
		c.position = Vector2(x0 + i * spacing - HAND_CARD_SIZE.x * 0.5, y)
		c.rotation = deg_to_rad(-2.4 + i * 4.8)
		_hand_cards.append(c)


func _focus_anchor(pid: String) -> Vector2:
	if SEATS.has(pid):
		return SEATS[pid]
	return Vector2(HAND_CENTER.x, 970)


func anchor_of(pid: String) -> Vector2:
	if SEATS.has(pid):
		return SEATS[pid] + Vector2(-130, -30)
	return Vector2(HAND_CENTER.x, 900)


func _discard_anchor(pid: String) -> Vector2:
	if SEATS.has(pid):
		return SEATS[pid] + Vector2(132, 0)
	return DISCARD_SELF


func _impact_center(pid: String) -> Vector2:
	if SEATS.has(pid):
		return Vector2(SEATS[pid].x - 250, SEATS[pid].y + 128)
	return Vector2(690, 552)


func refresh() -> void:
	refresh_ledger()
	if state.prompt_text != _last_prompt:
		_last_prompt = state.prompt_text
		_prompt.text = state.prompt_text
		_prompt.visible = state.prompt_text != ""
		_prompt.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_prompt, "modulate:a", 1.0, 0.25)
	if state.prompt_note != _last_note:
		_last_note = state.prompt_note
		_prompt_note.text = state.prompt_note
		_prompt_note.visible = state.prompt_note != ""
	var short: String = state.get("caption_short", "")
	if state.prompt_text != "" and state.prompt_kind != "play":
		short = ""
	var impact_pid: String = state.get("last_impact", "")
	if short != _last_impact or impact_pid != _last_impact_pid:
		_last_impact = short
		_last_impact_pid = impact_pid
		_impact.text = short
		_impact_base = _impact_center(impact_pid)
		_impact.position = _impact_base + Vector2(0, 10)
		_impact.modulate.a = 0.0
		var tw2 := create_tween().set_parallel(true)
		tw2.tween_property(_impact, "modulate:a", 1.0, 0.3)
		tw2.tween_property(_impact, "position", _impact_base, 0.3).set_ease(Tween.EASE_OUT)
	var rank_mode: bool = state.prompt_kind == "rank"
	if rank_mode:
		_prompt.position = Vector2(500, 426)
		_prompt_note.position = Vector2(500, 462)
	else:
		_prompt.position = Vector2(500, 688)
		_prompt_note.position = Vector2(500, 730)
	if rank_mode != _last_rank_mode:
		_last_rank_mode = rank_mode
		if rank_mode:
			var tc: Vector2 = SEATS.get(state.target_pid, Vector2(1190, 300))
			_show_rank_chips(clampf(tc.x, 880.0, 1480.0), tc.y + 190.0)
		else:
			_clear_rank_chips()
	var own_turn: bool = state.turn == _self_player().id
	var hand: Array = state.hand
	for i in _hand_cards.size():
		var c: HandCard = _hand_cards[i]
		if i < hand.size():
			c.tex = Paint.rank_tex(int(hand[i]))
			c.selected = i == state.selected
			c.glowing = own_turn and state.prompt_kind == "play"
			c.hovered = hover_index == i
			c.queue_redraw()
	if _painter:
		_painter.queue_redraw()


func _process(delta: float) -> void:
	if _focus_t < 1.0:
		_focus_t = minf(1.0, _focus_t + delta / 0.55)
		_focus_pos = _focus_from.lerp(_focus_to, smoothstep(0.0, 1.0, _focus_t))
		_painter.queue_redraw()
	var any := false
	for pid in _seal_t.keys():
		if _seal_t[pid] < 1.0:
			_seal_t[pid] = minf(1.0, _seal_t[pid] + delta / 0.42)
			var e2: float = _seal_t[pid]
			var sf: float = _seal_from[pid]
			var st: float = _seal_to[pid]
			_seal_scale[pid] = lerpf(sf, st, 1.0 - pow(1.0 - e2, 3.0)) * (1.0 + 0.25 * sin(e2 * PI) * (1.0 - e2) if st > 0.5 else 1.0)
			any = true
	if any:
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
	_focus_from = _focus_pos
	_focus_to = _focus_anchor(state.turn)
	_focus_t = 0.0
	_build_hand()
	refresh()


func _paint(ci: CanvasItem) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var pulse := 0.5 + 0.5 * sin(t * 2.2)
	ci.draw_rect(Rect2(0, 0, 440, 1080), Color(0.035, 0.014, 0.018, 0.58))
	ci.draw_line(Vector2(440, 100), Vector2(440, 980), Color(Paint.GOLD, 0.20), 1.5)
	ci.draw_line(Vector2(LEDGER_X, 96), Vector2(LEDGER_X + LEDGER_W, 96), Color(Paint.GOLD, 0.35), 1.5)
	Paint.text_left(ci, "❖", Vector2(20, 148), 20, Paint.GOLD, "hud", false)
	for p in state.players:
		if not p.self:
			_draw_seat(ci, p)
	# Deck near top of table.
	Paint.card_back(ci, Vector2(1186, 190), 106, 152, -0.03)
	Paint.card_back(ci, Vector2(1192, 196), 106, 152, 0.02)
	Paint.text_centered(ci, str(state.deck), Vector2(1192, 294), 36, Paint.GOLD_BRIGHT, "display")
	Paint.text_centered(ci, "in the deck", Vector2(1192, 318), 16, Paint.PARCHMENT_DIM, "hud")
	Paint.card_back(ci, Vector2(1344, 262), 58, 84, 0.08)
	Paint.text_centered(ci, "burned", Vector2(1344, 320), 15, Paint.PARCHMENT_DIM, "hud")
	_draw_self(ci)
	# Focus pass.
	var target_mode: bool = state.prompt_kind == "target" or state.prompt_kind == "rank"
	if target_mode:
		ci.draw_rect(Rect2(TABLE_X0, 0, 1460, 1080), Color(0.02, 0.012, 0.016, 0.34))
		var focus: String = state.target_pid
		if SEATS.has(focus):
			var fc: Vector2 = SEATS[focus]
			Paint.glow(ci, fc + Vector2(0, 18), 266, 226, Paint.GOLD_BRIGHT, 0.42 + (0.16 if hover_seat == focus else 0.0) + 0.08 * pulse)
			_draw_seat(ci, _player(focus))
	elif SEATS.has(state.turn):
		ci.draw_rect(Rect2(TABLE_X0, 0, 1460, 1080), Color(0.02, 0.012, 0.016, 0.20))
		var fc2: Vector2 = _focus_pos
		Paint.glow(ci, fc2 + Vector2(0, 18), 266, 226, Paint.GOLD_BRIGHT, 0.36 + 0.12 * pulse)
		_draw_seat(ci, _player(state.turn))
	else:
		Paint.glow(ci, Vector2(HAND_CENTER.x, 1000), 430, 130, Paint.GOLD_BRIGHT, 0.32 + 0.10 * pulse)


func _draw_seat(ci: CanvasItem, p: Dictionary) -> void:
	var c: Vector2 = SEATS[p.id]
	var is_turn: bool = state.turn == p.id
	var is_target: bool = state.target_pid == p.id and (state.prompt_kind == "target" or state.prompt_kind == "rank")
	Paint.discard_fan(ci, c + Vector2(132, 0), p.discards, 82, 114)
	if p.out:
		Paint.medallion(ci, c, 48.0, p.letter, p.robot, p.self)
		Paint.glow(ci, c, 98, 98, Color("#120608"), 0.85)
		Paint.text_centered(ci, p.name, c + Vector2(0, 80), 29, Paint.PARCHMENT_DIM, "display")
		Paint.token_row(ci, c + Vector2(0, 114), int(p.tokens), int(p.target))
		if p.has("revealed"):
			Paint.card_face(ci, int(p.revealed), c + Vector2(0, 0), 82, 114, 0.04)
			Paint.glow(ci, c + Vector2(0, 0), 82, 110, Color("#120608"), 0.45)
		return
	Paint.back_fan(ci, c + Vector2(-132, -28), int(p.hand_count), 58, 84, 0.14, 10)
	Paint.medallion(ci, c, 48.0, p.letter, p.robot, p.self)
	if p.protected:
		var s: float = _seal_scale.get(p.id, 1.0)
		if s > 0.02:
			Paint.veil_arc(ci, c, 48.0, 0.85 * s)
			Paint.wax_seal(ci, c + Vector2(48, 30), 24.0 * s, "shield")
	var name_col := Paint.GOLD_BRIGHT if (is_turn or is_target) else Paint.PARCHMENT
	Paint.text_centered(ci, p.name, c + Vector2(0, 82), 30, name_col, "display")
	Paint.token_row(ci, c + Vector2(0, 116), int(p.tokens), int(p.target))


func _draw_self(ci: CanvasItem) -> void:
	var me := _self_player()
	var c := Vector2(610, 978)
	Paint.medallion(ci, c, 32.0, me.letter, me.robot, true)
	Paint.text_centered(ci, me.name, c + Vector2(0, 54), 24, Paint.GOLD_BRIGHT, "display")
	Paint.token_row(ci, c + Vector2(0, 80), int(me.tokens), int(me.target), 5.5, 3.0)
	Paint.discard_fan(ci, DISCARD_SELF, me.discards, 62, 88)
	if me.protected:
		var s: float = _seal_scale.get(me.id, 0.0)
		if s > 0.02:
			Paint.veil_arc(ci, c, 32.0, 0.8 * s)
			Paint.wax_seal(ci, c + Vector2(36, 22), 18.0 * s, "shield")


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var m: Vector2 = event.position
		var found := ""
		for pid in SEATS.keys():
			if m.distance_to(SEATS[pid]) < 170.0:
				found = pid
		if found != hover_seat:
			hover_seat = found
			hover_index = -1
			if _painter:
				_painter.queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var m2: Vector2 = event.position
		for pid in SEATS.keys():
			if m2.distance_to(SEATS[pid]) < 170.0:
				emit_signal("seat_clicked", pid)
				accept_event()
				return
