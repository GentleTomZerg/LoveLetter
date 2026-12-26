## Home screen (ticket 07): logo, name, server URL, create/join, live open-room
## directory, error banner, and the reduced-motion toggle.
##
## Pure view over a `Session`: it never touches the transport itself. Every
## control writes through the session and the screen redraws on `changed`;
## `_syncing` guards the programmatic control updates from echoing back.
extends Control

const Messages = preload("res://game/messages.gd")
const CourtStyle = preload("res://theme/court_style.gd")
const Palette = preload("res://theme/palette.gd")
const NetScript = preload("res://net/net.gd")

const LOCALE := Messages.DEFAULT_LOCALE

var session = null
var _syncing := false
var _initialized := false
var _rooms_signature := ""
var _room_buttons: Array = []

var _tagline: Label
var _server_url_label: Label
var _server_url_edit: LineEdit
var _reduced_motion: CheckButton
var _name_label: Label
var _name_edit: LineEdit
var _status_label: Label
var _retry_button: Button
var _error_banner: Button
var _room_closed_panel: PanelContainer
var _room_closed_label: Label
var _back_home_button: Button
var _start_title: Label
var _players_label: Label
var _capacity_option: OptionButton
var _create_button: Button
var _join_title: Label
var _open_tables_label: Label
var _room_list_scroll: ScrollContainer
var _room_list: VBoxContainer
var _no_rooms_label: Label
var _code_toggle: Button
var _code_row: HBoxContainer
var _code_edit: LineEdit
var _join_button: Button

func _ready() -> void:
	_ensure_initialized()

## Assign the scene nodes and wire the controls once. `bind` also calls this so
## a caller (or a headless test) can bind an instantiated scene before it has
## entered the tree.
func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_tagline = %Tagline
	_server_url_label = %ServerUrlLabel
	_server_url_edit = %ServerUrlEdit
	_reduced_motion = %ReducedMotion
	_name_label = %NameLabel
	_name_edit = %NameEdit
	_status_label = %StatusLabel
	_retry_button = %RetryButton
	_error_banner = %ErrorBanner
	_room_closed_panel = %RoomClosedPanel
	_room_closed_label = %RoomClosedLabel
	_back_home_button = %BackHomeButton
	_start_title = %StartTitle
	_players_label = %PlayersLabel
	_capacity_option = %CapacityOption
	_create_button = %CreateButton
	_join_title = %JoinTitle
	_open_tables_label = %OpenTablesLabel
	_room_list_scroll = %RoomListScroll
	_room_list = %RoomList
	_no_rooms_label = %NoRoomsLabel
	_code_toggle = %CodeToggle
	_code_row = %CodeRow
	_code_edit = %CodeEdit
	_join_button = %JoinButton
	_set_static_texts()
	_style_surfaces()
	_capacity_option.clear()
	_capacity_option.add_item("2")
	_capacity_option.add_item("3")
	_capacity_option.add_item("4")
	_capacity_option.select(0)
	_code_row.visible = false
	_name_edit.text_changed.connect(_on_name_changed)
	_server_url_edit.text_submitted.connect(_on_server_url_submitted)
	_server_url_edit.focus_exited.connect(_on_server_url_focus_exited)
	_reduced_motion.toggled.connect(_on_reduced_motion_toggled)
	_create_button.pressed.connect(_on_create_pressed)
	_join_button.pressed.connect(_on_join_pressed)
	_code_toggle.pressed.connect(_on_code_toggle_pressed)
	_code_edit.text_changed.connect(_on_code_changed)
	_retry_button.pressed.connect(_on_retry_pressed)
	_error_banner.pressed.connect(_on_error_banner_pressed)
	_back_home_button.pressed.connect(_on_back_home_pressed)
	if session != null:
		_refresh()

## Attach the session whose state this screen renders. Safe to call once after
## the node is in the tree.
func bind(p_session) -> void:
	_ensure_initialized()
	if session != null and session.changed.is_connected(_refresh):
		session.changed.disconnect(_refresh)
	session = p_session
	if session == null:
		return
	session.changed.connect(_refresh)
	_server_url_edit.text = session.server_url
	_refresh()

# ---------------------------------------------------------------------------
# Rendering
# ---------------------------------------------------------------------------

func _set_static_texts() -> void:
	_tagline.text = Messages.t(LOCALE, "home.tagline")
	_server_url_label.text = Messages.t(LOCALE, "home.serverUrl")
	_server_url_edit.placeholder_text = Messages.t(LOCALE, "home.serverUrlPlaceholder")
	_reduced_motion.text = Messages.t(LOCALE, "home.reducedMotion")
	_name_label.text = Messages.t(LOCALE, "home.yourName")
	_name_edit.placeholder_text = Messages.t(LOCALE, "home.namePlaceholder")
	_start_title.text = Messages.t(LOCALE, "home.startCard")
	_players_label.text = Messages.t(LOCALE, "home.players")
	_create_button.text = Messages.t(LOCALE, "home.createRoom")
	_join_title.text = Messages.t(LOCALE, "home.joinCard")
	_open_tables_label.text = Messages.t(LOCALE, "home.openTables")
	_no_rooms_label.text = Messages.t(LOCALE, "home.noOpenRooms")
	_code_toggle.text = Messages.t(LOCALE, "home.haveCode")
	_code_edit.placeholder_text = Messages.t(LOCALE, "home.roomCode")
	_join_button.text = Messages.t(LOCALE, "home.joinRoom")
	_retry_button.text = Messages.t(LOCALE, "app.retry")
	_back_home_button.text = Messages.t(LOCALE, "app.backHome")

func _style_surfaces() -> void:
	_tagline.add_theme_font_size_override("font_size", 24)
	_tagline.add_theme_color_override("font_color", CourtStyle.PARCHMENT_DIM)
	for card_path in ["Margin/Layout/CardsRow/StartCard", "Margin/Layout/CardsRow/JoinCard"]:
		var card = get_node_or_null(card_path)
		if card is PanelContainer:
			CourtStyle.apply_panel(card, Color(0.08, 0.03, 0.037, 0.86), Palette.GOLD, 2, 18, 18, 24, 20)
	CourtStyle.apply_panel(_room_closed_panel, Color("#1b0b10"), Palette.GOLD, 2, 16, 14, 22, 18)
	CourtStyle.apply_panel(_error_banner, Color("#4a1216"), CourtStyle.GOLD_BRIGHT, 2, 12, 8, 16, 10)
	CourtStyle.style_button(_create_button, "primary")
	CourtStyle.style_button(_join_button, "primary")
	CourtStyle.style_button(_retry_button, "primary")
	CourtStyle.style_button(_code_toggle, "ghost")
	CourtStyle.style_button(_back_home_button, "ghost")
	CourtStyle.style_input(_server_url_edit)
	CourtStyle.style_input(_name_edit)
	CourtStyle.style_input(_code_edit)
	for title in [_start_title, _join_title]:
		title.add_theme_font_override("font", load("res://assets/fonts/CinzelDecorative-Bold.ttf"))
		title.add_theme_font_size_override("font_size", 34)
		title.add_theme_color_override("font_color", Palette.GOLD)
	for label in [_name_label, _server_url_label, _players_label, _open_tables_label]:
		label.add_theme_font_size_override("font_size", 21)
		label.add_theme_color_override("font_color", CourtStyle.PARCHMENT_DIM)
	_open_tables_label.add_theme_color_override("font_color", Palette.GOLD)
	_reduced_motion.add_theme_font_size_override("font_size", 20)
	_no_rooms_label.add_theme_font_size_override("font_size", 20)
	_no_rooms_label.add_theme_color_override("font_color", CourtStyle.PARCHMENT_DIM)
	_status_label.add_theme_font_size_override("font_size", 21)
	_room_closed_label.add_theme_font_size_override("font_size", 22)
	_room_list_scroll.add_theme_constant_override("separation", 6)
	_tagline.add_theme_color_override("font_color", CourtStyle.PARCHMENT_DIM)


func _refresh() -> void:
	if session == null:
		return
	_syncing = true
	if _name_edit.text != session.player_name:
		_name_edit.text = session.player_name
	_reduced_motion.button_pressed = session.reduced_motion

	var banner_text: String = Messages.error_text(LOCALE, session.error, session.connection_error)
	_error_banner.text = banner_text
	_error_banner.visible = banner_text != ""

	var closed: Variant = session.room_closed
	_room_closed_panel.visible = closed != null
	if closed != null and typeof(closed) == TYPE_DICTIONARY:
		_room_closed_label.text = Messages.t_code(LOCALE, str(closed["code"]), closed.get("params", {}))
	else:
		_room_closed_label.text = ""

	var open: bool = session.status == "open"
	_status_label.visible = not open
	_retry_button.visible = session.status == "closed"
	if session.status == "connecting":
		_status_label.text = Messages.t(LOCALE, "app.connecting")
	elif session.status == "closed":
		_status_label.text = Messages.t(LOCALE, "app.connectionLostDesktop")
	else:
		_status_label.text = ""

	var closed_blocking: bool = closed != null
	var name_ok: bool = session.player_name.strip_edges() != ""
	var can_join: bool = open and not closed_blocking and name_ok
	_create_button.disabled = not (can_join)
	_join_button.disabled = not (can_join and _code_edit.text.strip_edges() != "")
	_name_edit.editable = not closed_blocking
	_server_url_edit.editable = not closed_blocking
	_refresh_rooms(can_join)
	_syncing = false

func _refresh_rooms(can_join: bool) -> void:
	var signature := ""
	for room in session.rooms:
		signature += "%s|%s|%d|%d;" % [room.code, ",".join(PackedStringArray(room.names)), room.seated, room.capacity]
	if signature != _rooms_signature:
		_rooms_signature = signature
		for child in _room_list.get_children():
			_room_list.remove_child(child)
			child.queue_free()
		_room_buttons.clear()
		for room in session.rooms:
			var names_text := " · ".join(PackedStringArray(room.names))
			var button := Button.new()
			button.text = "%s   %s   %d/%d" % [names_text, room.code, room.seated, room.capacity]
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			CourtStyle.style_button(button, "ghost")
			button.add_theme_font_size_override("font_size", 19)
			button.pressed.connect(_on_room_pressed.bind(room.code))
			_room_list.add_child(button)
			_room_buttons.append(button)
	_room_list_scroll.visible = not session.rooms.is_empty()
	_no_rooms_label.visible = session.rooms.is_empty()
	for button in _room_buttons:
		button.disabled = not can_join

# ---------------------------------------------------------------------------
# Control handlers
# ---------------------------------------------------------------------------

func _on_name_changed(new_text: String) -> void:
	if _syncing or session == null:
		return
	session.set_player_name(new_text)

func _on_server_url_submitted(_text: String) -> void:
	_commit_server_url()

func _on_server_url_focus_exited() -> void:
	_commit_server_url()

func _commit_server_url() -> void:
	if session == null:
		return
	var normalized := NetScript.normalize_url(_server_url_edit.text)
	if normalized == session.server_url:
		_server_url_edit.text = normalized
		return
	if session.set_server_url(_server_url_edit.text):
		_server_url_edit.text = session.server_url

func _on_reduced_motion_toggled(pressed: bool) -> void:
	if _syncing or session == null:
		return
	session.set_reduced_motion(pressed)

func _on_create_pressed() -> void:
	if session == null:
		return
	_commit_server_url()
	if session.status != "open":
		return
	session.create_room(_capacity_option.selected + 2)

func _on_join_pressed() -> void:
	if session == null:
		return
	_commit_server_url()
	if session.status != "open":
		return
	session.join_room(_code_edit.text)

func _on_room_pressed(code: String) -> void:
	if session == null:
		return
	_commit_server_url()
	if session.status != "open":
		return
	session.join_room(code)

func _on_code_toggle_pressed() -> void:
	_code_row.visible = not _code_row.visible
	_code_toggle.text = Messages.t(LOCALE, "home.hideCode" if _code_row.visible else "home.haveCode")

func _on_code_changed(new_text: String) -> void:
	var upper := new_text.to_upper()
	if upper != new_text:
		var caret := _code_edit.caret_column
		_code_edit.text = upper
		_code_edit.caret_column = caret
	if session == null:
		return
	var can_join: bool = session.status == "open" and session.room_closed == null and session.player_name.strip_edges() != ""
	_join_button.disabled = not (can_join and _code_edit.text.strip_edges() != "")

func _on_retry_pressed() -> void:
	if session != null:
		session.reconnect()

func _on_error_banner_pressed() -> void:
	if session != null:
		session.clear_error()

func _on_back_home_pressed() -> void:
	if session != null:
		session.go_home()
