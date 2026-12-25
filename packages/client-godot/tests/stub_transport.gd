## Test double for `net/net.gd`: same signals and surface, records sent
## packets, and lets a test push server packets / a disconnect by hand.
extends RefCounted

signal packet_received(packet)
signal disconnected(code: int, reason: String)
signal error_occurred(message: String)

var sent: Array = []
var connect_calls: Array[String] = []
var open := false
var auto_open := true
var current_url := ""

func connect_to(url: String) -> bool:
	connect_calls.append(url)
	current_url = url
	open = auto_open
	return true

func complete_connect() -> void:
	open = true

func poll() -> void:
	pass

func send(packet: Variant) -> bool:
	if not open:
		error_occurred.emit("Cannot send: socket is not open")
		return false
	sent.append(packet)
	return true

func close() -> void:
	open = false
	current_url = ""

func is_open() -> bool:
	return open

func get_url() -> String:
	return current_url

func emit_packet(packet: Variant) -> void:
	packet_received.emit(packet)

func emit_disconnect(code: int = 1006, reason: String = "") -> void:
	open = false
	disconnected.emit(code, reason)
