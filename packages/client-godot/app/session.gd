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

const STATUS_CONNECTING := "connecting"
const STATUS_OPEN := "open"
const STATUS_CLOSED := "closed"

var status: String = STATUS_CONNECTING
var player_name: String = ""
var server_url: String = ""
var reduced_motion: bool = false
var self_id: String = ""
var view: View.ViewState = null
var last_event_id: int = -1
var away: Array[String] = []
var rooms: Array = []
## Latest wire error (`{code, params}`) or null; translated by the screen.
var error: Variant = null
## Latest terminal roomClosed notice (`{code, params}`) or null.
var room_closed: Variant = null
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
	_prefs.clear_player_id()
	room_closed = null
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

## Intentional leave: tell the server, forget the seat identity, and return to
## Home. The old socket is kept just long enough for the server to see `leave`
## and close it; the disconnect then opens a fresh browsing socket.
func leave() -> void:
	_prefs.clear_player_id()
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
	_reset_room_state()
	_reconnect_on_disconnect = false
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
	var ok: bool = _transport.connect_to(server_url)
	if not ok:
		status = STATUS_CLOSED
	changed.emit()
	return ok

func _on_connected() -> void:
	status = STATUS_OPEN
	_leaving = false
	connection_error = ""
	error = null
	if _prefs.player_id != "":
		_resume_pending = true
		_transport.send(Packets.Resume.new(_prefs.player_id, -1))
	_transport.send(Packets.RoomListRequest.new())
	changed.emit()

func _reset_room_state() -> void:
	_fold = ViewFold.new()
	view = null
	last_event_id = -1
	self_id = ""
	away = []
	rooms = []
	_resume_pending = false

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

func _on_hello(packet: Packets.Hello) -> void:
	self_id = packet.player_id
	_prefs.set_player_id(self_id)
	_resume_pending = false
	away = []
	error = null
	changed.emit()

func _on_snapshot(packet: Packets.Snapshot) -> void:
	_fold.apply_snapshot(packet)
	view = _fold.view
	last_event_id = _fold.last_event_id
	var next_away: Array[String] = []
	for id in packet.away:
		next_away.append(id)
	away = next_away
	error = null
	changed.emit()

func _on_event(packet: Packets.EventPacket) -> void:
	if not _fold.apply_event(packet):
		return
	view = _fold.view
	last_event_id = _fold.last_event_id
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

func _on_error(packet: Packets.ErrorPacket) -> void:
	error = {"code": packet.code, "params": packet.params}
	if _resume_pending and view == null:
		# The seat we tried to resume is gone: forget it so Home can start fresh.
		_prefs.clear_player_id()
		_resume_pending = false
		self_id = ""
	changed.emit()

func _on_disconnected(_code: int, _reason: String) -> void:
	_was_open = false
	if _reconnect_on_disconnect:
		_reconnect_on_disconnect = false
		_connect()
		return
	status = STATUS_CLOSED
	changed.emit()

func _on_transport_error(message: String) -> void:
	connection_error = message
	changed.emit()
