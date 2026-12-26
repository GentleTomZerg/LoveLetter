## Guard's "name a card" choice — Fanned Accusation (DESIGN: Candlelit Parlour).
## A fan of real card faces rises from the table in front of the player; hover
## lifts the card in the fan and clicking it names that card. No blocky chips.
extends Control

signal rank_picked(rank: int)
signal cancel_requested

const Paint = preload("res://theme/table_paint.gd")


class FanCard extends Control:
	signal picked(rank: int)
	signal cancel_pressed
	var rank: int = 2
	var card_size: Vector2 = Vector2(146, 208)
	var base_pos: Vector2 = Vector2.ZERO
	var base_rot: float = 0.0
	var base_z: int = 0
	var lift_dir: Vector2 = Vector2.UP
	var hover_scale: float = 1.10
	var disabled: bool = false
	var _hovered: bool = false
	var _t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		size = card_size
		pivot_offset = card_size * 0.5
		position = base_pos - card_size * 0.5
		rotation = base_rot
		z_index = base_z
		mouse_entered.connect(func():
			_hovered = true)
		mouse_exited.connect(func():
			_hovered = false)
		set_process(true)

	func _process(delta: float) -> void:
		var want: float = 1.0 if (_hovered and not disabled) else 0.0
		var prev := _t
		_t = move_toward(_t, want, delta * 8.0)
		z_index = base_z + (20 if _t > 0.05 else 0)
		if _t != prev or _hovered:
			queue_redraw()

	func _draw() -> void:
		var e: float = _t * _t * (3.0 - 2.0 * _t)
		var c := card_size * 0.5 + lift_dir * (30.0 * e)
		var sc := lerpf(1.0, hover_scale, e)
		draw_set_transform(c, 0.0, Vector2(sc, sc))
		if e > 0.01:
			Paint.glow(self, Vector2.ZERO, card_size.x * 0.95, card_size.y * 0.82, Paint.GOLD_BRIGHT, 0.55 * e)
		draw_rect(Rect2(-card_size.x * 0.5 + 5, -card_size.y * 0.5 + 10, card_size.x, card_size.y), Color(0, 0, 0, 0.38))
		draw_texture_rect(Paint.rank_tex(rank), Rect2(-card_size.x * 0.5, -card_size.y * 0.5, card_size.x, card_size.y), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _gui_input(event: InputEvent) -> void:
		if disabled:
			return
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				emit_signal("picked", rank)
				accept_event()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				emit_signal("cancel_pressed")
				accept_event()


const FAN_PIVOT := Vector2(960, 1160)
const FAN_RADIUS := 630.0
const FAN_SPREAD_DEG := 28.0
const CARD_SIZE := Vector2(146, 208)

var _cards: Dictionary = {}
var _options_signature: String = ""
var _enabled: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


## Show the fan for the legal Guard rank options, or hide it when `options` is
## empty. Rebuilds only when the option set changes.
func present(options: Array, enabled: bool) -> void:
	if options.is_empty():
		clear()
		return
	var signature := ",".join(PackedStringArray(_int_strings(options)))
	if signature != _options_signature:
		_options_signature = signature
		_build(options)
	visible = true
	_enabled = enabled
	for key in _cards:
		var card: FanCard = _cards[key]
		card.disabled = not enabled
		card.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE


func clear() -> void:
	_options_signature = ""
	visible = false
	for key in _cards.keys():
		var card: FanCard = _cards[key]
		if is_instance_valid(card):
			card.queue_free()
	_cards.clear()


func card_node(rank: int) -> Control:
	return _cards.get(rank, null)


func _int_strings(values: Array) -> Array[String]:
	var out: Array[String] = []
	for value in values:
		out.append(str(int(value)))
	return out


func _build(options: Array) -> void:
	for key in _cards.keys():
		var old: FanCard = _cards[key]
		if is_instance_valid(old):
			old.queue_free()
	_cards.clear()
	var sorted: Array = options.duplicate()
	sorted.sort()
	var n := sorted.size()
	for i in n:
		var rank := int(sorted[i])
		var a := deg_to_rad(-FAN_SPREAD_DEG + 2.0 * FAN_SPREAD_DEG * float(i) / float(maxi(1, n - 1))) if n > 1 else 0.0
		var pos: Vector2 = FAN_PIVOT + Vector2(sin(a) * FAN_RADIUS, -cos(a) * FAN_RADIUS)
		var dir: Vector2 = (pos - FAN_PIVOT).normalized()
		var card := FanCard.new()
		card.name = "Card_%d" % rank
		card.rank = rank
		card.card_size = CARD_SIZE
		card.base_pos = pos
		card.base_rot = a
		card.base_z = i
		card.lift_dir = dir
		card.picked.connect(func(r: int): emit_signal("rank_picked", r))
		card.cancel_pressed.connect(func(): emit_signal("cancel_requested"))
		add_child(card)
		_cards[rank] = card
