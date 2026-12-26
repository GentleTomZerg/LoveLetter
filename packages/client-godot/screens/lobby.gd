## Lobby — "the table before the deal". Room code inlaid in the felt at table
## centre, seats already at their game positions (empty seats are face-down
## card backs), copy-code / copy-invite inscriptions, status line, wax-seal
## Start with robots, quiet Leave / Chat inscriptions, and the shared chat
## drawer on the right. Bilingual EN / 简体中文.
extends Control

const Paint = preload("res://theme/table_paint.gd")
const Palette = preload("res://theme/palette.gd")
const SeatLayout = preload("res://theme/seat_layout.gd")
const Messages = preload("res://game/messages.gd")
const LitButton = preload("res://theme/lit_button.gd")
const SealButton = preload("res://theme/seal_button.gd")
const TableDrawer = preload("res://theme/table_drawer.gd")

var session = null
var _built := false
var _locale := "en"
var _seats_signature := ""
var _slots: Array = []
var _copied_button: Control = null
var _copied_timer: SceneTreeTimer = null

var seats: Control
var copy_code_button: Control
var copy_invite_button: Control
var status_label: Label
var start_robots_button: Control
var chat_toggle: Control
var leave_button: Control
var error_banner: Button
var drawer: Control

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if _built:
		return
	_built = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	seats = Control.new()
	seats.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	seats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(seats)
	# Copy actions
	copy_code_button = LitButton.new()
	add_child(copy_code_button)
	copy_code_button.pressed.connect(_on_copy_code)
	copy_invite_button = LitButton.new()
	add_child(copy_invite_button)
	copy_invite_button.pressed.connect(_on_copy_invite)
	# Status
	status_label = Label.new()
	status_label.position = Vector2(460, 768)
	status_label.size = Vector2(1000, 48)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.add_theme_font_override("font", Paint.hud_font())
	status_label.add_theme_font_size_override("font_size", 24)
	status_label.add_theme_color_override("font_color", Palette.PARCHMENT)
	status_label.add_theme_color_override("font_outline_color", Color("#160709"))
	status_label.add_theme_constant_override("outline_size", 6)
	add_child(status_label)
	# Start with robots (wax seal primary)
	start_robots_button = SealButton.new()
	add_child(start_robots_button)
	start_robots_button.pressed.connect(_on_start_with_robots)
	# Top-right quiet controls
	chat_toggle = LitButton.new()
	add_child(chat_toggle)
	chat_toggle.pressed.connect(_on_chat_pressed)
	leave_button = LitButton.new()
	add_child(leave_button)
	leave_button.pressed.connect(_on_leave)
	# Error banner
	error_banner = Button.new()
	error_banner.flat = true
	error_banner.focus_mode = Control.FOCUS_ALL
	error_banner.position = Vector2(460, 20)
	error_banner.size = Vector2(1000, 42)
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
	# Shared chat drawer
	drawer = TableDrawer.new()
	add_child(drawer)
	drawer.set_tabs(["chat"], "chat")
	drawer.visible = false
	drawer.closed.connect(_close_chat)
	drawer.chat_submitted.connect(_on_chat_submitted)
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

static func invite_text(locale: String, server_url: String, room_code: String) -> String:
	var url := invite_url(server_url, room_code)
	if url == "" or room_code == "":
		return Messages.t(locale, "lobby.inviteUnavailable", {"code": room_code})
	return Messages.t(locale, "lobby.inviteText", {"code": room_code, "url": url})

func _process(_delta: float) -> void:
	if visible and _built:
		queue_redraw()

func _refresh() -> void:
	if session == null or not _built or session.view == null:
		return
	var loc: String = session.locale
	var view = session.view
	var locale_changed: bool = loc != _locale
	_locale = loc
	if locale_changed or copy_code_button.text == "":
		_layout_texts(loc)
	if _copied_button == null:
		copy_code_button.text = Messages.t(loc, "lobby.copyCode")
		copy_invite_button.text = Messages.t(loc, "lobby.copyInvite")
	# Status line + Start with robots visibility
	var seated: int = view.players.size()
	var full: bool = seated >= view.capacity
	status_label.text = Messages.t(loc, "lobby.statusStarting" if full else "lobby.statusWaiting", {"seated": seated, "capacity": view.capacity})
	var has_empty: bool = view.players.size() < view.capacity
	start_robots_button.visible = view.phase == "lobby" and has_empty
	start_robots_button.disabled = not (session.status == "open" and view.phase == "lobby" and has_empty)
	leave_button.disabled = session.status != "open"
	chat_toggle.disabled = session.status != "open"
	chat_toggle.dot = not session.chat.is_empty() and not (drawer.visible and drawer.active == "chat")
	# Error banner
	var banner_text: String = Messages.error_text(loc, session.error, session.connection_error)
	error_banner.text = banner_text
	error_banner.visible = banner_text != ""
	_layout_controls(loc)
	_refresh_seats(view, loc)
	_refresh_drawer(loc)
	queue_redraw()

func _layout_texts(loc: String) -> void:
	copy_code_button.configure(Messages.t(loc, "lobby.copyCode"), 24, "hud", Palette.GOLD, true)
	copy_invite_button.configure(Messages.t(loc, "lobby.copyInvite"), 24, "hud", Palette.GOLD, true)
	start_robots_button.configure(Messages.t(loc, "lobby.startRobots"), 27, 22.0)
	chat_toggle.configure(Messages.t(loc, "chat.title"), 21, "hud", Palette.GOLD, true)
	leave_button.configure(Messages.t(loc, "lobby.leaveGame"), 21, "hud", Palette.GOLD, true)

func _layout_controls(loc: String) -> void:
	# Copy actions centred under the room code
	copy_code_button.pad_x = 10.0
	copy_invite_button.pad_x = 10.0
	var ca: Vector2 = copy_code_button.get_minimum_size()
	var cb: Vector2 = copy_invite_button.get_minimum_size()
	copy_code_button.size = ca
	copy_invite_button.size = cb
	var gap := 18.0
	var total := ca.x + cb.x + gap
	copy_code_button.position = Vector2(960.0 - total * 0.5, 664.0 - ca.y * 0.5)
	copy_invite_button.position = Vector2(copy_code_button.position.x + ca.x + gap, 664.0 - cb.y * 0.5)
	# Start with robots
	var rs: Vector2 = start_robots_button.get_minimum_size()
	start_robots_button.size = rs
	start_robots_button.position = Vector2(960.0 - rs.x * 0.5, 860.0 - rs.y * 0.5)
	# Top-right quiet controls
	var ls: Vector2 = leave_button.get_minimum_size()
	var cs: Vector2 = chat_toggle.get_minimum_size()
	leave_button.size = ls
	leave_button.position = Vector2(1880.0 - ls.x, 48.0 - ls.y * 0.5)
	chat_toggle.size = cs
	chat_toggle.position = Vector2(leave_button.position.x - 16.0 - cs.x, 48.0 - cs.y * 0.5)

# ---------------------------------------------------------------------------
# Seats preview at the game's own coordinates
# ---------------------------------------------------------------------------

func _refresh_seats(view, loc: String) -> void:
	var away: Array = session.away if session != null else []
	var signature := "%s|%s|%d" % [str(view.room_code), loc, int(view.capacity)]
	for player in view.players:
		signature += "|%s:%s:%s:%s" % [player.id, player.name, str(player.robot), str(away.has(player.id))]
	if signature == _seats_signature:
		return
	_seats_signature = signature
	for child in seats.get_children():
		seats.remove_child(child)
		child.queue_free()
	_slots = []
	var capacity: int = view.capacity
	var self_id: String = session.self_id
	var opponents: Array = []
	var self_player = null
	for player in view.players:
		if player.id == self_id:
			self_player = player
		else:
			opponents.append(player)
	var positions: Array = SeatLayout.SEAT_POS.get(capacity, [])
	# Self at the bottom-left dock
	if self_player != null:
		_slots.append({"kind": "self", "pos": SeatLayout.SELF_POS, "player": self_player})
		var name_label := _make_label(self_player.name, "display", 26, Paint.GOLD_BRIGHT, SeatLayout.SELF_POS + Vector2(0, 58), 300)
		seats.add_child(name_label)
		var you_label := _make_label(Messages.t(loc, "lobby.you"), "hud", 18, Paint.GOLD_DIM, SeatLayout.SELF_POS + Vector2(0, 84), 200)
		seats.add_child(you_label)
		if away.has(self_player.id):
			seats.add_child(_make_label(Messages.t(loc, "lobby.reconnecting"), "hud", 17, Color("#d98a8a"), SeatLayout.SELF_POS + Vector2(0, 112), 240))
	for i in positions.size():
		var pos: Vector2 = positions[i]
		if i < opponents.size():
			var player = opponents[i]
			_slots.append({"kind": "seated", "pos": pos, "player": player})
			seats.add_child(_make_label(player.name, "display", 30, Palette.PARCHMENT, pos + Vector2(0, 78), 300))
			if player.robot:
				seats.add_child(_make_label(Messages.t(loc, "table.robot"), "hud", 18, Paint.GOLD_DIM, pos + Vector2(0, 106), 200))
			if away.has(player.id):
				seats.add_child(_make_label(Messages.t(loc, "lobby.reconnecting"), "hud", 17, Color("#d98a8a"), pos + Vector2(0, 132), 240))
		else:
			_slots.append({"kind": "empty", "pos": pos})
			seats.add_child(_make_label(Messages.t(loc, "lobby.waiting"), "hud", 23, Paint.PARCHMENT_DIM, pos + Vector2(0, 90), 260))

func _make_label(text_value: String, kind: String, font_size: int, color: Color, center: Vector2, width: float) -> Label:
	var label := Label.new()
	label.text = text_value
	label.position = Vector2(center.x - width * 0.5, center.y - 20.0)
	label.size = Vector2(width, 40)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", Paint.display_font() if kind == "display" else Paint.hud_font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#160709"))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _draw() -> void:
	if session == null or session.view == null:
		return
	var loc: String = session.locale
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 2.2)
	# Seat furniture (labels are real child nodes)
	for slot in _slots:
		var pos: Vector2 = slot.pos
		if slot.kind == "empty":
			Paint.card_back(self, pos, 86, 124, -0.06)
		elif slot.kind == "seated":
			var p = slot.player
			var letter: String = p.name.strip_edges().substr(0, 1).to_upper() if p.name.strip_edges() != "" else "?"
			Paint.medallion(self, pos, SeatLayout.SEAT_R, letter, p.robot, false)
		else:
			var me = slot.player
			var letter2: String = me.name.strip_edges().substr(0, 1).to_upper() if me.name.strip_edges() != "" else "?"
			Paint.medallion(self, pos, 34.0, letter2, me.robot, true)
	# Inlaid room code at the table centre
	var code: String = str(session.view.room_code)
	Paint.glow(self, Vector2(960, 468), 340, 190, Paint.GOLD_BRIGHT, 0.12 + 0.03 * pulse)
	Paint.text_c(self, Messages.t(loc, "home.roomCode"), Vector2(960, 380), 19, Paint.GOLD_DIM, "hud")
	Paint.embossed_code(self, code, Vector2(960, 458), 112, 28.0, pulse)
	Paint.wrapped(self, Messages.t(loc, "lobby.tagline"), 960, 548, 820, 22, Paint.PARCHMENT_DIM, "hud", "center", 1.4)
	# Separator diamond between copy actions
	Paint.diamond(self, Vector2(copy_code_button.position.x + copy_code_button.size.x + 9.0, 664.0), 4.0, Color(Palette.GOLD, 0.55))

# ---------------------------------------------------------------------------
# Drawer / chat
# ---------------------------------------------------------------------------

func _refresh_drawer(loc: String) -> void:
	if drawer == null or session == null:
		return
	if drawer.visible:
		drawer.refresh([], session.chat, loc, session.self_id)
	else:
		drawer.refresh([], session.chat, loc, session.self_id)

func _open_chat() -> void:
	if session == null or session.view == null:
		return
	drawer.set_tabs(["chat"], "chat")
	drawer.visible = true
	drawer.refresh([], session.chat, session.locale, session.self_id)
	drawer.focus_chat_input()
	chat_toggle.dot = false
	queue_redraw()

func _close_chat() -> void:
	drawer.visible = false
	_refresh()

func _on_chat_pressed() -> void:
	if drawer.visible and drawer.active == "chat":
		_close_chat()
	else:
		_open_chat()

func _on_chat_submitted(text: String) -> void:
	if session != null:
		session.send_chat(text)

# ---------------------------------------------------------------------------
# Handlers
# ---------------------------------------------------------------------------

func _on_copy_code() -> void:
	if session == null or session.view == null:
		return
	DisplayServer.clipboard_set(str(session.view.room_code))
	_flash_copied(copy_code_button)

func _on_copy_invite() -> void:
	if session == null or session.view == null:
		return
	DisplayServer.clipboard_set(invite_url(session.server_url, str(session.view.room_code)))
	_flash_copied(copy_invite_button)

func _flash_copied(button: Control) -> void:
	_copied_button = button
	button.text = Messages.t(_locale, "lobby.copied")
	if is_inside_tree():
		_copied_timer = get_tree().create_timer(2.0)
		_copied_timer.timeout.connect(_reset_copied_labels)

func _reset_copied_labels() -> void:
	_copied_button = null
	if not is_instance_valid(copy_code_button) or not is_instance_valid(copy_invite_button):
		return
	copy_code_button.text = Messages.t(_locale, "lobby.copyCode")
	copy_invite_button.text = Messages.t(_locale, "lobby.copyInvite")
	_layout_controls(_locale)

func _on_start_with_robots() -> void:
	if session != null:
		session.start_with_robots()

func _on_leave() -> void:
	if session != null:
		session.leave()

func _on_error_banner_pressed() -> void:
	if session != null:
		session.clear_error()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if drawer != null and drawer.visible:
			_close_chat()
			get_viewport().set_input_as_handled()
