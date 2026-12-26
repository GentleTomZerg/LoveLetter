## Unified right-hand table drawer — "Chronicle | Chat" on one parchment
## ledger sheet over the felt. Non-modal: the table stays live around it.
## Chronicle lists merged story lines newest-first; Chat keeps its input
## pinned at the bottom of the sheet and stays open across sends.
extends Control

signal closed
signal tab_selected(tab: String)
signal chat_submitted(text: String)

const Paint = preload("res://theme/table_paint.gd")
const Messages = preload("res://game/messages.gd")
const LitButton = preload("res://theme/lit_button.gd")

const SHEET := Rect2(0, 0, 536, 1032)
const INK_HOVER := Color("#a11d1d")

var active: String = "story"
var _tabs: Array = ["story", "chat"]
var _locale: String = "en"
var _self_id: String = ""
var _story_lines: Array = []
var _chat_messages: Array = []
var _built := false
var _tab_buttons: Dictionary = {}
var _close_button: Control
var _scroll: ScrollContainer
var _list: VBoxContainer
var _chat_input: LineEdit
var _send: Control

func _init() -> void:
	position = Vector2(1352, 24)
	size = Vector2(536, 1032)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()

func _build() -> void:
	if _built:
		return
	_built = true
	for tab in ["story", "chat"]:
		var btn: Control = LitButton.new()
		add_child(btn)
		btn.pressed.connect(_on_tab_pressed.bind(tab))
		_tab_buttons[tab] = btn
	_close_button = LitButton.new()
	add_child(_close_button)
	_close_button.pressed.connect(func(): closed.emit())
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_chat_input = LineEdit.new()
	_chat_input.max_length = 200
	for state in ["normal", "focus", "read_only"]:
		_chat_input.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_chat_input.add_theme_font_override("font", Paint.hud_font())
	_chat_input.add_theme_font_size_override("font_size", 22)
	_chat_input.add_theme_color_override("font_color", Paint.INK)
	_chat_input.add_theme_color_override("font_selected_color", Paint.INK)
	_chat_input.add_theme_color_override("font_placeholder_color", Color(Paint.INK, 0.45))
	_chat_input.add_theme_color_override("caret_color", Paint.INK_RED)
	_chat_input.add_theme_color_override("selection_color", Color("#a11d1d", 0.28))
	_chat_input.text_submitted.connect(_on_chat_input_submitted)
	add_child(_chat_input)
	_send = LitButton.new()
	add_child(_send)
	_send.pressed.connect(_on_send)

## Configure tabs for the screen (Lobby: ["chat"]; Game: ["story", "chat"]).
func set_tabs(tabs: Array, p_active: String) -> void:
	_tabs = tabs.duplicate()
	if not _tabs.has(p_active):
		p_active = str(_tabs[0])
	active = p_active
	_layout()

func set_active(tab: String) -> void:
	if not _tabs.has(tab):
		return
	active = tab
	_layout()
	_refresh_content()

func focus_chat_input() -> void:
	if _chat_input != null and _chat_input.is_inside_tree():
		_chat_input.grab_focus()

func chat_input_focused() -> bool:
	return _chat_input != null and _chat_input.visible and _chat_input.has_focus()

func refresh(story_lines: Array, chat_messages: Array, locale: String, self_id: String) -> void:
	_story_lines = story_lines
	_chat_messages = chat_messages
	_self_id = self_id
	if locale != _locale:
		_locale = locale
		_layout()
	_refresh_content()

func _layout() -> void:
	var loc := _locale
	for tab in _tab_buttons.keys():
		var btn: Control = _tab_buttons[tab]
		btn.visible = _tabs.has(tab)
	var x := 38.0
	for tab in _tabs:
		var btn2: Control = _tab_buttons[tab]
		var label: String = Messages.t(loc, "game.logTitle" if tab == "story" else "chat.title")
		var is_active: bool = tab == active
		btn2.configure(label, 30, "display", Paint.INK_RED if is_active else Color(Paint.INK, 0.55), false, Paint.INK_RED if is_active else Paint.INK)
		btn2.active = is_active
		btn2.underline_hover = not is_active
		var w := Paint.text_width(label, 30, "display")
		btn2.position = Vector2(x - 10.0, 30.0)
		btn2.size = Vector2(w + 20.0, 56.0)
		x += w + 42.0
	# Close
	_close_button.configure(Messages.t(loc, "chat.close"), 22, "hud", Paint.INK_SEPIA, false, Paint.INK_RED)
	_close_button.underline_hover = false
	var cw := Paint.text_width(Messages.t(loc, "chat.close"), 22, "hud") + 24.0
	_close_button.position = Vector2(536.0 - 38.0 - cw, 32.0)
	_close_button.size = Vector2(cw, 46.0)
	# Body
	var is_chat: bool = active == "chat"
	_scroll.position = Vector2(32.0, 110.0)
	_scroll.size = Vector2(472.0, 1032.0 - 110.0 - (100.0 if is_chat else 40.0))
	_list.add_theme_constant_override("separation", 16 if is_chat else 14)
	_chat_input.visible = is_chat
	_send.visible = is_chat
	if is_chat:
		_chat_input.position = Vector2(36.0, 946.0)
		_chat_input.size = Vector2(366.0, 52.0)
		_chat_input.placeholder_text = Messages.t(loc, "chat.placeholder")
		_send.configure(Messages.t(loc, "chat.send"), 26, "display", Paint.INK_RED, false, INK_HOVER)
		_send.underline_hover = false
		var sw := maxf(100.0, Paint.text_width(Messages.t(loc, "chat.send"), 26, "display") + 32.0)
		_send.position = Vector2(536.0 - 38.0 - sw, 940.0)
		_send.size = Vector2(sw, 62.0)
	queue_redraw()

func _refresh_content() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	if active == "story":
		if _story_lines.is_empty():
			_list.add_child(_text_label(Messages.t(_locale, "game.logEmpty"), Color(Paint.INK, 0.6), 22))
		else:
			for i in _story_lines.size():
				var col: Color = Paint.INK_RED if i == 0 else Color(Paint.INK, 0.92 if i < 3 else 0.72)
				_list.add_child(_text_label(str(_story_lines[i]), col, 22))
		_scroll.scroll_vertical = 0
	else:
		if _chat_messages.is_empty():
			_list.add_child(_text_label(Messages.t(_locale, "chat.empty"), Color(Paint.INK, 0.6), 22))
		else:
			for raw in _chat_messages:
				var box := VBoxContainer.new()
				box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				box.add_theme_constant_override("separation", 2)
				var from_id := str(_field(raw, "from"))
				var name_text: String = Messages.t(_locale, "common.you") if from_id == _self_id else str(_field(raw, "name"))
				box.add_child(_text_label(name_text, Paint.INK_SEPIA, 16))
				var msg_color: Color = Paint.INK_RED if from_id == _self_id else Paint.INK
				box.add_child(_text_label(str(_field(raw, "text")), msg_color, 23))
				_list.add_child(box)
		call_deferred("_scroll_chat_bottom")

static func _field(raw: Variant, key: String) -> Variant:
	if raw is Dictionary:
		return raw.get(key, "")
	return raw.get(key) if raw != null else ""

func _text_label(text_value: String, color: Color, font_size: int) -> Label:
	var label := Label.new()
	label.text = text_value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_override("font", Paint.hud_font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _scroll_chat_bottom() -> void:
	if _scroll != null:
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)

func _draw() -> void:
	Paint.parchment(self, Vector2(268, 516), Vector2(536, 1032), 0.0, true)
	draw_line(Vector2(38, 96), Vector2(498, 96), Color(Paint.INK_SEPIA, 0.35), 1.0)
	if active == "chat":
		draw_line(Vector2(36, 996), Vector2(412, 996), Color(Paint.INK_SEPIA, 0.55), 1.5)

func _on_tab_pressed(tab: String) -> void:
	if not _tabs.has(tab):
		return
	if active != tab:
		active = tab
		_layout()
		_refresh_content()
	tab_selected.emit(tab)

func _on_chat_input_submitted(_text: String) -> void:
	_on_send()

func _on_send() -> void:
	var trimmed := _chat_input.text.strip_edges()
	if trimmed == "":
		return
	_chat_input.text = ""
	chat_submitted.emit(trimmed)
	if is_inside_tree() and _chat_input != null:
		_chat_input.grab_focus()
