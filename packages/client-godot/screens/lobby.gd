## Lobby screen (ticket 08): room code + copy/invite text, card-back seat
## placeholders filling in seat order (names, robot markers, self highlight),
## status, Start with robots, and Leave. Pure view over `Session`; the engine
## dealing a round (`phase === 'round'`) is what transitions the app shell to
## the Game screen — no navigation event.
extends Control

const Messages = preload("res://game/messages.gd")
const Palette = preload("res://theme/palette.gd")

const LOCALE := "en"

var session = null
var _initialized := false
var _seats_signature := ""
var _copied_timer: SceneTreeTimer = null

var _title: Label
var _tagline: Label
var _invite_label: Label
var _copy_code_button: Button
var _copy_invite_button: Button
var _seats_row: HBoxContainer
var _status_label: Label
var _start_robots_button: Button
var _leave_button: Button
var _error_banner: Button

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_title = %RoomTitle
	_tagline = %Tagline
	_invite_label = %InviteLabel
	_copy_code_button = %CopyCodeButton
	_copy_invite_button = %CopyInviteButton
	_seats_row = %SeatsRow
	_status_label = %StatusLabel
	_start_robots_button = %StartRobotsButton
	_leave_button = %LeaveButton
	_error_banner = %ErrorBanner
	_copy_code_button.pressed.connect(_on_copy_code)
	_copy_invite_button.pressed.connect(_on_copy_invite)
	_start_robots_button.pressed.connect(_on_start_with_robots)
	_leave_button.pressed.connect(_on_leave)
	_error_banner.pressed.connect(_on_error_banner_pressed)
	_set_static_texts()
	if session != null:
		_refresh()

func bind(p_session) -> void:
	_ensure_initialized()
	if session != null and session.changed.is_connected(_refresh):
		session.changed.disconnect(_refresh)
	session = p_session
	if session == null:
		return
	session.changed.connect(_refresh)
	_refresh()

func _set_static_texts() -> void:
	_tagline.text = Messages.t(LOCALE, "lobby.tagline")
	_copy_code_button.text = Messages.t(LOCALE, "lobby.copyCode")
	_copy_invite_button.text = Messages.t(LOCALE, "lobby.copyInvite")
	_start_robots_button.text = Messages.t(LOCALE, "lobby.startRobots")
	_leave_button.text = Messages.t(LOCALE, "lobby.leaveGame")

## Derive the shareable web invite URL from the configured WebSocket URL.
static func invite_url(server_url: String, room_code: String) -> String:
	var base := server_url.strip_edges()
	if base.begins_with("wss://"):
		base = "https://" + base.substr(6)
	elif base.begins_with("ws://"):
		base = "http://" + base.substr(5)
	var scheme_end := base.find("://")
	if scheme_end != -1:
		var slash := base.find("/", scheme_end + 3)
		if slash != -1:
			base = base.substr(0, slash)
	return "%s/?room=%s" % [base, room_code]

static func invite_text(server_url: String, room_code: String) -> String:
	var url := invite_url(server_url, room_code)
	if url == "" or room_code == "":
		return Messages.t(LOCALE, "lobby.inviteUnavailable", {"code": room_code})
	return Messages.t(LOCALE, "lobby.inviteText", {"code": room_code, "url": url})

func _refresh() -> void:
	if session == null:
		return
	var view = session.view
	if view == null:
		return
	_title.text = Messages.t(LOCALE, "lobby.room", {"code": view.room_code})
	_invite_label.text = invite_text(session.server_url, view.room_code)
	var banner_text := ""
	var wire_error: Variant = session.error
	if wire_error != null and typeof(wire_error) == TYPE_DICTIONARY:
		banner_text = Messages.t_code(LOCALE, str(wire_error["code"]), wire_error.get("params", {}))
	elif session.connection_error != "":
		banner_text = session.connection_error
	_error_banner.text = banner_text
	_error_banner.visible = banner_text != ""
	var has_empty: bool = view.players.size() < view.capacity
	if has_empty:
		_status_label.text = Messages.t(LOCALE, "lobby.statusWaiting", {
			"seated": view.players.size(),
			"capacity": view.capacity,
		})
	else:
		_status_label.text = Messages.t(LOCALE, "lobby.statusStarting", {
			"seated": view.players.size(),
			"capacity": view.capacity,
		})
	_start_robots_button.visible = view.phase == "lobby" and has_empty
	_start_robots_button.disabled = not (session.status == "open" and view.phase == "lobby" and has_empty)
	_leave_button.disabled = session.status != "open"
	_refresh_seats(view)

func _refresh_seats(view) -> void:
	var signature := "%s|%s|" % [view.room_code, session.self_id]
	for player in view.players:
		signature += "%s:%s:%s:%s;" % [player.id, player.name, player.robot, session.away.has(player.id)]
	signature += "cap:%d" % view.capacity
	if signature == _seats_signature:
		return
	_seats_signature = signature
	for child in _seats_row.get_children():
		_seats_row.remove_child(child)
		child.queue_free()
	for i in view.capacity:
		var player = view.players[i] if i < view.players.size() else null
		_seats_row.add_child(_seat_panel(player))

func _seat_panel(player) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(260, 340)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var is_self: bool = player != null and player.id == session.self_id
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.OXBLOOD if is_self else Palette.WALNUT
	box.border_color = Palette.GOLD
	box.border_width_left = 4 if is_self else 2
	box.border_width_top = 4 if is_self else 2
	box.border_width_right = 4 if is_self else 2
	box.border_width_bottom = 4 if is_self else 2
	box.corner_radius_top_left = 10
	box.corner_radius_top_right = 10
	box.corner_radius_bottom_left = 10
	box.corner_radius_bottom_right = 10
	box.content_margin_left = 16
	box.content_margin_top = 16
	box.content_margin_right = 16
	box.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", box)
	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)
	if player == null:
		var back := TextureRect.new()
		back.texture = load("res://assets/cards/back-light.png")
		back.custom_minimum_size = Vector2(0, 220)
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		vbox.add_child(back)
		var waiting := Label.new()
		waiting.text = Messages.t(LOCALE, "lobby.waiting")
		waiting.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		waiting.modulate = Color(1, 1, 1, 0.65)
		vbox.add_child(waiting)
		return panel
	var name_label := Label.new()
	name_label.text = player.name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 28)
	vbox.add_child(name_label)
	var badges := HBoxContainer.new()
	badges.alignment = BoxContainer.ALIGNMENT_CENTER
	badges.add_theme_constant_override("separation", 8)
	vbox.add_child(badges)
	if is_self:
		badges.add_child(_badge(Messages.t(LOCALE, "lobby.you"), Palette.WAX_SEAL))
	if player.robot:
		badges.add_child(_badge(Messages.t(LOCALE, "table.robot"), Palette.WALNUT))
	if session.away.has(player.id):
		badges.add_child(_badge(Messages.t(LOCALE, "lobby.reconnecting"), Palette.OXBLOOD))
	return panel

func _badge(text: String, background: Color) -> PanelContainer:
	var badge := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = background
	box.border_color = Palette.GOLD
	box.border_width_left = 1
	box.border_width_top = 1
	box.border_width_right = 1
	box.border_width_bottom = 1
	box.corner_radius_top_left = 6
	box.corner_radius_top_right = 6
	box.corner_radius_bottom_left = 6
	box.corner_radius_bottom_right = 6
	box.content_margin_left = 8
	box.content_margin_right = 8
	badge.add_theme_stylebox_override("panel", box)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 16)
	badge.add_child(label)
	return badge

# ---------------------------------------------------------------------------
# Actions
# ---------------------------------------------------------------------------

func _on_copy_code() -> void:
	if session == null or session.view == null:
		return
	DisplayServer.clipboard_set(session.view.room_code)
	_flash_copied(_copy_code_button)

func _on_copy_invite() -> void:
	if session == null or session.view == null:
		return
	DisplayServer.clipboard_set(invite_url(session.server_url, session.view.room_code))
	_flash_copied(_copy_invite_button)

func _flash_copied(button: Button) -> void:
	_copy_code_button.text = Messages.t(LOCALE, "lobby.copyCode")
	_copy_invite_button.text = Messages.t(LOCALE, "lobby.copyInvite")
	button.text = Messages.t(LOCALE, "lobby.copied")
	_copied_timer = get_tree().create_timer(2.0)
	_copied_timer.timeout.connect(_reset_copied_labels)

func _reset_copied_labels() -> void:
	if not is_instance_valid(_copy_code_button) or not is_instance_valid(_copy_invite_button):
		return
	_copy_code_button.text = Messages.t(LOCALE, "lobby.copyCode")
	_copy_invite_button.text = Messages.t(LOCALE, "lobby.copyInvite")

func _on_start_with_robots() -> void:
	if session != null:
		session.start_with_robots()

func _on_leave() -> void:
	if session != null:
		session.leave()

func _on_error_banner_pressed() -> void:
	if session != null:
		session.clear_error()
