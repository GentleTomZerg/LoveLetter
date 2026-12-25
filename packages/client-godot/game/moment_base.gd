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
	if bool(context.get("reduced_motion", false)):
		finish_now()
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
