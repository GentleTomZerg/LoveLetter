## Base contract for reusable moment scenes (ticket 06, ADR-0014).
##
## Every moment `.tscn` extends this Control and owns a small authored motion:
## a card lifts/arcs/flashes and a caption holds, driven by a Tween for
## target-dependent flight plus the scene's AnimationPlayer intro. The director
## calls `play(context)` and awaits `finished`; `finish_now()` is the shared
## instant-completion path used by click/Space skip and reduced motion.
##
## Context shape (set by TableDirector):
##   moment: Moments.Moment
##   entry_ids: Array[int]
##   entries: Array[LogEntry]
##   view: ViewState (may be null in headless tests)
##   seats: Dictionary id -> Control (layout targets)
##   targets: Dictionary { seat_positions: {id: Vector2}, pile_positions: {id: Vector2}, deck_position: Vector2, center: Vector2 }
##   reduced_motion: bool
##   self_id, roster, locale
extends Control

signal finished

const Moments = preload("res://game/moments.gd")
const Durations = preload("res://game/moment_durations.gd")
const View = preload("res://game/view.gd")
const LogFormat = preload("res://game/log_format.gd")
const Cards = preload("res://game/cards.gd")

## Which piece this scene authors (set per `.tscn`).
@export var piece: String = "play"

var moment: Moments.Moment = null
var context: Dictionary = {}
var _finished := false
var _duration_ms := 0
var _tween: Tween = null
var _card: TextureRect = null
var _caption: Label = null
var _anim: AnimationPlayer = null
var _special: String = ""
var _extras: Array = []

func _ready() -> void:
	_ensure_nodes()

func _ensure_nodes() -> void:
	if _card == null:
		_card = get_node_or_null("%Card") as TextureRect
	if _caption == null:
		_caption = get_node_or_null("%Caption") as Label
	if _anim == null:
		_anim = get_node_or_null("AnimationPlayer") as AnimationPlayer

## Start narrating the moment. Reduced motion uses the same instant path as skip.
func play(p_context: Dictionary) -> void:
	_ensure_nodes()
	context = p_context
	_finished = false
	moment = context.get("moment")
	_duration_ms = Durations.duration_for_piece(piece)
	_apply_visuals()
	_setup_special()
	if bool(context.get("reduced_motion", false)):
		finish_now()
		return
	if _special != "":
		_start_special_motion()
		return
	_start_motion()

## Finish immediately: stop motion, snap to the final visual, emit `finished`
## exactly once. Safe to call before/after play.
func finish_now() -> void:
	if _finished:
		return
	if _tween != null:
		_tween.kill()
		_tween = null
	if _anim != null and _anim.is_playing():
		_anim.stop()
	for extra in _extras:
		if is_instance_valid(extra):
			extra.visible = false
	_snap_final()
	_finished = true
	finished.emit()

func is_finished() -> bool:
	return _finished

# ---------------------------------------------------------------------------
# Visuals + motion
# ---------------------------------------------------------------------------

func _apply_visuals() -> void:
	var rank := _display_rank()
	if _card != null:
		if rank >= 1 and rank <= 8:
			var path := "res://assets/cards/%d.png" % rank
			if ResourceLoader.exists(path):
				_card.texture = load(path)
		_card.modulate = Color(1, 1, 1, 1)
		_card.scale = Vector2.ONE
		_card.rotation = 0.0
		_card.visible = true
	if _caption != null:
		_caption.text = _caption_text()
		_caption.modulate = Color(1, 1, 1, 1)
		_caption.visible = _caption.text != ""
		_caption.add_theme_color_override("font_color", Color("#f0e2c4"))
		_caption.add_theme_color_override("font_outline_color", Color("#160709"))
		_caption.add_theme_constant_override("outline_size", 8)

## The card rank to show: a revealed/peeked/discarded card when present, else
## the played card from the moment's entries.
func _display_rank() -> int:
	if moment == null:
		return 0
	var fallback := 0
	var locale := str(context.get("locale", "en"))
	for entry in moment.entries:
		var params: Dictionary = entry.params
		var raw: Variant = params.get("rank")
		var value := 0
		if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
			value = int(raw)
		else:
			var raw_name: Variant = params.get("name")
			if typeof(raw_name) == TYPE_STRING and str(raw_name) != "":
				value = Cards.rank_by_name(str(raw_name), locale)
		if value >= 1 and value <= 8:
			if fallback == 0:
				fallback = value
			if entry.kind == "reveal" or entry.kind == "peek" or entry.kind == "discard" or entry.kind == "draw":
				return value
	return fallback

## Localized caption from the moment's last log line (structured, ADR-0003).
func _caption_text() -> String:
	if context.has("caption"):
		return str(context["caption"])
	if moment == null or moment.entries.is_empty():
		return ""
	var view: View.ViewState = context.get("view")
	var self_id := str(context.get("self_id", ""))
	var locale := str(context.get("locale", "en"))
	return LogFormat.format_log_entry(view, moment.entries[moment.entries.size() - 1], locale, self_id)


# ---------------------------------------------------------------------------
# Richer reveal moments (Baron compare, Guard accusation, Priest peek, King
# trade, Prince discard) on the Candlelit Parlour table. Driven strictly by
# the structured log entries; no server changes.
# ---------------------------------------------------------------------------

func _entry_of(kind: String) -> View.LogEntry:
	if moment == null:
		return null
	var found: View.LogEntry = null
	for entry in moment.entries:
		if entry.kind == kind:
			found = entry
	return found


func _param_int(entry: View.LogEntry, key: String) -> int:
	if entry == null:
		return 0
	var raw: Variant = entry.params.get(key)
	if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
		return int(raw)
	return 0


func _param_str(entry: View.LogEntry, key: String) -> String:
	if entry == null:
		return ""
	var raw: Variant = entry.params.get(key)
	if typeof(raw) == TYPE_STRING:
		return str(raw)
	return ""


func _seat_pos(id: String) -> Variant:
	var targets := _targets()
	var seats: Dictionary = targets.get("seat_positions", {})
	if seats.has(id):
		return seats[id]
	return null


func _center_pos() -> Vector2:
	var targets := _targets()
	var c: Variant = targets.get("center")
	if c != null:
		return c
	return Vector2(960, 430)


func _make_sprite(rank: int, face_up: bool, size: Vector2) -> TextureRect:
	var sp := TextureRect.new()
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sp.size = size
	if face_up and rank >= 1 and rank <= 8:
		sp.texture = load("res://assets/cards/%d.png" % rank)
	else:
		sp.texture = load("res://assets/cards/back-light.png")
	sp.z_index = 5
	add_child(sp)
	_extras.append(sp)
	return sp


func _setup_special() -> void:
	_special = ""
	if moment == null:
		return
	match piece:
		"baron":
			var play := _entry_of("play")
			var reveal := _entry_of("reveal")
			if _param_int(play, "rank") >= 1 and _param_int(reveal, "rank") >= 1:
				_special = "baron"
		"guard":
			var guard := _entry_of("guard")
			var reveal_g := _entry_of("reveal")
			var miss := _entry_of("miss")
			if reveal_g != null:
				_special = "guard"
			elif miss != null and _param_int(miss, "rank") >= 1:
				_special = "guard"
		"peek":
			if _param_int(_entry_of("peek"), "rank") >= 1:
				_special = "peek"
		"king":
			if _entry_of("king") != null:
				_special = "king"
		"prince":
			var disc := _entry_of("discard")
			if disc != null and _param_int(disc, "rank") >= 1:
				_special = "prince"


func _actor_of(entry_kind: String) -> String:
	var e := _entry_of(entry_kind)
	var pid := _param_str(e, "playerId")
	if pid != "":
		return pid
	return _actor_id()


func _start_special_motion() -> void:
	var duration := maxf(0.05, float(_duration_ms) / 1000.0)
	match _special:
		"baron":
			_special_compare(duration)
		"guard":
			_special_compare(duration)
		"peek":
			_special_peek(duration)
		"king":
			_special_king(duration)
		"prince":
			_special_prince(duration)


func _special_compare(duration: float) -> void:
	var actor := _actor_of("play" if _special == "baron" else "guard")
	var target := ""
	var card_a_rank := 0
	var card_b_rank := 0
	if _special == "baron":
		card_a_rank = _param_int(_entry_of("play"), "rank")
		var reveal := _entry_of("reveal")
		card_b_rank = _param_int(reveal, "rank")
		target = _param_str(reveal, "playerId")
	else:
		card_a_rank = _param_int(_entry_of("guard"), "rank")
		var reveal_g := _entry_of("reveal")
		var miss := _entry_of("miss")
		if reveal_g != null:
			card_b_rank = _param_int(reveal_g, "rank")
			target = _param_str(reveal_g, "playerId")
		elif miss != null:
			# On a miss the target's card is never revealed — show its back.
			card_b_rank = 0
			target = _param_str(miss, "targetId")
	if target == "":
		target = _target_id()
	var seat_a: Variant = _seat_pos(actor)
	var seat_b: Variant = _seat_pos(target)
	if seat_a == null:
		seat_a = _center_pos()
	if seat_b == null:
		seat_b = _center_pos()
	var centre := _center_pos()
	var size := Vector2(196, 282)
	var card_a := _make_sprite(card_a_rank, true, size)
	var card_b := _make_sprite(card_b_rank, card_b_rank >= 1, size)
	if _card != null:
		_card.visible = false
	card_a.position = Vector2(seat_a) - size / 2.0
	card_b.position = Vector2(seat_b) - size / 2.0
	card_a.rotation = -0.08
	card_b.rotation = 0.08
	var left := centre + Vector2(-132, -30) - size / 2.0
	var right := centre + Vector2(132, -30) - size / 2.0
	var ta := create_tween()
	ta.tween_property(card_a, "position", left, duration * 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	ta.parallel().tween_property(card_a, "rotation", 0.04, duration * 0.36)
	var tb := create_tween()
	tb.tween_property(card_b, "position", right, duration * 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tb.parallel().tween_property(card_b, "rotation", -0.04, duration * 0.36)
	_tween = create_tween()
	_tween.tween_interval(duration * 0.40)
	_tween.tween_callback(func():
		if _special == "baron":
			# The log never carries the actor's remaining card, so the outcome
			# comes from the eliminate/tie entries, not a rank comparison.
			var eliminated := _entry_of("eliminate")
			var tied := _entry_of("tie")
			if tied != null:
				_mini_glow(card_a, true)
				_mini_glow(card_b, true)
			elif eliminated != null:
				var loser_id := _param_str(eliminated, "playerId")
				var actor_won := loser_id == target
				var winner_card := card_a if actor_won else card_b
				var loser_card := card_b if actor_won else card_a
				var glow_t := winner_card.create_tween()
				glow_t.tween_property(winner_card, "modulate", Color(1.25, 1.15, 0.85, 1), duration * 0.16)
				glow_t.parallel().tween_property(winner_card, "scale", Vector2(1.12, 1.12), duration * 0.16)
				var dim_t := loser_card.create_tween()
				dim_t.tween_property(loser_card, "modulate", Color(0.45, 0.4, 0.4, 0.9), duration * 0.16)
				_mini_glow(winner_card, true)
		else:
			_mini_glow(card_b, true)
	)
	_tween.tween_interval(duration * 0.60)
	_tween.tween_callback(func(): finish_now())


func _mini_glow(card: Node, bright: bool) -> void:
	if bright and card is TextureRect:
		(card as TextureRect).self_modulate = Color(1.08, 1.02, 0.9, 1)


func _special_peek(duration: float) -> void:
	var peek := _entry_of("peek")
	var rank := _param_int(peek, "rank")
	var target := _param_str(peek, "targetId")
	if target == "":
		target = _target_id()
	var seat_b: Variant = _seat_pos(target)
	if seat_b == null:
		seat_b = _center_pos()
	var centre := _center_pos()
	var size := Vector2(196, 282)
	var sp := _make_sprite(rank, true, size)
	if _card != null:
		_card.visible = false
	sp.position = Vector2(seat_b) - size / 2.0
	sp.rotation = 0.08
	var staged := centre + Vector2(0, -30) - size / 2.0
	var t1 := create_tween()
	t1.tween_property(sp, "position", staged, duration * 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t1.parallel().tween_property(sp, "rotation", 0.0, duration * 0.36)
	_tween = create_tween()
	_tween.tween_interval(duration * 0.42)
	_tween.tween_callback(func():
		sp.self_modulate = Color(1.1, 1.04, 0.9, 1)
	)
	_tween.tween_interval(duration * 0.34)
	_tween.tween_callback(func():
		var t2 := create_tween()
		t2.tween_property(sp, "position", Vector2(seat_b) - size / 2.0, duration * 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	)
	_tween.tween_interval(duration * 0.28)
	_tween.tween_callback(func(): finish_now())


func _special_king(duration: float) -> void:
	var king := _entry_of("king")
	var actor := _param_str(king, "playerId")
	if actor == "":
		actor = _actor_id()
	var target := _param_str(king, "targetId")
	if target == "":
		target = _target_id()
	var seat_a: Variant = _seat_pos(actor)
	var seat_b: Variant = _seat_pos(target)
	if seat_a == null:
		seat_a = _center_pos()
	if seat_b == null:
		seat_b = _center_pos()
	var size := Vector2(164, 236)
	var card_a := _make_sprite(0, false, size)
	var card_b := _make_sprite(0, false, size)
	if _card != null:
		_card.visible = false
	var a_start := Vector2(seat_a) - size / 2.0
	var b_start := Vector2(seat_b) - size / 2.0
	card_a.position = a_start
	card_b.position = b_start
	var ta := create_tween()
	ta.tween_property(card_a, "position", b_start, duration * 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	ta.parallel().tween_property(card_a, "rotation", 0.16, duration * 0.62)
	var tb := create_tween()
	tb.tween_property(card_b, "position", a_start, duration * 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tb.parallel().tween_property(card_b, "rotation", -0.16, duration * 0.62)
	_tween = create_tween()
	_tween.tween_interval(duration * 0.66)
	_tween.tween_callback(func():
		var fade := create_tween()
		fade.tween_property(card_a, "modulate:a", 0.0, duration * 0.2)
		fade.parallel().tween_property(card_b, "modulate:a", 0.0, duration * 0.2)
	)
	_tween.tween_interval(duration * 0.24)
	_tween.tween_callback(func(): finish_now())


func _special_prince(duration: float) -> void:
	var disc := _entry_of("discard")
	var rank := _param_int(disc, "rank")
	var who := _param_str(disc, "playerId")
	var seat: Variant = _seat_pos(who)
	if seat == null:
		seat = _center_pos()
	var pile_pos: Variant = null
	var targets := _targets()
	var piles: Dictionary = targets.get("pile_positions", {})
	if piles.has(who):
		pile_pos = piles[who]
	if pile_pos == null:
		pile_pos = seat
	var size := Vector2(150, 216)
	var sp := _make_sprite(rank, true, size)
	sp.position = Vector2(seat) - size / 2.0
	var mid := Vector2(seat).lerp(Vector2(pile_pos), 0.5) + Vector2(40, -90)
	var t1 := create_tween()
	t1.tween_property(sp, "position", mid - size / 2.0, duration * 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t1.tween_property(sp, "position", Vector2(pile_pos) - size / 2.0, duration * 0.36).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween = create_tween()
	_tween.tween_interval(duration * 0.70)
	_tween.tween_callback(func():
		var fade := create_tween()
		fade.tween_property(sp, "modulate:a", 0.0, duration * 0.2)
	)
	_tween.tween_interval(duration * 0.26)
	_tween.tween_callback(func(): finish_now())

func _start_motion() -> void:
	if _anim != null and _anim.has_animation("intro"):
		_anim.play("intro")
	var duration := maxf(0.05, float(_duration_ms) / 1000.0)
	_tween = create_tween()
	_tween.set_parallel(true)
	var start: Variant = _start_position()
	var end: Variant = _end_position()
	if _card != null:
		if start != null:
			_card.position = start
		if end != null:
			_card.position = start if start != null else _card.position
			_tween.tween_property(_card, "position", end, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_card.rotation = -0.12
		_tween.tween_property(_card, "rotation", 0.0, duration).set_trans(Tween.TRANS_CUBIC)
		if piece == "draw" or piece == "reveal":
			_card.scale = Vector2(0.86, 0.86)
			_tween.tween_property(_card, "scale", Vector2.ONE, duration)
	if _caption != null and _caption.visible:
		_caption.modulate = Color(1, 1, 1, 0)
		_tween.tween_property(_caption, "modulate", Color(1, 1, 1, 1), minf(0.25, duration))
	_tween.set_parallel(false)
	_tween.tween_interval(duration)
	_tween.tween_callback(finish_now)

func _snap_final() -> void:
	if _card != null:
		var end: Variant = _end_position()
		if end != null:
			_card.position = end
		_card.rotation = 0.0
		_card.scale = Vector2.ONE
		_card.modulate = Color(1, 1, 1, 1)
	if _caption != null:
		_caption.modulate = Color(1, 1, 1, 1)

func _targets() -> Dictionary:
	var raw: Variant = context.get("targets")
	return raw if typeof(raw) == TYPE_DICTIONARY else {}

func _actor_id() -> String:
	if moment == null:
		return ""
	for entry in moment.entries:
		var params: Dictionary = entry.params
		var player: Variant = params.get("playerId")
		if typeof(player) == TYPE_STRING and str(player) != "":
			return str(player)
	return ""

func _target_id() -> String:
	if moment == null:
		return ""
	for entry in moment.entries:
		var params: Dictionary = entry.params
		var target: Variant = params.get("targetId")
		if typeof(target) == TYPE_STRING and str(target) != "":
			return str(target)
	return ""

func _start_position() -> Variant:
	var targets := _targets()
	var seats: Dictionary = targets.get("seat_positions", {})
	var actor := _actor_id()
	if piece == "draw":
		var deck: Variant = targets.get("deck_position")
		if deck != null:
			return _centered(deck)
	if seats.has(actor):
		return _centered(seats[actor])
	return null

func _end_position() -> Variant:
	var targets := _targets()
	var piles: Dictionary = targets.get("pile_positions", {})
	var seats: Dictionary = targets.get("seat_positions", {})
	var actor := _actor_id()
	var target := _target_id()
	var piece_kind := piece
	if piece_kind == "draw":
		if seats.has(actor):
			return _centered(seats[actor])
	if piece_kind == "reveal" or piece_kind == "peek" or piece_kind == "eliminate":
		if seats.has(target):
			return _centered(seats[target])
		if seats.has(actor):
			return _centered(seats[actor])
	if piles.has(actor):
		return _centered(piles[actor])
	if seats.has(actor):
		return _centered(seats[actor])
	var center: Variant = targets.get("center")
	if center != null:
		return _centered(center)
	return null

func _centered(point: Variant) -> Vector2:
	var p: Vector2 = point
	var card_size := _card.size if _card != null and _card.size != Vector2.ZERO else Vector2(180, 258)
	return p - card_size / 2.0
