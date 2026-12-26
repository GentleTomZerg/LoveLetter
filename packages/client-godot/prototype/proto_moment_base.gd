## THROWAWAY PROTOTYPE — shared base for the card-moment / choice prototypes
## (Variants G, H, I). Uses the chosen "Candlelit Parlour" (F) table as the
## base: whole-felt table, light-only turn cue, dim-table targeting, story
## ribbon at the foot of the table. Adds the missing card moments (Priest peek,
## Baron compare, Prince discard+draw, King trade, Guard hit/miss) and leaves
## the Guard's "name a card" choice to the subclasses.
extends "res://prototype/proto_variant_base.gd"

const SEATS := {"priya": Vector2(300, 290), "wren": Vector2(1600, 340)}
const SEAT_R := 46.0
const HAND_CARD_SIZE := Vector2(220, 316)
const HAND_CENTER := Vector2(960, 930)
const DISCARD_SELF := Vector2(345, 992)
const STORY_X := 1310.0
const STORY_W := 550.0
const TOM_CARD_ANCHOR := Vector2(868, 890)
const WREN_HAND_ANCHOR := Vector2(1468, 312)


class CardActor extends Control:
	var rank: int = 1
	var face_up: bool = true
	var card_size: Vector2 = Vector2(180, 258)
	var glow_amount: float = 0.0
	var dim_amount: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		pivot_offset = Vector2.ZERO
		z_index = 30
		set_process(true)

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var w := card_size.x
		var h := card_size.y
		if glow_amount > 0.01:
			Paint.glow(self, Vector2.ZERO, w * 1.25, h * 1.05, Color(Paint.GOLD_BRIGHT, 0.7), glow_amount)
		draw_rect(Rect2(-w * 0.5 + 6, -h * 0.5 + 12, w, h), Color(0, 0, 0, 0.38))
		var tex: Texture2D = Paint.rank_tex(rank) if face_up else Paint.back_tex()
		draw_texture_rect(tex, Rect2(-w * 0.5, -h * 0.5, w, h), false)
		if dim_amount > 0.01:
			draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), Color(0.02, 0.01, 0.015, dim_amount))


class ChoiceCard extends Control:
	signal picked(rank: int)
	var rank: int = 2
	var card_size: Vector2 = Vector2(144, 206)
	var base_pos: Vector2 = Vector2.ZERO
	var base_rot: float = 0.0
	var base_z: int = 0
	var lift_dir: Vector2 = Vector2.UP
	var lift_dist: float = 22.0
	var hover_scale: float = 1.08
	var face_down_on_idle: bool = false
	var hovered: bool = false
	var _t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		size = card_size
		pivot_offset = card_size * 0.5
		position = base_pos - card_size * 0.5
		rotation = base_rot
		z_index = base_z
		mouse_entered.connect(func(): hovered = true)
		mouse_exited.connect(func(): hovered = false)
		set_process(true)

	func _process(delta: float) -> void:
		var want: float = 1.0 if hovered else 0.0
		var prev := _t
		_t = move_toward(_t, want, delta * 8.0)
		z_index = base_z + (10 if hovered else 0)
		if _t != prev or hovered:
			queue_redraw()

	func _draw() -> void:
		var e: float = _t * _t * (3.0 - 2.0 * _t)
		var c := card_size * 0.5 + lift_dir * (lift_dist * e)
		var sc := lerpf(1.0, hover_scale, e)
		if e > 0.01 and not face_down_on_idle:
			draw_set_transform(c, 0.0, Vector2(sc, sc))
			Paint.glow(self, Vector2.ZERO, card_size.x * 0.95, card_size.y * 0.82, Paint.GOLD_BRIGHT, 0.55 * e)
			draw_rect(Rect2(-card_size.x * 0.5 + 5, -card_size.y * 0.5 + 10, card_size.x, card_size.y), Color(0, 0, 0, 0.35))
			draw_texture_rect(Paint.rank_tex(rank), Rect2(-card_size.x * 0.5, -card_size.y * 0.5, card_size.x, card_size.y), false)
		else:
			var show_face := true
			var wscale := 1.0
			if face_down_on_idle:
				show_face = _t > 0.5
				wscale = clampf(absf(_t - 0.5) * 2.0, 0.12, 1.0)
			draw_set_transform(c, 0.0, Vector2(sc * wscale, sc))
			if e > 0.01:
				Paint.glow(self, Vector2.ZERO, card_size.x * 0.95, card_size.y * 0.82, Paint.GOLD_BRIGHT, 0.45 * e)
			draw_rect(Rect2(-card_size.x * 0.5 + 5, -card_size.y * 0.5 + 10, card_size.x, card_size.y), Color(0, 0, 0, 0.35))
			var tex: Texture2D = Paint.rank_tex(rank) if show_face else Paint.back_tex()
			draw_texture_rect(tex, Rect2(-card_size.x * 0.5, -card_size.y * 0.5, card_size.x, card_size.y), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			emit_signal("picked", rank)
			accept_event()


var _painter: Painter
var _caption: Label
var _prompt: Label
var _prompt_note: Label
var _story_newest: Label
var _story_old: Array = []
var _hand_cards: Array = []
var _choice_cards: Array = []
var _last_caption: String = ""
var _last_prompt: String = ""
var _last_note: String = ""
var _last_story: String = ""

var _seal_scale: Dictionary = {}
var _seal_from: Dictionary = {}
var _seal_to: Dictionary = {}
var _seal_t: Dictionary = {}
var choice_hint: String = ""


func _build() -> void:
	_painter = _make_painter(_paint, true)
	_caption = _make_label("", Vector2(300, 556), 1320, 30, Paint.PARCHMENT)
	_caption.add_theme_constant_override("outline_size", 8)
	_prompt = _make_label("", Vector2(300, 630), 1320, 27, Paint.GOLD_BRIGHT)
	_prompt.add_theme_constant_override("outline_size", 7)
	_prompt_note = _make_label("", Vector2(360, 674), 1200, 20, Paint.PARCHMENT_DIM)
	_prompt_note.add_theme_constant_override("outline_size", 5)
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
	for i in n:
		var c := _make_hand_card(i, int(hand[i]), HAND_CARD_SIZE, false)
		c.position = Vector2(x0 + i * spacing - HAND_CARD_SIZE.x * 0.5, y)
		c.rotation = deg_to_rad(-2.5 + i * 5.0)
		c.selected = i == state.selected
		_hand_cards.append(c)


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
	_layout_prompt()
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
	# Guard choice UI.
	var want_choice: bool = state.prompt_kind == "guard_choice"
	if want_choice and _choice_cards.is_empty():
		_build_choice_cards()
	elif not want_choice and not _choice_cards.is_empty():
		_clear_choice_cards()
	var hand: Array = state.hand
	for i in _hand_cards.size():
		var c: HandCard = _hand_cards[i]
		if i < hand.size():
			c.tex = Paint.rank_tex(int(hand[i]))
			c.selected = i == state.selected
			c.hovered = hover_index == i
			c.queue_redraw()
	if _painter:
		_painter.queue_redraw()


func _layout_prompt() -> void:
	if state.prompt_kind == "guard_choice":
		_layout_choice_prompt()
	else:
		_prompt.position = Vector2(300, 630)
		_prompt_note.position = Vector2(360, 674)


func _layout_choice_prompt() -> void:
	_prompt.position = Vector2(300, 430)
	_prompt_note.position = Vector2(360, 472)


func _build_choice_cards() -> void:
	pass


func _clear_choice_cards() -> void:
	for c in _choice_cards:
		c.queue_free()
	_choice_cards.clear()


func _add_choice_card(rank: int, base_pos: Vector2, rot: float, size: Vector2, z: int, lift_dir: Vector2, lift_dist: float, hover_scale: float, face_down: bool = false) -> ChoiceCard:
	var c := ChoiceCard.new()
	c.rank = rank
	c.card_size = size
	c.base_pos = base_pos
	c.base_rot = rot
	c.base_z = z
	c.lift_dir = lift_dir
	c.lift_dist = lift_dist
	c.hover_scale = hover_scale
	c.face_down_on_idle = face_down
	c.picked.connect(func(r: int): emit_signal("rank_chosen", r))
	add_child(c)
	_choice_cards.append(c)
	return c


func _process(delta: float) -> void:
	var any := false
	for pid in _seal_t.keys():
		if _seal_t[pid] < 1.0:
			_seal_t[pid] = minf(1.0, _seal_t[pid] + delta / 0.42)
			var e2: float = _seal_t[pid]
			var sf: float = _seal_from[pid]
			var st: float = _seal_to[pid]
			_seal_scale[pid] = lerpf(sf, st, 1.0 - pow(1.0 - e2, 3.0))
			any = true
	if any and _painter:
		_painter.queue_redraw()


func _paint(ci: CanvasItem) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var pulse := 0.5 + 0.5 * sin(t * 2.2)
	Paint.text_left(ci, "ROOM KESTREL", Vector2(56, 58), 20, Paint.GOLD_DIM, "hud")
	Paint.text_left(ci, "ROUND 3", Vector2(238, 58), 20, Paint.GOLD_DIM, "hud")
	Paint.text_left(ci, "DECK %d" % int(state.deck), Vector2(356, 58), 20, Paint.GOLD_DIM, "hud")
	for p in state.players:
		if not p.self:
			_draw_seat(ci, p)
	Paint.card_back(ci, Vector2(616, 240), 100, 144, -0.05)
	Paint.card_back(ci, Vector2(622, 234), 100, 144, 0.0)
	Paint.text_centered(ci, str(state.deck), Vector2(622, 332), 34, Paint.GOLD_BRIGHT, "display")
	Paint.text_centered(ci, "in the deck", Vector2(622, 358), 16, Paint.PARCHMENT_DIM, "hud")
	Paint.card_back(ci, Vector2(744, 304), 56, 80, 0.08)
	Paint.text_centered(ci, "burned", Vector2(744, 356), 15, Paint.PARCHMENT_DIM, "hud")
	_draw_self(ci)
	var me := _self_player()
	var target_mode: bool = state.prompt_kind == "target" or state.prompt_kind == "guard_choice"
	if target_mode:
		ci.draw_rect(Rect2(0, 0, 1920, 1080), Color(0.02, 0.012, 0.016, 0.30))
		var focus: String = state.target_pid
		if SEATS.has(focus):
			var fc: Vector2 = SEATS[focus]
			Paint.glow(ci, fc + Vector2(0, 18), 256, 220, Paint.GOLD_BRIGHT, 0.42 + (0.16 if hover_seat == focus else 0.0) + 0.08 * pulse)
			_draw_seat(ci, _player(focus))
	elif SEATS.has(state.turn):
		ci.draw_rect(Rect2(0, 0, 1920, 1080), Color(0.02, 0.012, 0.016, 0.22))
		var fc2: Vector2 = SEATS[state.turn]
		Paint.glow(ci, fc2 + Vector2(0, 18), 256, 220, Paint.GOLD_BRIGHT, 0.36 + 0.12 * pulse)
		_draw_seat(ci, _player(state.turn))
	elif not me.out:
		Paint.glow(ci, Vector2(HAND_CENTER.x, 1000), 440, 130, Paint.GOLD_BRIGHT, 0.32 + 0.10 * pulse)


func _draw_seat(ci: CanvasItem, p: Dictionary) -> void:
	var c: Vector2 = SEATS[p.id]
	var is_turn: bool = state.turn == p.id
	var is_target: bool = state.target_pid == p.id and (state.prompt_kind == "target" or state.prompt_kind == "guard_choice")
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
	var dim: bool = bool(me.out)
	Paint.text_centered(ci, me.name, c + Vector2(0, 58), 26, Paint.PARCHMENT_DIM if dim else Paint.GOLD_BRIGHT, "display")
	Paint.token_row(ci, c + Vector2(0, 86), int(me.tokens), int(me.target), 6.0, 3.0)
	if dim:
		Paint.glow(ci, c, 74, 74, Color("#120608"), 0.85)
		Paint.text_left(ci, "OUT", Vector2(c.x + 48, c.y + 8), 18, Paint.PARCHMENT_DIM, "hud", true)
		if me.has("revealed"):
			Paint.card_face(ci, int(me.revealed), Vector2(520, 990), 74, 104, 0.04)
	else:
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


## ---- Card moment helpers -------------------------------------------------

func _set_texts(full: String, short: String, impact: String) -> void:
	state.caption = full
	state.caption_short = short
	state.last_impact = impact


func _spawn_actor(rank: int, at: Vector2, face_up: bool, w: float, h: float) -> CardActor:
	var a := CardActor.new()
	a.rank = rank
	a.face_up = face_up
	a.card_size = Vector2(w, h)
	a.position = at
	add_child(a)
	return a


func _fly_actor(actor: CardActor, to: Vector2, dur: float, lift: float = 0.0) -> void:
	var t := actor.create_tween()
	if lift != 0.0:
		var mid: Vector2 = actor.position.lerp(to, 0.5) + Vector2(0, -lift)
		t.tween_property(actor, "position", mid, dur * 0.5).set_ease(Tween.EASE_OUT)
		t.tween_property(actor, "position", to, dur * 0.5).set_ease(Tween.EASE_IN)
	else:
		t.tween_property(actor, "position", to, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _flip_actor(actor: CardActor, delay: float = 0.0) -> void:
	var t := actor.create_tween()
	if delay > 0.0:
		t.tween_interval(delay)
	t.tween_property(actor, "scale:x", 0.06, 0.13)
	t.tween_callback(func(): actor.face_up = not actor.face_up)
	t.tween_property(actor, "scale:x", 1.0, 0.14)


func _dismiss_hand() -> void:
	state.selected = -1
	_build_hand()


## Plays the scenario card's resolution animation (everything except Guard's
## rank choice, which the subclass forwards to resolve_guard).
func play_scenario() -> void:
	match str(state.scenario):
		"priest":
			_moment_priest()
		"baron":
			_moment_baron()
		"prince":
			_moment_prince()
		"king":
			_moment_king()


func _moment_priest() -> void:
	var card: int = int(state.scenario_card)
	_fly_card(card, TOM_CARD_ANCHOR, DISCARD_SELF, 90, 126)
	state.hand.erase(card)
	state.selected = -1
	_dismiss_hand()
	var me := _self_player()
	me.discards.append(card)
	me.hand_count = state.hand.size()
	state.deck = maxi(0, int(state.deck) - 1)
	_set_texts("Tom plays the Priest on Wren — only Tom sees her hand.", "Priest — Tom looks at Wren's hand", "wren")
	refresh()
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_callback(func():
		var actor := _spawn_actor(4, WREN_HAND_ANCHOR, false, 180, 258)
		_fly_actor(actor, Vector2(960, 420), 0.55, 60.0)
		var seq := create_tween()
		seq.tween_interval(0.58)
		seq.tween_callback(func():
			_flip_actor(actor)
			actor.glow_amount = 0.85
			_set_texts("Tom plays the Priest on Wren — he sees the Handmaid.", "Priest — Wren holds the Handmaid", "tom")
			refresh())
		seq.tween_interval(1.9)
		seq.tween_callback(func():
			_flip_actor(actor)
			actor.glow_amount = 0.0
			_fly_actor(actor, WREN_HAND_ANCHOR, 0.5)
			state.turn = "wren"
			refresh())
		seq.tween_interval(0.55)
		seq.tween_callback(func(): actor.queue_free()))


func _moment_baron() -> void:
	var card: int = int(state.scenario_card)
	_fly_card(card, TOM_CARD_ANCHOR, DISCARD_SELF, 90, 126)
	state.hand.erase(card)
	state.selected = -1
	var me := _self_player()
	me.discards.append(card)
	state.deck = maxi(0, int(state.deck) - 1)
	_set_texts("Tom plays the Baron on Wren — the higher card wins the duel.", "Baron — Tom's 3 against Wren's 4", "wren")
	refresh()
	var tw := create_tween()
	tw.tween_interval(0.32)
	tw.tween_callback(func():
		var tom_actor := _spawn_actor(card, TOM_CARD_ANCHOR, true, 176, 252)
		var wren_actor := _spawn_actor(4, WREN_HAND_ANCHOR, false, 176, 252)
		_fly_actor(tom_actor, Vector2(830, 408), 0.5, 40.0)
		_fly_actor(wren_actor, Vector2(1090, 408), 0.5, 40.0)
		var seq := create_tween()
		seq.tween_interval(0.52)
		seq.tween_callback(func():
			_flip_actor(wren_actor)
			# Tension beat: cards lean toward each other.
			var lean := create_tween().set_parallel(true)
			lean.tween_property(tom_actor, "rotation", 0.06, 0.25)
			lean.tween_property(wren_actor, "rotation", -0.06, 0.25))
		seq.tween_interval(0.5)
		seq.tween_callback(func():
			# Wren's 4 beats Tom's 3.
			var verdict := create_tween().set_parallel(true)
			verdict.tween_property(wren_actor, "position", Vector2(1090, 378), 0.3).set_ease(Tween.EASE_OUT)
			verdict.tween_property(wren_actor, "scale", Vector2(1.12, 1.12), 0.3)
			verdict.tween_property(tom_actor, "position", Vector2(830, 438), 0.3)
			wren_actor.glow_amount = 0.95
			tom_actor.dim_amount = 0.55
			var wren := _player("wren")
			wren.hand_count = 1
			_set_texts("Baron — Wren's Handmaid (4) beats Tom's Prince (3). Tom is out of the round.", "Baron — 4 beats 3, Tom is out", "tom")
			state.turn = "wren"
			var me2 := _self_player()
			me2.out = true
			me2.hand_count = 1
			for hc in state.hand:
				if int(hc) != int(state.scenario_card):
					me2.revealed = int(hc)
			state.hand.clear()
			_dismiss_hand()
			refresh())
		seq.tween_interval(0.85)
		seq.tween_callback(func():
			_flip_actor(wren_actor)
			_fly_actor(wren_actor, WREN_HAND_ANCHOR, 0.45))
		seq.tween_interval(0.5)
		seq.tween_callback(func():
			wren_actor.queue_free()
			tom_actor.queue_free()))


func _moment_prince() -> void:
	var card: int = int(state.scenario_card)
	_fly_card(card, TOM_CARD_ANCHOR, DISCARD_SELF, 90, 126)
	state.hand.erase(card)
	state.selected = -1
	_dismiss_hand()
	var me := _self_player()
	me.discards.append(card)
	me.hand_count = state.hand.size()
	state.deck = maxi(0, int(state.deck) - 1)
	_set_texts("Tom plays the Prince on Wren — she must discard her Handmaid.", "Prince — Wren must discard", "wren")
	refresh()
	var wren := _player("wren")
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_callback(func():
		var actor := _spawn_actor(4, WREN_HAND_ANCHOR, false, 150, 214)
		_fly_actor(actor, Vector2(1740, 380), 0.55, 50.0)
		var seq := create_tween()
		seq.tween_interval(0.58)
		seq.tween_callback(func():
			_flip_actor(actor)
			_set_texts("Prince on Wren — she discards the Handmaid and draws a fresh card.", "Prince — Wren discards Handmaid", "wren")
			wren.discards.append(4)
			refresh())
		seq.tween_interval(0.9)
		seq.tween_callback(func():
			actor.queue_free()
			# A fresh card slides from the deck to her hand, face down.
			var drawn := _spawn_actor(1, Vector2(960, 250), false, 100, 144)
			_fly_actor(drawn, WREN_HAND_ANCHOR, 0.55, 40.0)
			var s2 := create_tween()
			s2.tween_interval(0.6)
			s2.tween_callback(func(): drawn.queue_free())
			state.turn = "wren"
			_set_texts("Prince on Wren — she discards the Handmaid and draws a fresh card.", "Prince — Wren discards and redraws", "wren")
			refresh()))


func _moment_king() -> void:
	var card: int = int(state.scenario_card)
	_fly_card(card, TOM_CARD_ANCHOR, DISCARD_SELF, 90, 126)
	state.hand.erase(card)
	state.selected = -1
	_dismiss_hand()
	var me := _self_player()
	me.discards.append(card)
	me.hand_count = state.hand.size()
	state.deck = maxi(0, int(state.deck) - 1)
	_set_texts("Tom plays the King on Wren — they trade hands, sight unseen.", "King — Tom and Wren trade hands", "wren")
	refresh()
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_callback(func():
		var mine := _spawn_actor(1, TOM_CARD_ANCHOR, false, 140, 200)
		var hers := _spawn_actor(1, WREN_HAND_ANCHOR, false, 140, 200)
		_fly_actor(mine, WREN_HAND_ANCHOR, 0.8, 90.0)
		_fly_actor(hers, TOM_CARD_ANCHOR, 0.8, -20.0)
		var seq := create_tween()
		seq.tween_interval(0.85)
		seq.tween_callback(func():
			_set_texts("King — Tom and Wren trade hands. Neither card is revealed.", "King — hands traded", "wren")
			state.turn = "wren"
			refresh())
		seq.tween_interval(0.5)
		seq.tween_callback(func():
			mine.queue_free()
			hers.queue_free()))


## Resolve Guard after the player names a card via the variant's choice UI.
func resolve_guard(rank: int) -> void:
	var card: int = int(state.scenario_card)
	_fly_card(card, TOM_CARD_ANCHOR, DISCARD_SELF, 90, 126)
	state.hand.erase(card)
	state.selected = -1
	_dismiss_hand()
	var me := _self_player()
	me.discards.append(card)
	me.hand_count = state.hand.size()
	state.deck = maxi(0, int(state.deck) - 1)
	var gname: String = str(CARD_NAMES.get(rank, "card"))
	_set_texts("Tom plays the Guard on Wren and names the %s." % gname, "Guard — Tom names the %s" % gname, "wren")
	refresh()
	var hit: bool = rank == 4
	var tw := create_tween()
	tw.tween_interval(0.35)
	tw.tween_callback(func():
		var guess := _spawn_actor(rank, Vector2(920, 410), true, 164, 236)
		guess.modulate.a = 0.0
		var ga := guess.create_tween()
		ga.tween_property(guess, "modulate:a", 1.0, 0.2)
		var target_actor := _spawn_actor(4, WREN_HAND_ANCHOR, false, 164, 236)
		_fly_actor(target_actor, Vector2(1080, 410), 0.5, 50.0)
		var seq := create_tween()
		seq.tween_interval(0.52)
		seq.tween_callback(func():
			_flip_actor(target_actor)
			if hit:
				guess.glow_amount = 0.9
				target_actor.glow_amount = 0.9
				_set_texts("Guard hits — Wren shows the Handmaid. Wren is out of the round.", "Guard hits — Wren is out", "wren")
				var wren := _player("wren")
				wren.out = true
				wren.revealed = 4
				wren.hand_count = 0
				state.turn = "priya"
			else:
				guess.dim_amount = 0.5
				_set_texts("Guard misses — Wren holds the Handmaid, not the %s." % gname, "Guard misses — no %s" % gname, "wren")
				state.turn = "wren"
			refresh())
		seq.tween_interval(1.0)
		seq.tween_callback(func():
			if hit:
				_fly_actor(target_actor, SEATS["wren"], 0.45)
				_fly_actor(guess, DISCARD_SELF, 0.5, 30.0)
			else:
				_flip_actor(target_actor)
				_fly_actor(target_actor, WREN_HAND_ANCHOR, 0.45)
				_fly_actor(guess, DISCARD_SELF, 0.5, 30.0))
		seq.tween_interval(0.6)
		seq.tween_callback(func():
			target_actor.queue_free()
			guess.queue_free()))
