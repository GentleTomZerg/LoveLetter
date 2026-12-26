## THROWAWAY PROTOTYPE — Variant C: "Spotlight Stage".
## Card-first theatrical tableau: the played card takes the centre stage with
## subtitle narration; opponents are a compact top strip; the hand is huge.
extends "res://prototype/proto_variant_base.gd"

const SEATS := {"priya": Vector2(400, 160), "wren": Vector2(1520, 160)}
const HAND_CARD_SIZE := Vector2(220, 316)
const HAND_CENTER := Vector2(960, 930)
const DISCARD_SELF := Vector2(330, 990)

var _painter: Painter
var _caption: Label
var _prompt: Label
var _subprompt: Label
var _hand_cards: Array = []
var _last_caption: String = ""
var _last_prompt: String = ""
var _last_sub: String = ""

var turn_pos: Vector2 = Vector2(400, 160)
var _turn_from := Vector2.ZERO
var _turn_to := Vector2.ZERO
var _turn_t: float = 1.0
var _seal_scale: Dictionary = {}
var _seal_from: Dictionary = {}
var _seal_to: Dictionary = {}
var _seal_t: Dictionary = {}
var _stage_t: float = 1.0


func _build() -> void:
	_painter = _make_painter(_paint, true)
	_caption = _make_label(state.caption, Vector2(330, 604), 1260, 30, Paint.PARCHMENT)
	_caption.add_theme_constant_override("outline_size", 8)
	_prompt = _make_label("", Vector2(330, 664), 1260, 30, Paint.GOLD_BRIGHT)
	_prompt.add_theme_constant_override("outline_size", 7)
	_subprompt = _make_label("", Vector2(360, 712), 1200, 22, Paint.PARCHMENT_DIM)
	_subprompt.add_theme_constant_override("outline_size", 5)
	var b_log := _make_flat_button("Chronicle", Vector2(1748, 30), 21)
	b_log.pressed.connect(func(): emit_signal("overlay_requested", "log"))
	var b_chat := _make_flat_button("Chat", Vector2(1880 - 44, 30), 21)
	b_chat.visible = false
	for p in state.players:
		_seal_scale[p.id] = 1.0 if p.protected else 0.0
	turn_pos = _turn_anchor(state.turn)
	_build_hand()
	refresh()


func _build_hand() -> void:
	for c in _hand_cards:
		c.queue_free()
	_hand_cards.clear()
	var hand: Array = state.hand
	var n := hand.size()
	var spacing := 186.0
	var x0 := HAND_CENTER.x - (n - 1) * spacing * 0.5
	var y := 1064.0 - HAND_CARD_SIZE.y - 56.0
	var own_turn: bool = state.turn == _self_player().id
	for i in n:
		var c := _make_hand_card(i, int(hand[i]), HAND_CARD_SIZE, own_turn)
		c.position = Vector2(x0 + i * spacing - HAND_CARD_SIZE.x * 0.5, y)
		c.rotation = deg_to_rad(-2.5 + i * 5.0)
		_hand_cards.append(c)


func _turn_anchor(pid: String) -> Vector2:
	if SEATS.has(pid):
		return SEATS[pid]
	return Vector2(HAND_CENTER.x, 800)


func anchor_of(pid: String) -> Vector2:
	if SEATS.has(pid):
		return SEATS[pid] + Vector2(120, -10)
	return Vector2(HAND_CENTER.x, 880)


func _discard_anchor(pid: String) -> Vector2:
	if SEATS.has(pid):
		return SEATS[pid] + Vector2(0, 122)
	return DISCARD_SELF


func refresh() -> void:
	if state.caption != _last_caption:
		_last_caption = state.caption
		_caption.text = state.caption
		_caption.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_caption, "modulate:a", 1.0, 0.35)
	if state.prompt_text != _last_prompt:
		_last_prompt = state.prompt_text
		_prompt.text = state.prompt_text
		_prompt.modulate.a = 0.0
		var tw2 := create_tween()
		tw2.tween_property(_prompt, "modulate:a", 1.0, 0.3)
	if state.prompt_note != _last_sub:
		_last_sub = state.prompt_note
		_subprompt.text = state.prompt_note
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
		turn_pos = _turn_from.lerp(_turn_to, smoothstep(0.0, 1.0, _turn_t))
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
	_fly_card(int(ev.card), anchor_of(ev.actor), _discard_anchor(ev.actor), 100, 144, 130.0)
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
	_turn_from = turn_pos
	_turn_to = _turn_anchor(state.turn)
	_turn_t = 0.0
	_stage_t = 0.0
	_build_hand()
	refresh()


func _paint(ci: CanvasItem) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var pulse := 0.5 + 0.5 * sin(t * 2.2)
	_stage_t = minf(1.0, _stage_t + 0.033)
	# Active seat light.
	if SEATS.has(state.turn):
		Paint.glow(ci, turn_pos, 196, 148, Paint.GOLD_BRIGHT, 0.36 + 0.12 * pulse)
		Paint.turn_aura(ci, turn_pos + Vector2(0, 10), 172, 118, pulse)
	elif state.turn == _self_player().id:
		Paint.glow(ci, Vector2(HAND_CENTER.x, 980), 436, 128, Paint.GOLD_BRIGHT, 0.34 + 0.12 * pulse)
	# Valid target glow.
	for p in state.players:
		if p.self:
			continue
		if state.target_pid == p.id:
			var c: Vector2 = SEATS[p.id]
			var intensity := 0.55 + (0.25 if hover_seat == p.id else 0.0)
			Paint.glow(ci, c + Vector2(10, 10), 220, 170, Paint.GOLD_BRIGHT, intensity)
	# Opponent strip.
	for p in state.players:
		if p.self:
			continue
		_draw_strip_seat(ci, p)
	# Center stage: the last played card, if any.
	var lp = state.last_played
	if lp != null:
		var actor: Dictionary = _player(lp.actor)
		var card_c := Vector2(960, 396)
		var pop: float = 1.0 - pow(1.0 - _stage_t, 3.0)
		Paint.glow(ci, card_c, 300, 260, Color(Paint.GOLD_BRIGHT), 0.30 + 0.08 * pulse)
		Paint.text_centered(ci, "%s PLAYS" % String(actor.name).to_upper(), card_c + Vector2(0, -206), 22, Paint.GOLD_DIM, "hud")
		Paint.card_face(ci, int(lp.card), card_c + Vector2(0, (1.0 - pop) * 16.0), 226, 326)
	else:
		# Deck sits centre stage until a card is played.
		Paint.card_back(ci, Vector2(956, 408), 160, 230, -0.04)
		Paint.card_back(ci, Vector2(960, 400), 160, 230, 0.0)
		# Burned card tucked beside.
		Paint.card_back(ci, Vector2(1150, 470), 70, 100, 0.08)
		Paint.text_centered(ci, "burned", Vector2(1150, 538), 17, Paint.PARCHMENT_DIM, "hud")
	# Deck + count bottom right.
	Paint.card_back(ci, Vector2(1712, 906), 92, 132, 0.04)
	Paint.text_centered(ci, str(state.deck), Vector2(1712, 986), 34, Paint.GOLD_BRIGHT, "display")
	Paint.text_centered(ci, "in the deck", Vector2(1712, 1012), 16, Paint.PARCHMENT_DIM, "hud")
	# Own seat bottom left.
	_draw_self(ci)


func _draw_strip_seat(ci: CanvasItem, p: Dictionary) -> void:
	var c: Vector2 = SEATS[p.id]
	var is_turn: bool = state.turn == p.id
	var is_target: bool = state.target_pid == p.id
	# Tiny discard row under.
	Paint.discard_row(ci, c + Vector2(0, 118), p.discards, 54, 76, 0.6)
	# Hand count as a mini back fan tucked right.
	Paint.back_fan(ci, c + Vector2(-108, -4), int(p.hand_count), 46, 66, 0.12, 7)
	Paint.medallion(ci, c, 44.0, p.letter, p.robot, p.self)
	if p.protected:
		var s: float = _seal_scale.get(p.id, 1.0)
		if s > 0.02:
			Paint.veil_arc(ci, c, 44.0, 0.85 * s)
			Paint.wax_seal(ci, c + Vector2(46, 28), 22.0 * s, "shield")
	# Name + tokens to the right of the medallion.
	var col := Paint.GOLD_BRIGHT if (is_turn or is_target) else Paint.PARCHMENT
	Paint.text_left(ci, p.name, c + Vector2(58, 4), 30, col, "display", true)
	Paint.token_row(ci, c + Vector2(96, 34), int(p.tokens), int(p.target), 6.5, 3.5)
	if is_target and not p.protected:
		Paint.ellipse_wire(ci, c, 84, 84, Color(Paint.GOLD_BRIGHT, 0.65 + 0.2 * sin(Time.get_ticks_msec() / 240.0)), 2.5)


func _draw_self(ci: CanvasItem) -> void:
	var me := _self_player()
	var c := Vector2(120, 960)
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
			if m.distance_to(SEATS[pid]) < 150.0:
				found = pid
		if found != hover_seat:
			hover_seat = found
			hover_index = -1
			if _painter:
				_painter.queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var m2: Vector2 = event.position
		for pid in SEATS.keys():
			if m2.distance_to(SEATS[pid]) < 150.0:
				emit_signal("seat_clicked", pid)
				accept_event()
				return
