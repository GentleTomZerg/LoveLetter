## Home — the "table before the deal" foyer: rose hero, calling-card name,
## seal-chip capacity picker, wax-seal Create, live open-table place cards and
## a four-slot room-code plaque. Quiet inscriptions and wax seals only — no
## panel borders, no dropdowns, no checkboxes. Settings (server URL, reduced
## motion, language) live on a parchment sheet behind the top-right Settings
## inscription. Bilingual EN / 简体中文.
extends Control

const Paint = preload("res://theme/table_paint.gd")
const Palette = preload("res://theme/palette.gd")
const Messages = preload("res://game/messages.gd")
const NetScript = preload("res://net/net.gd")
const HeroArt = preload("res://theme/hero_art.gd")
const LitButton = preload("res://theme/lit_button.gd")
const SealButton = preload("res://theme/seal_button.gd")
const CodeEntry = preload("res://theme/code_entry.gd")
const SettingsSheet = preload("res://screens/settings_sheet.gd")
const VerdictBackdrop = preload("res://theme/verdict_backdrop.gd")

const CX_LEFT := 520.0
const CX_RIGHT := 1320.0
const CAPACITIES := [2, 3, 4]

var session = null
var _built := false
var _locale := "en"
var _rooms_signature = null
var _capacity := 2

var hero: Control
var name_edit: LineEdit
var capacity_buttons: Dictionary = {}
var create_button: Control
var room_list_scroll: ScrollContainer
var room_list: VBoxContainer
var no_rooms_label: Label
var code_entry: Control
var join_button: Control
var lang_button: Control
var settings_button: Control
var error_banner: Button
var status_label: Label
var retry_button: Control
var settings_sheet: Control
var room_closed_overlay: Control
var room_closed_label: Label
var back_home_button: Control

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if _built:
		return
	_built = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Hero art (rose + wordmark)
	hero = HeroArt.new()
	hero.position = Vector2(300, 86)
	hero.size = Vector2(440, 286)
	add_child(hero)
	# Name calling card
	name_edit = LineEdit.new()
	name_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_edit.max_length = 24
	for state in ["normal", "focus", "read_only"]:
		name_edit.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	name_edit.add_theme_font_override("font", Paint.display_font())
	name_edit.add_theme_font_size_override("font_size", 42)
	name_edit.add_theme_color_override("font_color", Palette.PARCHMENT)
	name_edit.add_theme_color_override("font_focus_color", Paint.GOLD_BRIGHT)
	name_edit.add_theme_color_override("font_selected_color", Palette.PARCHMENT)
	name_edit.add_theme_color_override("font_placeholder_color", Color(Paint.PARCHMENT_DIM, 0.55))
	name_edit.add_theme_color_override("caret_color", Paint.GOLD_BRIGHT)
	name_edit.add_theme_color_override("selection_color", Color(Palette.WAX_SEAL, 0.4))
	name_edit.position = Vector2(CX_LEFT - 200, 474)
	name_edit.size = Vector2(400, 66)
	name_edit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	name_edit.text_changed.connect(_on_name_changed)
	name_edit.text_submitted.connect(func(_t): name_edit.release_focus())
	name_edit.focus_entered.connect(queue_redraw)
	name_edit.focus_exited.connect(queue_redraw)
	name_edit.mouse_entered.connect(queue_redraw)
	name_edit.mouse_exited.connect(queue_redraw)
	add_child(name_edit)
	# Capacity seal chips
	for n in CAPACITIES:
		var chip := Button.new()
		chip.name = "Capacity%d" % n
		chip.text = str(n)
		chip.focus_mode = Control.FOCUS_ALL
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		chip.add_theme_font_override("font", Paint.display_font())
		chip.add_theme_font_size_override("font_size", 24)
		chip.position = Vector2(CX_LEFT + (n - 3) * 92.0 - 28.0, 626)
		chip.size = Vector2(56, 56)
		chip.pressed.connect(_on_capacity_pressed.bind(n))
		add_child(chip)
		capacity_buttons[n] = chip
	# Create room (wax seal primary)
	create_button = SealButton.new()
	add_child(create_button)
	create_button.pressed.connect(_on_create_pressed)
	# Open tables directory
	room_list_scroll = ScrollContainer.new()
	room_list_scroll.position = Vector2(CX_RIGHT - 360, 200)
	room_list_scroll.size = Vector2(720, 304)
	room_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	room_list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(room_list_scroll)
	room_list = VBoxContainer.new()
	room_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_list.add_theme_constant_override("separation", 0)
	room_list_scroll.add_child(room_list)
	no_rooms_label = Label.new()
	no_rooms_label.position = Vector2(CX_RIGHT - 360, 260)
	no_rooms_label.size = Vector2(720, 52)
	no_rooms_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	no_rooms_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	no_rooms_label.add_theme_font_override("font", Paint.hud_font())
	no_rooms_label.add_theme_font_size_override("font_size", 20)
	no_rooms_label.add_theme_color_override("font_color", Paint.PARCHMENT_DIM)
	add_child(no_rooms_label)
	# Room code plaque + Join
	code_entry = CodeEntry.new()
	code_entry.position = Vector2(CX_RIGHT - 150, 578)
	code_entry.size = Vector2(300, 68)
	code_entry.text_changed.connect(_on_code_changed)
	code_entry.submitted.connect(_on_code_submitted)
	add_child(code_entry)
	join_button = LitButton.new()
	add_child(join_button)
	join_button.pressed.connect(_on_join_pressed)
	# Top-right quiet inscriptions
	lang_button = LitButton.new()
	add_child(lang_button)
	lang_button.pressed.connect(_on_lang_pressed)
	settings_button = LitButton.new()
	add_child(settings_button)
	settings_button.pressed.connect(_on_settings_pressed)
	# Error banner (quiet red inscription)
	error_banner = Button.new()
	error_banner.flat = true
	error_banner.focus_mode = Control.FOCUS_ALL
	error_banner.position = Vector2(460, 84)
	error_banner.size = Vector2(1000, 44)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		error_banner.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	error_banner.add_theme_font_override("font", Paint.hud_font())
	error_banner.add_theme_font_size_override("font_size", 21)
	error_banner.add_theme_color_override("font_color", Color("#ffd9d9"))
	error_banner.add_theme_color_override("font_hover_color", Color("#ffffff"))
	error_banner.add_theme_color_override("font_pressed_color", Color("#ffffff"))
	error_banner.add_theme_color_override("font_focus_color", Color("#ffffff"))
	error_banner.add_theme_color_override("font_outline_color", Color("#160709"))
	error_banner.add_theme_constant_override("outline_size", 5)
	error_banner.visible = false
	error_banner.pressed.connect(_on_error_banner_pressed)
	add_child(error_banner)
	# Status + Reconnect
	status_label = Label.new()
	status_label.position = Vector2(560, 33)
	status_label.size = Vector2(520, 40)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.add_theme_font_override("font", Paint.hud_font())
	status_label.add_theme_font_size_override("font_size", 20)
	status_label.add_theme_color_override("font_color", Paint.PARCHMENT_DIM)
	add_child(status_label)
	retry_button = LitButton.new()
	add_child(retry_button)
	retry_button.pressed.connect(_on_retry_pressed)
	# Settings sheet (parchment overlay)
	settings_sheet = SettingsSheet.new()
	add_child(settings_sheet)
	settings_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_sheet.visible = false
	settings_sheet.closed.connect(func(): settings_sheet.visible = false; queue_redraw())
	# Room-closed notice letter
	room_closed_overlay = Control.new()
	room_closed_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	room_closed_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	room_closed_overlay.visible = false
	add_child(room_closed_overlay)
	var backdrop: Control = VerdictBackdrop.new()
	backdrop.letter = true
	room_closed_overlay.add_child(backdrop)
	room_closed_label = Label.new()
	room_closed_label.position = Vector2(650, 350)
	room_closed_label.size = Vector2(620, 120)
	room_closed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	room_closed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	room_closed_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	room_closed_label.add_theme_font_override("font", Paint.hud_font())
	room_closed_label.add_theme_font_size_override("font_size", 28)
	room_closed_label.add_theme_color_override("font_color", Paint.INK)
	room_closed_overlay.add_child(room_closed_label)
	back_home_button = SealButton.new()
	room_closed_overlay.add_child(back_home_button)
	back_home_button.pressed.connect(_on_back_home_pressed)
	# Initial texts / counters
	_refresh()

func _process(_delta: float) -> void:
	if visible and _built:
		queue_redraw()

func bind(p_session) -> void:
	_ensure_initialized()
	if session != null and session.changed.is_connected(_refresh):
		session.changed.disconnect(_refresh)
	session = p_session
	if session == null:
		return
	settings_sheet.bind(session)
	session.changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	if session == null or not _built:
		return
	var loc: String = session.locale
	var locale_changed: bool = loc != _locale
	_locale = loc
	# Name field (do not fight the caret while typing)
	if name_edit.text != session.player_name:
		name_edit.text = session.player_name
	name_edit.placeholder_text = Messages.t(loc, "home.namePlaceholder")
	name_edit.editable = session.room_closed == null
	hero.animate = not session.reduced_motion
	# Locale-dependent static controls
	if locale_changed or create_button.text == "":
		create_button.configure(Messages.t(loc, "home.createRoom"), 30, 24.0)
		join_button.configure(Messages.t(loc, "home.joinRoom"), 28, "display", Palette.GOLD, true)
		lang_button.configure("EN" if loc == "en" else "中文", 22, "hud", Palette.GOLD, true)
		settings_button.configure(Messages.t(loc, "home.settings"), 22, "hud", Palette.GOLD, true)
		retry_button.configure(Messages.t(loc, "app.retry"), 21, "hud", Palette.GOLD, true)
		back_home_button.configure(Messages.t(loc, "app.backHome"), 28, 22.0)
	# Status
	status_label.text = ""
	status_label.visible = session.status != "open"
	if session.status == "connecting":
		status_label.text = Messages.t(loc, "app.connecting")
	elif session.status == "closed":
		status_label.text = Messages.t(loc, "app.connectionLostDesktop")
	retry_button.visible = session.status == "closed"
	# Error banner
	var banner_text: String = Messages.error_text(loc, session.error, session.connection_error)
	error_banner.text = banner_text
	error_banner.visible = banner_text != ""
	# Room closed letter
	var closed: Variant = session.room_closed
	room_closed_overlay.visible = closed != null
	if closed != null and typeof(closed) == TYPE_DICTIONARY:
		room_closed_label.text = Messages.t_code(loc, str(closed.get("code", "")), closed.get("params", {}))
	# Controls enable state
	var closed_blocking: bool = closed != null
	var open: bool = session.status == "open"
	var name_ok: bool = session.player_name.strip_edges() != ""
	var can_join: bool = open and not closed_blocking and name_ok
	create_button.disabled = not can_join
	code_entry.disabled = not can_join
	code_entry.visible = can_join
	join_button.disabled = not (can_join and code_entry.text.strip_edges() != "")
	_style_capacity_buttons()
	_layout_controls(loc)
	_refresh_rooms(can_join)
	queue_redraw()

func _layout_controls(loc: String) -> void:
	# Create button centered under the chips
	var cs: Vector2 = create_button.get_minimum_size()
	create_button.size = cs
	create_button.position = Vector2(CX_LEFT - cs.x * 0.5, 760.0 - cs.y * 0.5)
	# Join button centered under the code plaque
	var js: Vector2 = join_button.get_minimum_size()
	join_button.size = js
	join_button.position = Vector2(CX_RIGHT - js.x * 0.5, 706.0 - js.y * 0.5)
	# Top-right inscriptions, right-aligned
	var ss: Vector2 = settings_button.get_minimum_size()
	var ls: Vector2 = lang_button.get_minimum_size()
	settings_button.size = ss
	settings_button.position = Vector2(1880.0 - ss.x, 30.0)
	lang_button.size = ls
	lang_button.position = Vector2(settings_button.position.x - 12.0 - ls.x, 30.0)
	# Status + retry
	if retry_button.visible:
		var rs: Vector2 = retry_button.get_minimum_size()
		retry_button.size = rs
		retry_button.position = Vector2(1110.0, 40.0 - rs.y * 0.5)
		status_label.position = Vector2(540, 33)
		status_label.size = Vector2(620, 40)

func _style_capacity_buttons() -> void:
	for n in capacity_buttons.keys():
		var btn: Button = capacity_buttons[n]
		var selected: bool = int(n) == _capacity
		var normal := StyleBoxFlat.new()
		normal.bg_color = Color("#5a181d") if selected else Color("#2a1216")
		normal.border_color = Paint.GOLD_BRIGHT if selected else Color(Palette.GOLD, 0.55)
		normal.set_border_width_all(2 if selected else 1)
		normal.set_corner_radius_all(28)
		if selected:
			normal.shadow_color = Color(Palette.GOLD, 0.35)
			normal.shadow_size = 10
		var hover := normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color("#5a181d") if selected else Color("#3a171c")
		hover.border_color = Paint.GOLD_BRIGHT if selected else Palette.GOLD
		var pressed := normal.duplicate() as StyleBoxFlat
		pressed.bg_color = Color("#4a1418")
		var empty := StyleBoxEmpty.new()
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", pressed)
		btn.add_theme_stylebox_override("focus", empty)
		btn.add_theme_stylebox_override("disabled", normal)
		btn.add_theme_color_override("font_color", Color("#fff3d4") if selected else Paint.PARCHMENT_DIM)
		btn.add_theme_color_override("font_hover_color", Paint.GOLD_BRIGHT)
		btn.add_theme_color_override("font_pressed_color", Color("#fff3d4"))
		btn.add_theme_color_override("font_focus_color", Paint.GOLD_BRIGHT)

func _refresh_rooms(can_join: bool) -> void:
	var signature := ""
	for room in session.rooms:
		signature += "%s|%s|%d|%d;" % [room.code, ",".join(PackedStringArray(room.names)), room.seated, room.capacity]
	if signature == _rooms_signature:
		no_rooms_label.text = Messages.t(_locale, "home.noOpenRooms")
		for child in room_list.get_children():
			child.disabled = not can_join
		no_rooms_label.visible = session.rooms.is_empty()
		room_list_scroll.visible = not session.rooms.is_empty()
		return
	_rooms_signature = signature
	for child in room_list.get_children():
		room_list.remove_child(child)
		child.queue_free()
	for room in session.rooms:
		room_list.add_child(_make_room_row(room, can_join))
	no_rooms_label.text = Messages.t(_locale, "home.noOpenRooms")
	no_rooms_label.visible = session.rooms.is_empty()
	room_list_scroll.visible = not session.rooms.is_empty()

func _make_room_row(room, can_join: bool) -> Button:
	var row := Button.new()
	row.name = "Room_%s" % str(room.code)
	row.custom_minimum_size = Vector2(0, 84)
	row.focus_mode = Control.FOCUS_ALL
	row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	row.disabled = not can_join
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.border_color = Color(Palette.GOLD, 0.16)
	normal.border_width_bottom = 1
	normal.content_margin_left = 26
	normal.content_margin_right = 26
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(Palette.GOLD, 0.06)
	hover.border_color = Color(Palette.GOLD, 0.4)
	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(Palette.GOLD, 0.1)
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "pressed", "focus", "disabled"]:
		row.add_theme_stylebox_override(state, normal if state != "focus" else empty)
	row.add_theme_stylebox_override("hover", hover)
	row.add_theme_stylebox_override("pressed", pressed)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(margin)
	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(box)
	var code_label := Label.new()
	code_label.text = str(room.code)
	code_label.custom_minimum_size = Vector2(160, 0)
	code_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	code_label.add_theme_font_override("font", Paint.display_font())
	code_label.add_theme_font_size_override("font_size", 36)
	code_label.add_theme_color_override("font_color", Palette.GOLD)
	box.add_child(code_label)
	var names_text := " · ".join(PackedStringArray(room.names))
	var names_label := Label.new()
	names_label.text = names_text
	names_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	names_label.clip_text = true
	names_label.add_theme_font_override("font", Paint.hud_font())
	names_label.add_theme_font_size_override("font_size", 23)
	names_label.add_theme_color_override("font_color", Paint.PARCHMENT_DIM)
	box.add_child(names_label)
	var frac_label := Label.new()
	frac_label.text = "%d/%d" % [room.seated, room.capacity]
	frac_label.custom_minimum_size = Vector2(64, 0)
	frac_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	frac_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	frac_label.add_theme_font_override("font", Paint.hud_font())
	frac_label.add_theme_font_size_override("font_size", 21)
	frac_label.add_theme_color_override("font_color", Paint.PARCHMENT_DIM)
	box.add_child(frac_label)
	if can_join:
		row.mouse_entered.connect(func(): _tint_row(code_label, names_label, frac_label, true))
		row.mouse_exited.connect(func(): _tint_row(code_label, names_label, frac_label, false))
		row.pressed.connect(_on_room_pressed.bind(str(room.code)))
	return row

func _tint_row(code_label: Label, names_label: Label, frac_label: Label, hovered: bool) -> void:
	code_label.add_theme_color_override("font_color", Paint.GOLD_BRIGHT if hovered else Palette.GOLD)
	names_label.add_theme_color_override("font_color", Palette.PARCHMENT if hovered else Paint.PARCHMENT_DIM)
	frac_label.add_theme_color_override("font_color", Paint.GOLD_BRIGHT if hovered else Paint.PARCHMENT_DIM)

func _draw() -> void:
	if session == null:
		return
	var loc: String = session.locale
	# Left column: tagline, captions, name underline
	Paint.wrapped(self, Messages.t(loc, "home.tagline"), CX_LEFT, 352, 620, 22, Paint.PARCHMENT_DIM, "hud", "center", 1.4)
	Paint.text_c(self, Messages.t(loc, "home.yourName"), Vector2(CX_LEFT, 458), 18, Paint.GOLD_DIM, "hud")
	var name_lit: bool = name_edit.has_focus() or Rect2(320, 474, 400, 66).has_point(get_local_mouse_position())
	if name_lit:
		Paint.glow(self, Vector2(CX_LEFT, 512), 190, 44, Paint.GOLD_BRIGHT, 0.22)
	draw_line(Vector2(CX_LEFT - 170, 538), Vector2(CX_LEFT + 170, 538), Paint.GOLD_BRIGHT if name_lit else Color(Palette.GOLD, 0.5), 1.5, true)
	Paint.text_c(self, Messages.t(loc, "home.players"), Vector2(CX_LEFT, 606), 18, Paint.GOLD_DIM, "hud")
	# Right column: directory heading and code prompt
	Paint.text_c(self, Messages.t(loc, "home.openTables"), Vector2(CX_RIGHT, 170), 36, Palette.GOLD, "display")
	Paint.text_c(self, Messages.t(loc, "home.haveCode"), Vector2(CX_RIGHT, 560), 20, Paint.GOLD_DIM, "hud")

# ---------------------------------------------------------------------------
# Handlers
# ---------------------------------------------------------------------------

func _on_name_changed(new_text: String) -> void:
	if session == null:
		return
	session.set_player_name(new_text)

func _on_capacity_pressed(n: int) -> void:
	_capacity = n
	_style_capacity_buttons()
	queue_redraw()

func _on_create_pressed() -> void:
	if session == null:
		return
	if session.status != "open":
		return
	session.create_room(_capacity)

func _on_join_pressed() -> void:
	if session == null:
		return
	if session.status != "open":
		return
	session.join_room(str(code_entry.text))

func _on_code_changed(_text: String) -> void:
	if session == null:
		return
	var can_join: bool = session.status == "open" and session.room_closed == null and session.player_name.strip_edges() != ""
	join_button.disabled = not (can_join and code_entry.text.strip_edges() != "")

func _on_code_submitted(_text: String) -> void:
	if not join_button.disabled:
		_on_join_pressed()

func _on_room_pressed(code: String) -> void:
	if session == null:
		return
	if session.status != "open":
		return
	session.join_room(code)

func _on_lang_pressed() -> void:
	if session == null:
		return
	session.set_locale("zh" if session.locale == "en" else "en")

func _on_settings_pressed() -> void:
	settings_sheet.open()

func _on_error_banner_pressed() -> void:
	if session != null:
		session.clear_error()

func _on_retry_pressed() -> void:
	if session != null:
		session.reconnect()

func _on_back_home_pressed() -> void:
	if session != null:
		session.go_home()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if settings_sheet.visible:
			settings_sheet.close()
			get_viewport().set_input_as_handled()
