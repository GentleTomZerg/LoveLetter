## THROWAWAY PROTOTYPE — Variant F: "Candlelit Parlour".
## No ledger column, no stage card: the whole screen is the felt table. The
## story becomes a quiet ribbon of the last few lines at the foot of the table;
## a short verdict sits at centre for the current moment. Turn is a pool of
## candle light only; selection dims the table and lights legal seats; Guard's
## rank step is chips by the target seat.
extends "res://prototype/proto_variant_base.gd"

const SEATS := {"priya": Vector2(300, 290), "wren": Vector2(1620, 290)}
const SEAT_R := 46.0
const HAND_CARD_SIZE := Vector2(220, 316)
const HAND_CENTER := Vector2(960, 930)
const DISCARD_SELF := Vector2(345, 992)
const STORY_X := 1310.0
const STORY_W := 550.0

var _painter: Painter
var _caption: Label
var _prompt: Label
var _prompt_note: Label
var _story_newest: Label
var _story_old: Array = []
var _hand_cards: Array = []
var _last_caption: String = ""
var _last_prompt: String = ""
var _last_note: String = ""
var _last_story: String = ""
var _last_rank_mode: bool = false

var _focus_pos: Vector2 = Vector2(300, 290)
var _focus_from: Vector2 = Vector2(300, 290)
var _focus_to: Vector2 = Vector2(300, 290)
var _focus_t: float = 1.0
var _seal_scale: Dictionary = {}
var _seal_from: Dictionary = {}
var _seal_to: Dictionary = {}
var _seal_t: Dictionary = {}


func _ready() -> void:
	use_rank_step = true


func _build() -> void:
	_painter = _make_painter(_paint, true)
	_caption = _make_label("", Vector2(300, 556), 1320, 30, Paint.PARCHMENT)
	_caption.add_theme_constant_override("outline_size", 8)
	_prompt = _make_label("", Vector2(300, 630), 1320, 27, Paint.GOLD_BRIGHT)
	_prompt.add_theme_constant_override("outline_size", 7)
	_prompt_note = _make_label("", Vector2(360, 674), 1200, 20, Paint.PARCHMENT_DIM)
	_prompt_note.add_theme_constant_override("outline_size", 5)
	# Story ribbon at the foot of the table (right side, clear of hand/self).
	_story_newest = _make_label("", Vector2(STORY_X, 878), STORY_W, 21, Paint.PARCHMENT, "hud", HORIZONTAL_ALIGNMENT_LEFT)
	_story_newest.add_theme_constant_override("outline_size", 5)
	for i in 3:
		var l := _make_label("", Vector2(STORY_X, 948 + i * 40), STORY_W, 15, Color(Paint.PARCHMENT_DIM, 0.78 - i * 0.18), "hud", HORIZONTAL_ALIGNMENT_LEFT, true)
		l.add_theme_constant_override("outline_size", 4)
		_story_old.append(l)
	var b_log := _make_flat_button("Chronicle", Vector2(1640, 30), 21)
	b_log.pressed.connect(func(): emit_signal("overlay_requested", "log"))
	var b_chat := _make_flat_button("Chat", Vector2(1768, 30), 21)
	b_chat.pressed.connect(func(): emit_signal("overlay_requested", "chat"))
	var b_leave := _make_flat_button("Leave", Vector2(1846, 30), 21)
	b_leave.pressed.connect(func(): emit_signal("overlay_requested", "leave"))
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
	var spacing := 184.0
	var x0 := HAND_CENTER.x - (n - 1) * spacing * 0.5
	var y := 1064.0 - HAND_CARD_SIZE.y - 56.0
	var own_turn: bool = state.turn == _self_player().id
	for i in n:
		var c := _make_hand_card(i, int(hand[i]), HAND_CARD_SIZE, own_turn)
		c.position = Vector2(x0 + i * spacing - HAND_CARD_SIZE.x * 0.5, y)
		c.rotation = deg_to_rad(-2.5 + i * 5.0)
		_hand_cards.append(c)


func _focus_anchor(pid: String) -> Vector2:
	if SEATS.has(pid):
		return SEATS[pid]
	return Vector2(HAND_CENTER.x, 970)


func anchor_of(pid: String) -> Vector2:
	if SEATS.has(pid):
		return SEATS[pid] + Vector2(-130, -26)
	return Vector2(HAND_CENTER.x, 890)


func _discard_anchor(pid: String) -> Vector2:
	if SEATS.has(pid):
		return SEATS[pid] + Vector2(132, 0)
	return DISCARD_SELF


func refresh() -> void:
	var prompt_active: bool = state.prompt_text != ""
	var short: String = "" if prompt_active else state.get("caption_short", state.caption)
	if short != _last_caption:
		_last_caption = short
		_caption.text = short
		_caption.visible = short != ""
		_caption.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_caption, "modulate:a", 1.0, 0.3)
	if state.prompt_text != _last_prompt:
		_last_prompt = state.prompt_text
		_prompt.text = state.prompt_text
		_prompt.visible = state.prompt_text != ""
		_prompt.modulate.a = 0.0
		var tw2 := create_tween()
		tw2.tween_property(_prompt, "modulate:a", 1.0, 0.25)
	if state.prompt_note != _last_note:
		_last_note = state.prompt_note
		_prompt_note.text = state.prompt_note
		_prompt_note.visible = state.prompt_note != ""
	if state.caption != _last_story:
		_last_story = state.caption
		_story_newest.text = state.caption
		_story_newest.modulate.a = 0.0
		var tw3 := create_tween()
		tw3.tween_property(_story_newest, "modulate:a", 1.0, 0.35)
	var chron: Array = state.chronicle
	for i in _story_old.size():
		var l: Label = _story_old[i]
		var idx := chron.size() - 1 - i
		l.text = str(chron[idx]) if idx >= 0 else ""
	var rank_mode: bool = state.prompt_kind == "rank"
	if rank_mode:
		_prompt.position = Vector2(300, 556)
		_prompt_note.position = Vector2(360, 600)
	else:
		_prompt.position = Vector2(300, 630)
		_prompt_note.position = Vector2(360, 674)
	if rank_mode != _last_rank_mode:
		_last_rank_mode = rank_mode
		if rank_mode:
			var tc: Vector2 = SEATS.get(state.target_pid, Vector2(960, 290))
			_show_rank_chips(clampf(tc.x, 430.0, 1500.0), tc.y + 176.0)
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
	_fly_card(int(ev.card), anchor_of(ev.actor), _discard_anchor(ev.actor), 98, 142)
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
	Paint.text_left(ci, "ROOM KESTREL", Vector2(56, 58), 20, Paint.GOLD_DIM, "hud")
	Paint.text_left(ci, "ROUND 3", Vector2(238, 58), 20, Paint.GOLD_DIM, "hud")
	Paint.text_left(ci, "DECK %d" % int(state.deck), Vector2(356, 58), 20, Paint.GOLD_DIM, "hud")
	for p in state.players:
		if not p.self:
			_draw_seat(ci, p)
	# Deck at the top centre of the table.
	Paint.card_back(ci, Vector2(954, 250), 112, 162, -0.05)
	Paint.card_back(ci, Vector2(960, 244), 112, 162, 0.0)
	Paint.text_centered(ci, str(state.deck), Vector2(960, 356), 38, Paint.GOLD_BRIGHT, "display")
	Paint.text_centered(ci, "in the deck", Vector2(960, 386), 18, Paint.PARCHMENT_DIM, "hud")
	Paint.card_back(ci, Vector2(1124, 338), 62, 90, 0.08)
	Paint.text_centered(ci, "burned", Vector2(1124, 398), 17, Paint.PARCHMENT_DIM, "hud")
	_draw_self(ci)
	# Focus pass.
	var target_mode: bool = state.prompt_kind == "target" or state.prompt_kind == "rank"
	if target_mode:
		ci.draw_rect(Rect2(0, 0, 1920, 1080), Color(0.02, 0.012, 0.016, 0.34))
		var focus: String = state.target_pid
		if SEATS.has(focus):
			var fc: Vector2 = SEATS[focus]
			Paint.glow(ci, fc + Vector2(0, 18), 256, 220, Paint.GOLD_BRIGHT, 0.42 + (0.16 if hover_seat == focus else 0.0) + 0.08 * pulse)
			_draw_seat(ci, _player(focus))
	elif SEATS.has(state.turn):
		ci.draw_rect(Rect2(0, 0, 1920, 1080), Color(0.02, 0.012, 0.016, 0.22))
		var fc2: Vector2 = _focus_pos
		Paint.glow(ci, fc2 + Vector2(0, 18), 256, 220, Paint.GOLD_BRIGHT, 0.36 + 0.12 * pulse)
		_draw_seat(ci, _player(state.turn))
	else:
		Paint.glow(ci, Vector2(HAND_CENTER.x, 1000), 440, 130, Paint.GOLD_BRIGHT, 0.32 + 0.10 * pulse)


func _draw_seat(ci: CanvasItem, p: Dictionary) -> void:
	var c: Vector2 = SEATS[p.id]
	var is_turn: bool = state.turn == p.id
	var is_target: bool = state.target_pid == p.id and (state.prompt_kind == "target" or state.prompt_kind == "rank")
	Paint.discard_fan(ci, c + Vector2(132, 0), p.discards, 82, 114)
	if p.out:
		Paint.medallion(ci, c, SEAT_R, p.letter, p.robot, p.self)
		Paint.glow(ci, c, 96, 96, Color("#120608"), 0.85)
		Paint.text_centered(ci, p.name, c + Vector2(0, 78), 30, Paint.PARCHMENT_DIM, "display")
		Paint.token_row(ci, c + Vector2(0, 112), int(p.tokens), int(p.target))
		if p.has("revealed"):
			Paint.card_face(ci, int(p.revealed), c, 82, 114, 0.04)
			Paint.glow(ci, c, 82, 110, Color("#120608"), 0.45)
		return
	Paint.back_fan(ci, c + Vector2(-132, -28), int(p.hand_count), 58, 84, 0.14, 10)
	Paint.medallion(ci, c, SEAT_R, p.letter, p.robot, p.self)
	if p.protected:
		var s: float = _seal_scale.get(p.id, 1.0)
		if s > 0.02:
			Paint.veil_arc(ci, c, SEAT_R, 0.85 * s)
			Paint.wax_seal(ci, c + Vector2(48, 29), 23.0 * s, "shield")
	var name_col := Paint.GOLD_BRIGHT if (is_turn or is_target) else Paint.PARCHMENT
	Paint.text_centered(ci, p.name, c + Vector2(0, 78), 30, name_col, "display")
	Paint.token_row(ci, c + Vector2(0, 112), int(p.tokens), int(p.target))


func _draw_self(ci: CanvasItem) -> void:
	var me := _self_player()
	var c := Vector2(140, 958)
	Paint.medallion(ci, c, 34.0, me.letter, me.robot, true)
	Paint.text_centered(ci, me.name, c + Vector2(0, 58), 26, Paint.GOLD_BRIGHT, "display")
	Paint.token_row(ci, c + Vector2(0, 86), int(me.tokens), int(me.target), 6.0, 3.0)
	Paint.discard_fan(ci, DISCARD_SELF, me.discards, 70, 98)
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
