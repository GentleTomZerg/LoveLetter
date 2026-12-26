## Quiet "lit" text control used across Home / Lobby / Drawer / Overlays:
## a gold inscription on the felt (or an ink inscription on parchment) that
## brightens, glows and underlines on hover/focus — no box or border.
## Emits `pressed` on click or Enter/Space while focused.
extends Control

signal pressed

const Paint = preload("res://theme/table_paint.gd")
const Palette = preload("res://theme/palette.gd")

var text: String = "":
	set(value):
		text = value
		queue_redraw()
var font_size: int = 24
var font_kind: String = "hud"
var color_normal: Color = Palette.GOLD
var color_hover: Color = Color("#e6c862")
var color_disabled: Color = Color(Palette.GOLD, 0.35)
var use_glow: bool = true
var underline_hover: bool = true
var active: bool = false:
	set(value):
		active = value
		queue_redraw()
var dot: bool = false:
	set(value):
		dot = value
		queue_redraw()
var disabled: bool = false:
	set(value):
		disabled = value
		queue_redraw()
var pad_x: float = 16.0
var pad_y: float = 8.0

var _hovered := false

func _init() -> void:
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

func configure(p_text: String, p_font_size: int = 24, p_kind: String = "hud", p_color: Color = Palette.GOLD, p_glow: bool = true, p_hover: Color = Color("#e6c862")) -> void:
	text = p_text
	font_size = p_font_size
	font_kind = p_kind
	color_normal = p_color
	color_hover = p_hover
	use_glow = p_glow
	size = get_minimum_size()
	queue_redraw()

func _get_minimum_size() -> Vector2:
	var w := Paint.text_width(text, font_size, font_kind) + pad_x * 2.0
	var h := float(font_size) * 1.25 + pad_y * 2.0
	return Vector2(maxf(w, 44.0), maxf(h, 44.0))

func _draw() -> void:
	if text == "":
		return
	var lit: bool = (_hovered or has_focus()) and not disabled
	var col: Color = color_disabled if disabled else (color_hover if lit else color_normal)
	var w := Paint.text_width(text, font_size, font_kind)
	var center := size * 0.5
	if lit and use_glow:
		Paint.glow(self, Vector2(center.x, center.y), w * 0.62 + 34.0, font_size * 1.25, color_hover, 0.34)
	Paint.text_c(self, text, center, font_size, col, font_kind)
	if active:
		var y := center.y + font_size * 0.78
		draw_line(Vector2(center.x - w * 0.5, y), Vector2(center.x + w * 0.5, y), col, 2.5, true)
	elif lit and underline_hover:
		var y2 := center.y + font_size * 0.78
		draw_line(Vector2(center.x - w * 0.5, y2), Vector2(center.x + w * 0.5, y2), Color(col, 0.6), 1.5, true)
	if dot and not disabled:
		draw_circle(Vector2(size.x - 8.0, 10.0), 4.0, Paint.GOLD_BRIGHT)

func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_press()
		accept_event()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
			_press()
			accept_event()

func _press() -> void:
	pressed.emit()
