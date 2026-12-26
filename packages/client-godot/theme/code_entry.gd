## Four-letter room code plaque: draws four inlaid slots and accepts typed,
## pasted or Enter-submitted A–Z/0–9 input without any boxed LineEdit chrome.
extends Control

signal text_changed(text: String)
signal submitted(text: String)

const Paint = preload("res://theme/table_paint.gd")
const Palette = preload("res://theme/palette.gd")

var text: String = "":
	set(value):
		var norm := _normalize(value)
		if norm == text:
			return
		text = norm
		text_changed.emit(text)
		queue_redraw()
var disabled: bool = false:
	set(value):
		disabled = value
		queue_redraw()
var letter_size: int = 36
var slot_gap: float = 60.0

var _hovered := false
var _hits := 0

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
	set_process(true)

func _get_minimum_size() -> Vector2:
	return Vector2(slot_gap * 4.0 + 40.0, 62.0)

static func _normalize(value: String) -> String:
	var out := ""
	for i in value.length():
		var ch := value[i].to_upper()
		var code := ch.unicode_at(0)
		var is_alpha: bool = code >= 65 and code <= 90
		var is_digit: bool = code >= 48 and code <= 57
		if is_alpha or is_digit:
			out += ch
			if out.length() == 4:
				break
	return out

func set_text(value: String) -> void:
	text = value

func _process(_delta: float) -> void:
	if has_focus() and not disabled:
		_hits += 1
		queue_redraw()

func _draw() -> void:
	var lit: bool = (_hovered or has_focus()) and not disabled
	var cx := size.x * 0.5
	var underline_y := size.y - 10.0
	var letter_cy := size.y * 0.5 - 6.0
	for i in 4:
		var x := cx + (i - 1.5) * slot_gap
		var ch: String = text[i] if i < text.length() else ""
		var col: Color = Paint.GOLD_BRIGHT if lit else Paint.PARCHMENT
		if disabled:
			col = Color(Paint.PARCHMENT, 0.4)
		if ch != "":
			Paint.text_c(self, ch, Vector2(x, letter_cy), letter_size, col, "display")
		var line_col: Color = Paint.GOLD_BRIGHT if lit else Color(Palette.GOLD, 0.5)
		if disabled:
			line_col = Color(Palette.GOLD, 0.2)
		draw_line(Vector2(x - 21.0, underline_y), Vector2(x + 21.0, underline_y), line_col, 1.5, true)
	if has_focus() and not disabled and text.length() < 4:
		if int(_hits / 30) % 2 == 0:
			var slot := text.length()
			var x2 := cx + (slot - 1.5) * slot_gap + 14.0
			draw_line(Vector2(x2, letter_cy - 18.0), Vector2(x2, letter_cy + 18.0), Color(Paint.GOLD_BRIGHT, 0.85), 2.0, true)

func _gui_input(event: InputEvent) -> void:
	if disabled:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		grab_focus()
		_hits = 0
		accept_event()
	elif event is InputEventKey and event.pressed:
		if event.keycode == KEY_BACKSPACE:
			text = text.substr(0, text.length() - 1)
			accept_event()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			submitted.emit(text)
			accept_event()
		elif (event.keycode == KEY_V) and (event.ctrl_pressed or event.meta_pressed):
			text = DisplayServer.clipboard_get()
			accept_event()
		elif event.unicode > 0 and not event.echo:
			var ch := char(event.unicode)
			text = text + ch
			accept_event()
