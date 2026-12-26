## TableDirector (ticket 06, ADR-0014): the single presentation queue over the
## pure moments from ticket 05. It plays one moment scene at a time, awaits its
## `finished` signal, and only then drains the next — never overlapping, never
## dropping. `finish_current_now()` is the shared instant path for click/Space
## skip and reduced motion; `story_position()` exposes the story position so
## held draws release exactly as the director reaches them.
extends Node

signal moment_started(moment)
signal moment_finished(moment)
signal drained

const Moments = preload("res://game/moments.gd")
const Durations = preload("res://game/moment_durations.gd")

## Default moment scene per Moment kind (line moments have no visual piece).
const MOMENT_PIECES := Durations.MOMENT_PIECES

var reduced_motion: bool = false:
	set(value):
		reduced_motion = value
		if reduced_motion and _playing_node != null:
			finish_current_now()

## Optional presentation hooks (used by the Game screen and headless tests).
var moment_factory: Callable = Callable()
var context_provider: Callable = Callable()
var stage: Node = null
var view = null
var self_id: String = ""
var roster: Dictionary = {}
var locale: String = "en"
## Playback multiplier for narrated moments (>1 faster, <1 slower). Passed to
## each moment scene as `context["speed_scale"]`.
var speed_scale: float = 1.0

var _queue: Array = []
var _current = null
var _playing_node: Node = null
## The last entry id the story has finished telling (Draw A holds a playing
## draw moment at this position until it finishes).
var _told_position: int = -1

## Queue moments from ticket 05 in order and start draining immediately.
func enqueue(moment) -> void:
	if moment == null:
		return
	_queue.append(moment)
	if _playing_node == null and _current == null:
		_drain_next()

func enqueue_many(moments: Array) -> void:
	for moment in moments:
		enqueue(moment)

## Enqueue one moment and await its completion (plus anything ahead of it).
func play(moment) -> void:
	enqueue(moment)
	while _current == moment or _queue.has(moment):
		await moment_finished

## Instant completion of the current moment — click/Space skip and reduced
## motion share this path. Queued moments stay queued and drain next.
func finish_current_now() -> void:
	var node := _playing_node
	if node != null and node.has_method("finish_now"):
		node.finish_now()
		if _playing_node == node:
			_on_scene_finished(node)
	elif _current != null:
		_finish_without_node()

func is_busy() -> bool:
	return _playing_node != null or _current != null or not _queue.is_empty()

func queue_size() -> int:
	return _queue.size()

func current_moment() -> Variant:
	return _current

## Drop everything (leaving a room / resetting the app shell).
func clear() -> void:
	var node := _playing_node
	_playing_node = null
	_current = null
	_queue.clear()
	_told_position = -1
	if node != null and is_instance_valid(node):
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.queue_free()

## The story position while the director narrates: the current moment's last
## entry id (the moment tells up to it), else the next queued moment's last
## entry id, else the newest log id when idle (the drain releases everything).
##
## Draw A (G25, ADR-0016): a playing `draw` moment holds its own draw out of
## the display until it finishes — the flying card is the new card, so the
## position stays one entry before the draw (the previously told position)
## and the draw releases on `moment_finished`.
func story_position(log_entries: Array) -> int:
	if _current != null:
		if str(_current.kind) == Moments.KIND_DRAW:
			if _told_position >= 0:
				return _told_position
			return maxi(0, _current.last_entry_id() - 1)
		return _current.last_entry_id()
	if not _queue.is_empty():
		return _queue[0].last_entry_id()
	return Moments.story_position(log_entries, null)

## Draws the director is holding at its current position.
func held_draws(state: Moments.StoryState, log_entries: Array) -> Array:
	return Moments.held_draws(state, story_position(log_entries))

func held(state: Moments.StoryState, log_entries: Array) -> Moments.HeldSplit:
	return Moments.held_and_released(state.draws, story_position(log_entries))

## `_input` (not `_unhandled_input`) so a click anywhere — including over a
## card, seat, or button — skips the current moment before GUI handling.
func _input(event: InputEvent) -> void:
	if _playing_node == null:
		return
	var skip := false
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		# Space types a space while the chat input is focused; never skip there.
		var focus_owner: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		if focus_owner is LineEdit or focus_owner is TextEdit:
			return
		skip = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		skip = true
	if skip:
		finish_current_now()
		if is_inside_tree():
			get_viewport().set_input_as_handled()

# ---------------------------------------------------------------------------
# Queue draining
# ---------------------------------------------------------------------------

func _drain_next() -> void:
	if _playing_node != null or _current != null:
		return
	if _queue.is_empty():
		emit_signal("drained")
		return
	_current = _queue.pop_front()
	var node := _spawn(_current)
	if node == null:
		emit_signal("moment_started", _current)
		_finish_without_node()
		return
	_playing_node = node
	node.finished.connect(_on_scene_finished.bind(node))
	emit_signal("moment_started", _current)
	var ctx := _build_context(_current)
	if node.has_method("play"):
		node.play(ctx)
	else:
		node.finish_now()
	if reduced_motion and _playing_node == node:
		node.finish_now()

func _spawn(moment) -> Node:
	if moment_factory.is_valid():
		var made: Variant = moment_factory.call(moment)
		if made == null:
			return null
		var node: Node = made
		_attach(node)
		return node
	var piece := Durations.piece_for_moment(moment.kind)
	if piece == "":
		return null
	var path := Durations.scene_path_for_piece(piece)
	if path == "" or not ResourceLoader.exists(path):
		return null
	var scene: PackedScene = load(path)
	if scene == null:
		return null
	var instance := scene.instantiate()
	_attach(instance)
	return instance

func _attach(node: Node) -> void:
	var parent: Node = stage if stage != null else self
	parent.add_child(node)

func _build_context(moment) -> Dictionary:
	var ctx := {
		"moment": moment,
		"entry_ids": moment.entry_ids,
		"entries": moment.entries,
		"view": view,
		"seats": {},
		"targets": {},
		"reduced_motion": reduced_motion,
		"self_id": self_id,
		"roster": roster,
		"locale": locale,
		"speed_scale": speed_scale,
	}
	if context_provider.is_valid():
		var extra: Variant = context_provider.call(moment)
		if typeof(extra) == TYPE_DICTIONARY:
			ctx.merge(extra, true)
	return ctx

func _on_scene_finished(node: Node) -> void:
	if node != _playing_node:
		return
	var done = _current
	_playing_node = null
	_current = null
	if done != null:
		_told_position = maxi(_told_position, done.last_entry_id())
	if node.get_parent() != null:
		node.queue_free()
	emit_signal("moment_finished", done)
	_drain_next()

func _finish_without_node() -> void:
	var done = _current
	_current = null
	if done == null:
		return
	_told_position = maxi(_told_position, done.last_entry_id())
	emit_signal("moment_finished", done)
	_drain_next()
