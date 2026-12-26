## Primary action: a wax seal with a lit calligraphic label — the one commit
## control on a screen (Create room, Start with robots, Start next round,
## Rematch, Leave game). No button chrome.
extends Control

signal pressed

const Paint = preload("res://theme/table_paint.gd")
const Palette = preload("res://theme/palette.gd")

var text: String = "":
	set(value):
		text = value
		queue_redraw()
var font_size: int = 28
var font_kind: String = "display"
var seal_radius: float = 23.0
var disabled: bool = false:
	set(value):
		disabled = value
		queue_redraw()

var _hovered := false
var _down := false

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func():
		_hovered = true
		queue_redraw())
	mouse_exited.connect(func():
		_hovered = false
		_down = false
		queue_redraw())
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	resized.connect(queue_redraw)

func configure(p_text: String, p_font_size: int = 28, p_seal_radius: float = 23.0) -> void:
	text = p_text
	font_size = p_font_size
	seal_radius = p_seal_radius
	size = get_minimum_size()
	queue_redraw()

func _get_minimum_size() -> Vector2:
	var tw := Paint.text_width(text, font_size, font_kind)
	var w := seal_radius * 2.0 + 16.0 + tw + 52.0
	var h := maxf(seal_radius * 2.0, float(font_size) * 1.25) + 28.0
	return Vector2(maxf(w, 180.0), maxf(h, 66.0))

func _draw() -> void:
	var tw := Paint.text_width(text, font_size, font_kind)
	var total := seal_radius * 2.0 + 16.0 + tw
	var center := size * 0.5
	var x0 := center.x - total * 0.5
	var seal_c := Vector2(x0 + seal_radius, center.y)
	var lit: bool = (_hovered or has_focus()) and not disabled
	if lit:
		Paint.glow(self, center, total * 0.64, font_size * 1.55, Paint.GOLD_BRIGHT, 0.34)
	Paint.wax_seal(self, seal_c, seal_radius, "heart")
	if disabled:
		draw_circle(seal_c, seal_radius + 3.0, Color(0.07, 0.03, 0.04, 0.45))
	var col: Color = Color(Palette.PARCHMENT, 0.45) if disabled else (Color("#fff3d4") if lit else Paint.GOLD_BRIGHT)
	Paint.text_l(self, text, Vector2(x0 + seal_radius * 2.0 + 16.0, center.y + font_size * 0.34), font_size, col, font_kind, 6)

func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_down = true
			queue_redraw()
			accept_event()
		elif _down:
			_down = false
			queue_redraw()
			pressed.emit()
			accept_event()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
			pressed.emit()
			accept_event()
