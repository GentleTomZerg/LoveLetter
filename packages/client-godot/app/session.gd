## Connection + identity controller for the Godot client (ticket 07).
##
## Owns the transport (`net/net.gd`), the persisted preferences
## (`app/prefs.gd`) and the client-side view fold (`game/view_fold.gd`). It is
## deliberately a plain RefCounted (no scene tree): the app polls it once a
## frame, and the headless tests drive it with a stubbed transport. Screens
## observe its properties and redraw on `changed`.
##
## Mirrors the web client's `useGame` rules:
## - on open, request the room directory; if a stored playerId exists, resume
##   it with `lastEventId: -1` (fresh client -> snapshot + replay).
## - a failed resume clears the stored identity and stays on Home.
## - `roomClosed` clears the identity; an intentional `leave` clears it too
##   and opens a fresh socket so Home is usable again.
extends RefCounted

signal changed

const NetScript = preload("res://net/net.gd")
const Packets = preload("res://net/packets.gd")
const View = preload("res://game/view.gd")
const ViewFold = preload("res://game/view_fold.gd")
const Prefs = preload("res://app/prefs.gd")
const Messages = preload("res://game/messages.gd")
const LogFormat = preload("res://game/log_format.gd")

const STATUS_CONNECTING := "connecting"
const STATUS_OPEN := "open"
const STATUS_CLOSED := "closed"

var status: String = STATUS_CONNECTING
var player_name: String = ""
var server_url: String = ""
var reduced_motion: bool = false
## Audio switches (persisted in Prefs, followed by the Audio manager).
var music_on: bool = true
var sfx_on: bool = true
## Playback multiplier for narrated card moments (Prefs.SPEED_* presets).
var narration_speed: float = Prefs.SPEED_NORMAL
## Active UI locale ("en" or "zh"); auto-detected from the OS until the
## player picks one in the settings sheet.
var locale: String = "en"
var self_id: String = ""
var view: View.ViewState = null
var last_event_id: int = -1
var away: Array[String] = []
var rooms: Array = []
var chat: Array = []
## Room-layer activity lines (playerGone/playerBack) with socket arrival order.
var activity: Array = []
var activity_seq: int = 0
## Shared socket arrival clock ordering the game log and activity lines.
var arrival_seq: int = 0
var log_arrivals: Dictionary = {}
## Latest wire error (`{code, params}`) or null; translated by the screen.
var error: Variant = null
## Latest terminal roomClosed notice (`{code, params}`) or null.
var room_closed: Variant = null
## True while an unexpected drop is auto-reconnecting to the held seat.
var reconnecting: bool = false
## Local transport/URL problem (not a wire code); shown verbatim when set.
var connection_error: String = ""

var _transport: Variant
var _prefs: Prefs
var _fold: ViewFold
var _started := false
var _was_open := false
var _resume_pending := false
var _reconnect_on_disconnect := false
var _leaving := false
var _auto_reconnect := false
var _reconnect_attempt := 0
var _reconnect_at_ms := 0
var _connect_in_flight := false

func _init(p_transport: Variant = null, p_prefs: Prefs = null) -> void:
	_transport = p_transport if p_transport != null else NetScript.new()
	_prefs = p_prefs if p_prefs != null else Prefs.new()
	_fold = ViewFold.new()
	player_name = _prefs.player_name
	var normalized := NetScript.normalize_url(_prefs.server_url)
	if normalized == "":
		normalized = NetScript.DEFAULT_URL
	server_url = normalized
	if _prefs.server_url != server_url:
		_prefs.set_server_url(server_url)
	reduced_motion = _prefs.reduced_motion
	music_on = _prefs.music_on
	sfx_on = _prefs.sfx_on
	narration_speed = _prefs.narration_speed
	locale = _resolve_locale()
	_transport.packet_received.connect(_on_packet)
	_transport.disconnected.connect(_on_disconnected)
	_transport.error_occurred.connect(_on_transport_error)

## Open the configured server. On launch the caller runs this once; a stored
## playerId is resumed as soon as the socket is actually open.
func start() -> bool:
	_started = true
	return _connect()

## Advance the transport and detect the moment the handshake completes. Call
## once per frame from the app shell.
func poll() -> void:
	if _transport == null:
		return
	_transport.poll()
	if _transport.is_open() and not _was_open:
		_was_open = true
		_on_connected()
		return
	if _auto_reconnect and status == STATUS_CONNECTING and not _transport.is_open() and not _connect_in_flight:
		if Time.get_ticks_msec() >= _reconnect_at_ms:
			_connect()

## Normalize and persist a server URL. Changing it clears the stored identity
## (an identity belongs to the server that issued it) and reconnects when the
## session is already running. Returns false for an unusable URL.
func set_server_url(raw: String) -> bool:
	var normalized := NetScript.normalize_url(raw)
	if normalized == "":
		error = null
		connection_error = Messages.t("en", "home.invalidServerUrl", {"url": raw})
		changed.emit()
		return false
	connection_error = ""
	if normalized == server_url:
		changed.emit()
		return true
	server_url = normalized
	_prefs.set_server_url(server_url)
	room_closed = null
	_auto_reconnect = false
	_reconnect_on_disconnect = false
	_reconnecting_reset()
	_reset_room_state()
	if _started:
		_reconnect_on_disconnect = false
		_leaving = false
		_transport.close()
		_connect()
	else:
		changed.emit()
	return true

func set_player_name(value: String) -> void:
	if player_name == value:
		return
	player_name = value
	_prefs.set_player_name(value)
	changed.emit()

func set_reduced_motion(enabled: bool) -> void:
	if reduced_motion == enabled:
		return
	reduced_motion = enabled
	_prefs.set_reduced_motion(enabled)
	changed.emit()

func set_music_on(enabled: bool) -> void:
	if music_on == enabled:
		return
	music_on = enabled
	_prefs.set_music_on(enabled)
	changed.emit()

func set_sfx_on(enabled: bool) -> void:
	if sfx_on == enabled:
		return
	sfx_on = enabled
	_prefs.set_sfx_on(enabled)
	changed.emit()

func set_narration_speed(value: float) -> void:
	if not Prefs.is_valid_speed(value):
		return
	if is_equal_approx(narration_speed, value):
		return
	narration_speed = value
	_prefs.set_narration_speed(value)
	changed.emit()

## Locale a first launch uses: zh for a Chinese OS locale, else en.
static func system_locale() -> String:
	return "zh" if OS.get_locale().to_lower().begins_with("zh") else "en"

func _resolve_locale() -> String:
	if _prefs.locale == "en" or _prefs.locale == "zh":
		return _prefs.locale
	return system_locale()

## Persist a manual language choice and re-render every bound screen.
func set_locale(value: String) -> void:
	if value != "en" and value != "zh":
		return
	var locale_changed: bool = locale != value
	var pref_changed: bool = _prefs.locale != value
	locale = value
	_prefs.set_locale(value)
	if locale_changed or pref_changed:
		changed.emit()

func clear_error() -> void:
	if error == null and connection_error == "":
		return
	error = null
	connection_error = ""
	changed.emit()

func is_in_room() -> bool:
	return view != null

## Create a room with the stored player name (trimmed) and capacity 2–4.
func create_room(capacity: int) -> bool:
	var trimmed := player_name.strip_edges()
	if trimmed == "" or capacity < 2 or capacity > 4:
		return false
	if status != STATUS_OPEN:
		return false
	error = null
	return _transport.send(Packets.CreateRoom.new(trimmed, capacity))

## Join an open room by code (trimmed, uppercased) with the stored player name.
func join_room(room_code: String) -> bool:
	var trimmed := player_name.strip_edges()
	var code := room_code.strip_edges().to_upper()
	if trimmed == "" or code == "":
		return false
	if status != STATUS_OPEN:
		return false
	error = null
	return _transport.send(Packets.JoinRoom.new(code, trimmed))

func request_room_list() -> bool:
	if status != STATUS_OPEN:
		return false
	return _transport.send(Packets.RoomListRequest.new())

## Lobby action (B3): fill every empty seat with a robot and deal. A stale
## press (already started / full / no longer seated) is silent — no packet and
## no error banner; the server enforces the same guard.
func start_with_robots() -> bool:
	if status != STATUS_OPEN or view == null or view.phase != "lobby":
		return false
	if view.players.size() >= view.capacity:
		return false
	error = null
	return _transport.send(Packets.StartWithRobots.new())

func next_round() -> bool:
	if status != STATUS_OPEN or view == null or view.phase != "roundEnded":
		return false
	return _transport.send(Packets.NextRound.new())

func rematch() -> bool:
	if status != STATUS_OPEN or view == null or view.phase != "matchEnded":
		return false
	return _transport.send(Packets.Rematch.new())

func play_card(which: int) -> bool:
	if status != STATUS_OPEN or view == null or view.phase != "round":
		return false
	if which < 0 or which > 1:
		return false
	return _transport.send(Packets.PlayCard.new(which))

func send_choice(choice: Dictionary) -> bool:
	if status != STATUS_OPEN or view == null:
		return false
	return _transport.send(Packets.Choice.new(choice))

func send_chat(text: String) -> bool:
	var trimmed := text.strip_edges()
	if status != STATUS_OPEN or view == null or trimmed == "":
		return false
	return _transport.send(Packets.Chat.new(trimmed))

## Intentional leave: tell the server, forget the seat identity, and return to
## Home. The old socket is kept just long enough for the server to see `leave`
## and close it; the disconnect then opens a fresh browsing socket.
func leave() -> void:
	_prefs.clear_player_id()
	_auto_reconnect = false
	_reconnect_on_disconnect = false
	_reconnecting_reset()
	var sent_leave := false
	if status == STATUS_OPEN or _transport.is_open():
		sent_leave = _transport.send(Packets.Leave.new())
	_reset_room_state()
	room_closed = null
	error = null
	connection_error = ""
	if sent_leave:
		status = STATUS_CONNECTING
		_reconnect_on_disconnect = true
		_leaving = true
		changed.emit()
	else:
		_reconnect_on_disconnect = false
		_leaving = false
		if _started:
			_connect()
		else:
			changed.emit()

## Back to Home after the room died under us (`roomClosed`): clear the notice
## and open a fresh browsing socket.
func go_home() -> void:
	room_closed = null
	error = null
	connection_error = ""
	_prefs.clear_player_id()
	_auto_reconnect = false
	_reconnect_on_disconnect = false
	_reconnecting_reset()
	_reset_room_state()
	_leaving = false
	if _started:
		_transport.close()
		_connect()
	else:
		changed.emit()

## Retry a closed connection (Home's Reconnect button).
func reconnect() -> bool:
	_reconnect_on_disconnect = false
	_leaving = false
	_auto_reconnect = false
	_connect_in_flight = false
	reconnecting = view != null and _prefs.player_id != ""
	if _transport.is_open():
		_transport.close()
	_started = true
	return _connect()

# ---------------------------------------------------------------------------
# Internals
# ---------------------------------------------------------------------------

func _connect() -> bool:
	_was_open = false
	status = STATUS_CONNECTING
	connection_error = ""
	_resume_pending = false
	_prefs.set_server_url(server_url)
	_connect_in_flight = true
	var ok: bool = _transport.connect_to(server_url)
	if not ok:
		_connect_in_flight = false
		if _auto_reconnect:
			status = STATUS_CONNECTING
			_schedule_reconnect()
		else:
			status = STATUS_CLOSED
	changed.emit()
	return ok

func _on_connected() -> void:
	_connect_in_flight = false
	status = STATUS_OPEN
	_leaving = false
	connection_error = ""
	error = null
	if _prefs.player_id != "":
		_resume_pending = true
		var resume_from := last_event_id if view != null else -1
		_transport.send(Packets.Resume.new(_prefs.player_id, resume_from))
	_transport.send(Packets.RoomListRequest.new())
	changed.emit()

func _reset_room_state() -> void:
	_fold = ViewFold.new()
	view = null
	last_event_id = -1
	self_id = ""
	away = []
	rooms = []
	chat = []
	activity = []
	activity_seq = 0
	arrival_seq = 0
	log_arrivals = {}
	_resume_pending = false
	_reconnecting_reset()

func _on_packet(packet: Variant) -> void:
	if packet is Packets.Hello:
		_on_hello(packet)
	elif packet is Packets.Snapshot:
		_on_snapshot(packet)
	elif packet is Packets.EventPacket:
		_on_event(packet)
	elif packet is Packets.RoomList:
		_on_room_list(packet)
	elif packet is Packets.RoomClosed:
		_on_room_closed(packet)
	elif packet is Packets.ErrorPacket:
		_on_error(packet)
	elif packet is Packets.ChatPacket:
		_on_chat(packet)
	elif packet is Packets.ChatLog:
		_on_chat_log(packet)
	elif packet is Packets.PlayerGone:
		_on_player_gone(packet)
	elif packet is Packets.PlayerBack:
		_on_player_back(packet)

func _on_hello(packet: Packets.Hello) -> void:
	self_id = packet.player_id
	_fold.apply_hello(packet)
	_prefs.set_player_id(self_id)
	_resume_pending = false
	_auto_reconnect = false
	_reconnecting_reset()
	away = []
	activity = []
	activity_seq = 0
	error = null
	changed.emit()

func _on_snapshot(packet: Packets.Snapshot) -> void:
	_fold.apply_snapshot(packet)
	view = _fold.view
	last_event_id = _fold.last_event_id
	reconnecting = false
	var next_away: Array[String] = []
	for id in packet.away:
		next_away.append(id)
	away = next_away
	error = null
	changed.emit()

func _on_event(packet: Packets.EventPacket) -> void:
	var before := view.log.size() if view != null else 0
	if not _fold.apply_event(packet):
		return
	view = _fold.view
	last_event_id = _fold.last_event_id
	if view != null and view.log.size() > before:
		for i in range(before, view.log.size()):
			var entry: View.LogEntry = view.log[i]
			arrival_seq += 1
			log_arrivals[entry.id] = arrival_seq
	changed.emit()

func _on_room_list(packet: Packets.RoomList) -> void:
	var next_rooms: Array = []
	for room in packet.rooms:
		next_rooms.append(room)
	rooms = next_rooms
	changed.emit()

func _on_room_closed(packet: Packets.RoomClosed) -> void:
	# An intentional leave can race the server's teardown notice for a 2p
	# match: the player already asked to go Home, so no closed notice is shown.
	if _leaving:
		return
	room_closed = {"code": packet.code, "params": packet.params}
	_prefs.clear_player_id()
	_reset_room_state()
	changed.emit()

func _on_chat(packet: Packets.ChatPacket) -> void:
	chat.append(packet.message)
	changed.emit()

func _on_chat_log(packet: Packets.ChatLog) -> void:
	chat = []
	for message in packet.messages:
		chat.append(message)
	changed.emit()

func _on_player_gone(packet: Packets.PlayerGone) -> void:
	arrival_seq += 1
	var line := LogFormat.ActivityLine.new(activity_seq, "playerGone", arrival_seq)
	line.params["name"] = packet.name
	activity.append(line)
	if activity.size() > 50:
		activity.pop_front()
	activity_seq += 1
	if not away.has(packet.player_id):
		away.append(packet.player_id)
	changed.emit()

func _on_player_back(packet: Packets.PlayerBack) -> void:
	arrival_seq += 1
	var line := LogFormat.ActivityLine.new(activity_seq, "playerBack", arrival_seq)
	line.params["name"] = packet.name
	activity.append(line)
	if activity.size() > 50:
		activity.pop_front()
	activity_seq += 1
	var remaining: Array[String] = []
	for id in away:
		if id != packet.player_id:
			remaining.append(id)
	away = remaining
	changed.emit()

func _on_error(packet: Packets.ErrorPacket) -> void:
	error = {"code": packet.code, "params": packet.params}
	if _resume_pending:
		# The seat we tried to resume is gone: forget it and fall back to Home
		# with no stuck state. A kept view from a dropped match is discarded too.
		_prefs.clear_player_id()
		_reset_room_state()
		if status == STATUS_OPEN:
			_transport.send(Packets.RoomListRequest.new())
	changed.emit()

func _on_disconnected(_code: int, _reason: String) -> void:
	_was_open = false
	_connect_in_flight = false
	if _reconnect_on_disconnect:
		_reconnect_on_disconnect = false
		_connect()
		return
	if _started and view != null and _prefs.player_id != "":
		# Unexpected drop while seated: keep the view and auto-resume the seat
		# with the last applied event id (the snapshot is ignored, replay folds).
		status = STATUS_CONNECTING
		if not reconnecting:
			reconnecting = true
			_auto_reconnect = true
			_reconnect_attempt = 0
			_reconnect_at_ms = Time.get_ticks_msec()
		else:
			_reconnect_attempt += 1
			_schedule_reconnect()
		changed.emit()
		return
	status = STATUS_CLOSED
	changed.emit()

func _reconnecting_reset() -> void:
	reconnecting = false
	_auto_reconnect = false
	_reconnect_attempt = 0
	_reconnect_at_ms = 0
	_connect_in_flight = false

func _schedule_reconnect() -> void:
	var delay_ms := 500 * int(pow(2, mini(_reconnect_attempt, 3)))
	_reconnect_at_ms = Time.get_ticks_msec() + delay_ms

func _on_transport_error(message: String) -> void:
	connection_error = message
	changed.emit()
