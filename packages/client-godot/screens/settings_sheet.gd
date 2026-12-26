## Parchment Settings sheet on Home: Server URL, Reduce motion, Narration
## speed, Music, Sound effects, Language. One diegetic note instead of a
## permanent browser-style settings form.
extends Control

signal closed

const Paint = preload("res://theme/table_paint.gd")
const Messages = preload("res://game/messages.gd")
const LitButton = preload("res://theme/lit_button.gd")
const CheckMark = preload("res://theme/check_mark.gd")
const NetScript = preload("res://net/net.gd")
const Prefs = preload("res://app/prefs.gd")

const SHEET_RECT := Rect2(600, 235, 720, 610)

var session = null
var _built := false
var _server_edit: LineEdit
var _reduced: Control
var _speed_slow: Control
var _speed_normal: Control
var _speed_fast: Control
var _music: Control
var _sfx: Control
var _lang_en: Control
var _lang_zh: Control
var _close: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_built()

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	_server_edit = LineEdit.new()
	_server_edit.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for state in ["normal", "focus", "read_only"]:
		_server_edit.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_server_edit.add_theme_font_override("font", Paint.hud_font())
	_server_edit.add_theme_font_size_override("font_size", 21)
	_server_edit.add_theme_color_override("font_color", Paint.INK_SEPIA)
	_server_edit.add_theme_color_override("font_selected_color", Paint.INK)
	_server_edit.add_theme_color_override("font_placeholder_color", Color(Paint.INK_SEPIA, 0.5))
	_server_edit.add_theme_color_override("caret_color", Paint.INK_RED)
	_server_edit.add_theme_color_override("selection_color", Color("#a11d1d", 0.28))
	_server_edit.position = Vector2(880, 362)
	_server_edit.size = Vector2(380, 40)
	_server_edit.text_submitted.connect(_on_url_submitted)
	_server_edit.focus_exited.connect(_commit_server_url)
	add_child(_server_edit)
	_reduced = CheckMark.new()
	_reduced.position = Vector2(1230, 450)
	_reduced.size = Vector2(30, 30)
	_reduced.toggled.connect(_on_reduced_toggled)
	add_child(_reduced)
	_speed_slow = LitButton.new()
	_speed_slow.name = "SpeedSlow"
	add_child(_speed_slow)
	_speed_slow.pressed.connect(func(): _set_speed(Prefs.SPEED_SLOW))
	_speed_normal = LitButton.new()
	_speed_normal.name = "SpeedNormal"
	add_child(_speed_normal)
	_speed_normal.pressed.connect(func(): _set_speed(Prefs.SPEED_NORMAL))
	_speed_fast = LitButton.new()
	_speed_fast.name = "SpeedFast"
	add_child(_speed_fast)
	_speed_fast.pressed.connect(func(): _set_speed(Prefs.SPEED_FAST))
	_music = CheckMark.new()
	_music.position = Vector2(1230, 562)
	_music.size = Vector2(30, 30)
	_music.toggled.connect(_on_music_toggled)
	add_child(_music)
	_sfx = CheckMark.new()
	_sfx.name = "SfxCheck"
	_sfx.position = Vector2(1230, 618)
	_sfx.size = Vector2(30, 30)
	_sfx.toggled.connect(_on_sfx_toggled)
	add_child(_sfx)
	_lang_en = LitButton.new()
	add_child(_lang_en)
	_lang_en.pressed.connect(func(): _set_locale("en"))
	_lang_zh = LitButton.new()
	add_child(_lang_zh)
	_lang_zh.pressed.connect(func(): _set_locale("zh"))
	_close = LitButton.new()
	add_child(_close)
	_close.pressed.connect(func(): _close_sheet())

func bind(p_session) -> void:
	_ensure_built()
	if session != null and session.changed.is_connected(_refresh):
		session.changed.disconnect(_refresh)
	session = p_session
	if session == null:
		return
	session.changed.connect(_refresh)
	_refresh()

func open() -> void:
	visible = true
	_refresh()

func close() -> void:
	if visible:
		visible = false
		closed.emit()

func _close_sheet() -> void:
	close()

func _refresh() -> void:
	if session == null or not _built:
		return
	_server_edit.text = session.server_url
	_reduced.checked = session.reduced_motion
	_music.checked = session.music_on
	_sfx.checked = session.sfx_on
	_layout()
	queue_redraw()

func _layout() -> void:
	if session == null:
		return
	var loc: String = session.locale
	var active_col: Color = Paint.INK_RED
	var idle_col: Color = Color(Paint.INK, 0.6)
	_lang_en.configure("EN", 22, "hud", active_col if loc == "en" else idle_col, false, active_col)
	_lang_zh.configure("中文", 22, "hud", active_col if loc == "zh" else idle_col, false, active_col)
	_lang_en.active = loc == "en"
	_lang_zh.active = loc == "zh"
	_lang_en.underline_hover = loc != "en"
	_lang_zh.underline_hover = loc != "zh"
	var w_zh := Paint.text_width("中文", 22, "hud") + 24.0
	var w_en := Paint.text_width("EN", 22, "hud") + 24.0
	_lang_zh.position = Vector2(1260.0 - w_zh, 682.0)
	_lang_zh.size = Vector2(w_zh, 44.0)
	_lang_en.position = Vector2(1260.0 - w_zh - 14.0 - w_en, 682.0)
	_lang_en.size = Vector2(w_en, 44.0)
	# Narration speed: three preset inscriptions right-aligned like Language.
	var speed := float(session.narration_speed)
	var sx := 1260.0
	sx = _layout_speed(_speed_fast, Messages.t(loc, "home.speedFast"),
		is_equal_approx(speed, Prefs.SPEED_FAST), sx)
	sx = _layout_speed(_speed_normal, Messages.t(loc, "home.speedNormal"),
		is_equal_approx(speed, Prefs.SPEED_NORMAL), sx)
	sx = _layout_speed(_speed_slow, Messages.t(loc, "home.speedSlow"),
		is_equal_approx(speed, Prefs.SPEED_SLOW), sx)
	var close_label: String = Messages.t(loc, "home.close")
	_close.configure(close_label, 26, "display", Paint.INK_SEPIA, false, Paint.INK_RED)
	_close.underline_hover = false
	var cw := Paint.text_width(close_label, 26, "display") + 48.0
	_close.position = Vector2(960.0 - cw * 0.5, 780.0)
	_close.size = Vector2(cw, 48.0)

func _layout_speed(button: Control, label: String, active: bool, right_x: float) -> float:
	var active_col: Color = Paint.INK_RED
	var idle_col: Color = Color(Paint.INK, 0.6)
	button.configure(label, 22, "hud", active_col if active else idle_col, false, active_col)
	button.active = active
	button.underline_hover = not active
	var w := Paint.text_width(label, 22, "hud") + 24.0
	button.size = Vector2(w, 44.0)
	button.position = Vector2(right_x - w, 504.0)
	return right_x - w - 14.0

func _on_url_submitted(_text: String) -> void:
	_commit_server_url()

func _on_reduced_toggled(checked: bool) -> void:
	if session != null:
		session.set_reduced_motion(checked)
	_refresh()

func _on_music_toggled(checked: bool) -> void:
	if session != null:
		session.set_music_on(checked)
	_refresh()

func _on_sfx_toggled(checked: bool) -> void:
	if session != null:
		session.set_sfx_on(checked)
	_refresh()

func _set_speed(value: float) -> void:
	if session != null:
		session.set_narration_speed(value)
	_refresh()

func _set_locale(value: String) -> void:
	if session != null:
		session.set_locale(value)
	_refresh()

func _commit_server_url() -> void:
	if session == null or not _built:
		return
	var normalized := NetScript.normalize_url(_server_edit.text)
	if normalized == session.server_url:
		_server_edit.text = normalized
		return
	if session.set_server_url(_server_edit.text):
		_server_edit.text = session.server_url
	else:
		_refresh()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not SHEET_RECT.has_point(event.position):
			_close_sheet()
			accept_event()

func _draw() -> void:
	if session == null:
		return
	var loc: String = session.locale
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0.02, 0.01, 0.015, 0.35))
	var sheet_size := Vector2(720, 610)
	Paint.parchment(self, Vector2(960, 540), sheet_size, -0.008, true)
	Paint.wax_seal(self, Vector2(960 + 360 - 66, 540 + 305 - 58), 34, "heart")
	Paint.text_c(self, Messages.t(loc, "home.settings"), Vector2(960, 302), 34, Paint.INK_RED, "display")
	var left := 660.0
	var right := 1260.0
	Paint.text_l(self, Messages.t(loc, "home.serverUrl"), Vector2(left, 390), 24, Paint.INK, "hud")
	draw_line(Vector2(left, 404), Vector2(right, 404), Color(Paint.INK_SEPIA, 0.45), 1.0)
	if session.connection_error != "":
		Paint.text_c(self, session.connection_error, Vector2(960, 432), 17, Paint.INK_RED, "hud")
	Paint.text_l(self, Messages.t(loc, "home.reducedMotion"), Vector2(left, 470), 24, Paint.INK, "hud")
	Paint.text_l(self, Messages.t(loc, "home.narrationSpeed"), Vector2(left, 526), 24, Paint.INK, "hud")
	Paint.text_l(self, Messages.t(loc, "home.music"), Vector2(left, 582), 24, Paint.INK, "hud")
	Paint.text_l(self, Messages.t(loc, "home.soundEffects"), Vector2(left, 638), 24, Paint.INK, "hud")
	Paint.text_l(self, Messages.t(loc, "home.language"), Vector2(left, 704), 24, Paint.INK, "hud")
	draw_line(Vector2(left, 736), Vector2(right - 190, 736), Color(Paint.INK_SEPIA, 0.25), 1.0)
