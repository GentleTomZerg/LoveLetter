## WebSocket transport for the server protocol (JSON over `/ws`).
##
## Wraps Godot's WebSocketPeer in a small, polling-driven class: call `poll()`
## every frame. It moves protocol packets and holds no match state — decoding
## packets into typed objects and validating client packets lives in
## `res://net/packets.gd`.
##
## Signals:
## - `packet_received(packet)`: one decoded ServerPacket.
## - `disconnected(code, reason)`: the peer closed (remote drop, server close,
##   or a failed connection attempt; 1006-style close codes included).
## - `error_occurred(message)`: invalid URL, invalid packet, send failure, or
##   a malformed server packet.
##
## A local `close()` detaches quietly and does not emit `disconnected`, so an
## intentional leave never triggers a reconnect.
##
## Known engine limitation: Godot's WebSocketPeer can drop a data packet that
## arrives in the same poll as the peer's close frame (observed with the
## server sending `roomClosed` and closing immediately). `poll()` drains any
## buffered packets before reporting closure, but callers should not assume a
## final packet survives every teardown (see ticket 11's reconnect probe).
extends RefCounted

signal packet_received(packet)
signal disconnected(code: int, reason: String)
signal error_occurred(message: String)

const Packets = preload("res://net/packets.gd")

const DEFAULT_URL := "ws://localhost:3001/ws"

var _ws: WebSocketPeer = null
var _url: String = ""

## Normalize a user-entered server URL: blank -> the local default, a bare
## host/port gets `ws://` and `/ws`, and `http(s)://` tunnel links become
## `ws(s)://`. Returns "" for anything that is not a usable ws/wss URL.
static func normalize_url(raw: String) -> String:
	var text := raw.strip_edges()
	if text == "":
		return DEFAULT_URL
	var lower := text.to_lower()
	if lower.begins_with("https://"):
		text = "wss://" + text.substr(8)
	elif lower.begins_with("http://"):
		text = "ws://" + text.substr(7)
	elif not lower.begins_with("ws://") and not lower.begins_with("wss://"):
		if text.contains("://"):
			return ""
		text = "ws://" + text
	if text.contains(" ") or text.contains("\t") or text.contains("\n"):
		return ""
	var scheme_end := text.find("://")
	if scheme_end <= 0:
		return ""
	var scheme := text.substr(0, scheme_end).to_lower()
	if scheme != "ws" and scheme != "wss":
		return ""
	var rest := text.substr(scheme_end + 3)
	if rest == "":
		return ""
	var host_part := rest
	var path := ""
	var slash := rest.find("/")
	if slash != -1:
		host_part = rest.substr(0, slash)
		path = rest.substr(slash)
	if host_part == "":
		return ""
	var host := host_part
	if host_part.begins_with("["):
		# Bracketed IPv6 literal, optionally followed by :port.
		var close_bracket := host_part.find("]")
		if close_bracket <= 1:
			return ""
		if close_bracket + 1 < host_part.length():
			if host_part[close_bracket + 1] != ":":
				return ""
			var port_text := host_part.substr(close_bracket + 2)
			if not port_text.is_valid_int():
				return ""
			var port := int(port_text)
			if port < 1 or port > 65535:
				return ""
	else:
		var colon := host_part.rfind(":")
		if colon != -1:
			var port_text := host_part.substr(colon + 1)
			if not port_text.is_valid_int():
				return ""
			var port := int(port_text)
			if port < 1 or port > 65535:
				return ""
			host = host_part.substr(0, colon)
	if host == "" or host.begins_with(":"):
		return ""
	if path == "" or path == "/":
		path = "/ws"
	return "%s://%s%s" % [scheme, host_part, path]


## Open a connection to `url` (normalized; blank means the local default).
## Returns false and emits `error_occurred` when the URL or socket is invalid.
func connect_to(url: String) -> bool:
	close()
	var normalized := normalize_url(url)
	if normalized == "":
		error_occurred.emit("Invalid server URL: %s" % url)
		return false
	var ws := WebSocketPeer.new()
	var err := ws.connect_to_url(normalized)
	if err != OK:
		error_occurred.emit("Could not connect to %s (error %d)" % [normalized, err])
		return false
	_ws = ws
	_url = normalized
	return true


## Advance the socket: read packets, emit decoded packets, and report closure.
func poll() -> void:
	if _ws == null:
		return
	_ws.poll()
	# Drain first: a terminal packet (e.g. roomClosed) can arrive in the same
	# poll that observes the peer close.
	while _ws.get_available_packet_count() > 0:
		var raw := _ws.get_packet().get_string_from_utf8()
		var packet = Packets.decode_server(raw)
		if packet == null:
			error_occurred.emit("Malformed server packet: %s" % raw.left(200))
		else:
			packet_received.emit(packet)
	if _ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		var ws := _ws
		_ws = null
		disconnected.emit(ws.get_close_code(), ws.get_close_reason())


## Encode and send one client packet (typed packet or wire-shaped Dictionary).
## Returns false and emits `error_occurred` when the socket is not open or the
## packet is invalid.
func send(packet: Variant) -> bool:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		error_occurred.emit("Cannot send: socket is not open")
		return false
	var raw := Packets.encode_client(packet)
	if raw == "":
		error_occurred.emit("Invalid client packet")
		return false
	var err := _ws.send_text(raw)
	if err != OK:
		error_occurred.emit("Could not send packet (error %d)" % err)
		return false
	return true


## Close and detach quietly (no `disconnected` signal).
func close() -> void:
	if _ws != null:
		_ws.close()
	_ws = null
	_url = ""


func is_open() -> bool:
	return _ws != null and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN


## The normalized URL of the current/last connection attempt.
func get_url() -> String:
	return _url
