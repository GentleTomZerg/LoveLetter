## Ink check mark on parchment (the Reduce-motion toggle in the settings
## sheet) — a hand-drawn box + wax-red tick, no browser checkbox chrome.
extends Control

signal toggled(checked: bool)

const Paint = preload("res://theme/table_paint.gd")

var checked: bool = false:
	set(value):
		checked = value
		queue_redraw()
var disabled: bool = false:
	set(value):
		disabled = value
		queue_redraw()

var _hovered := false

func _init() -> void:
	custom_minimum_size = Vector2(30, 30)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func():
		_hovered = true
		queue_redraw())
	mouse_exited.connect(func():
		_hovered = false
		queue_redraw())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	resized.connect(queue_redraw)

func _ready() -> void:
	queue_redraw()

func _draw() -> void:
	var lit: bool = (_hovered or has_focus()) and not disabled
	var box := Rect2(size.x * 0.5 - 13.0, size.y * 0.5 - 13.0, 26.0, 26.0)
	if lit:
		draw_rect(box.grow(4.0), Color(Paint.INK_RED, 0.10))
	draw_rect(box, Color(Paint.INK, 0.4 if disabled else 0.78), false, 2.0)
	if checked:
		var pts := PackedVector2Array([
			Vector2(box.position.x + 5.0, box.position.y + 13.0),
			Vector2(box.position.x + 11.0, box.position.y + 20.0),
			Vector2(box.position.x + 23.0, box.position.y + 5.0),
		])
		draw_polyline(pts, Paint.INK_RED if not disabled else Color(Paint.INK_RED, 0.4), 3.0, true)

func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		checked = not checked
		toggled.emit(checked)
		accept_event()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
			checked = not checked
			toggled.emit(checked)
			accept_event()
