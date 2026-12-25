## Wire protocol packets — a hand-written mirror of
## `packages/core/src/protocol.ts`.
##
## Kept honest by the committed fixtures in `tests/fixtures/` (generated from
## the real server) and the TS drift test in `packages/server/test/fixtures.test.ts`.
## Pure data + validation: no sockets, no scene dependencies.
##
## Server packets decode into typed objects (`Packets.Hello`, `Packets.Snapshot`,
## …). Client packets are typed objects that serialize to the wire shape with
## `encode_client`.

# ---------------------------------------------------------------------------
# Shared value types
# ---------------------------------------------------------------------------

class ChatMessage:
	var from: String
	var name: String
	var text: String

	func _init(p_from: String = "", p_name: String = "", p_text: String = "") -> void:
		from = p_from
		name = p_name
		text = p_text

	func to_dict() -> Dictionary:
		return {"from": from, "name": name, "text": text}


class RoomSummary:
	var code: String
	var host: String
	var names: Array[String]
	var seated: int
	var capacity: int

	func _init(
		p_code: String = "",
		p_host: String = "",
		p_names: Array[String] = [],
		p_seated: int = 0,
		p_capacity: int = 0,
	) -> void:
		code = p_code
		host = p_host
		names = p_names
		seated = p_seated
		capacity = p_capacity

	func to_dict() -> Dictionary:
		return {
			"code": code,
			"host": host,
			"names": names,
			"seated": seated,
			"capacity": capacity,
		}


# ---------------------------------------------------------------------------
# Server → client packets
# ---------------------------------------------------------------------------

class ServerPacket:
	var type: String = ""


class Hello extends ServerPacket:
	var player_id: String
	var room_code: String

	func _init(p_player_id: String = "", p_room_code: String = "") -> void:
		type = "hello"
		player_id = p_player_id
		room_code = p_room_code


class Snapshot extends ServerPacket:
	## The player's private view, as the server's ViewState JSON. Ticket 03
	## turns this into the typed `ViewState` model.
	var view: Dictionary
	var last_event_id: int
	## Seats whose sockets are currently dropped (grace window).
	var away: Array[String]

	func _init(p_view: Dictionary = {}, p_last_event_id: int = -1, p_away: Array[String] = []) -> void:
		type = "snapshot"
		view = p_view
		last_event_id = p_last_event_id
		away = p_away


class EventPacket extends ServerPacket:
	var id: int
	## One engine Event in wire form (ticket 03 folds it into the view).
	var event: Dictionary

	func _init(p_id: int = 0, p_event: Dictionary = {}) -> void:
		type = "event"
		id = p_id
		event = p_event


class Chat extends ServerPacket:
	var message: ChatMessage

	func _init(p_message: ChatMessage = null) -> void:
		type = "chat"
		message = p_message if p_message != null else ChatMessage.new()


class ChatLog extends ServerPacket:
	var messages: Array[ChatMessage]

	func _init(p_messages: Array[ChatMessage] = []) -> void:
		type = "chatLog"
		messages = p_messages


class RoomList extends ServerPacket:
	var rooms: Array[RoomSummary]

	func _init(p_rooms: Array[RoomSummary] = []) -> void:
		type = "roomList"
		rooms = p_rooms


class PlayerGone extends ServerPacket:
	var player_id: String
	var name: String

	func _init(p_player_id: String = "", p_name: String = "") -> void:
		type = "playerGone"
		player_id = p_player_id
		name = p_name


class PlayerBack extends ServerPacket:
	var player_id: String
	var name: String

	func _init(p_player_id: String = "", p_name: String = "") -> void:
		type = "playerBack"
		player_id = p_player_id
		name = p_name


class RoomClosed extends ServerPacket:
	var code: String
	var params: Dictionary

	func _init(p_code: String = "", p_params: Dictionary = {}) -> void:
		type = "roomClosed"
		code = p_code
		params = p_params


class ErrorPacket extends ServerPacket:
	var code: String
	var params: Dictionary

	func _init(p_code: String = "", p_params: Dictionary = {}) -> void:
		type = "error"
		code = p_code
		params = p_params


# ---------------------------------------------------------------------------
# Client → server packets
# ---------------------------------------------------------------------------

class ClientPacket:
	var type: String = ""

	func to_dict() -> Dictionary:
		return {"type": type}


class CreateRoom extends ClientPacket:
	var name: String
	var capacity: int

	func _init(p_name: String = "", p_capacity: int = 2) -> void:
		type = "createRoom"
		name = p_name
		capacity = p_capacity

	func to_dict() -> Dictionary:
		return {"type": type, "name": name, "capacity": capacity}


class JoinRoom extends ClientPacket:
	var room_code: String
	var name: String

	func _init(p_room_code: String = "", p_name: String = "") -> void:
		type = "joinRoom"
		room_code = p_room_code
		name = p_name

	func to_dict() -> Dictionary:
		return {"type": type, "roomCode": room_code, "name": name}


class PlayCard extends ClientPacket:
	var which: int

	func _init(p_which: int = 0) -> void:
		type = "playCard"
		which = p_which

	func to_dict() -> Dictionary:
		return {"type": type, "which": which}


class Choose extends ClientPacket:
	## The wire `choice` object, e.g. `{"kind": "guard", "targetPlayerId": "p1", "namedRank": 3}`.
	var choice: Dictionary

	func _init(p_choice: Dictionary = {}) -> void:
		type = "choice"
		choice = p_choice

	func to_dict() -> Dictionary:
		return {"type": type, "choice": choice}


class NextRound extends ClientPacket:
	func _init() -> void:
		type = "nextRound"


class Rematch extends ClientPacket:
	func _init() -> void:
		type = "rematch"


class Leave extends ClientPacket:
	func _init() -> void:
		type = "leave"


class Resume extends ClientPacket:
	var player_id: String
	var last_event_id: int

	func _init(p_player_id: String = "", p_last_event_id: int = -1) -> void:
		type = "resume"
		player_id = p_player_id
		last_event_id = p_last_event_id

	func to_dict() -> Dictionary:
		return {"type": type, "playerId": player_id, "lastEventId": last_event_id}


class StartWithRobots extends ClientPacket:
	func _init() -> void:
		type = "startWithRobots"


class SendChat extends ClientPacket:
	var text: String

	func _init(p_text: String = "") -> void:
		type = "chat"
		text = p_text

	func to_dict() -> Dictionary:
		return {"type": type, "text": text}


class RequestRoomList extends ClientPacket:
	func _init() -> void:
		type = "roomList"


# ---------------------------------------------------------------------------
# Encode / decode
# ---------------------------------------------------------------------------

const CLIENT_PACKET_TYPES := [
	"createRoom", "joinRoom", "playCard", "choice", "nextRound", "rematch",
	"leave", "resume", "startWithRobots", "chat", "roomList",
]

const CHOICE_KINDS := ["guard", "priest", "baron", "prince", "king"]


## Decode one raw server packet JSON string into a typed ServerPacket, or null
## when the text is not a valid protocol packet.
static func decode_server(raw: String) -> ServerPacket:
	var json := JSON.new()
	if json.parse(raw) != OK:
		return null
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	return decode_server_dict(parsed)


## Decode a parsed server packet Dictionary into a typed ServerPacket, or null
## when the shape is invalid/unknown.
static func decode_server_dict(d: Dictionary) -> ServerPacket:
	var packet_type: Variant = d.get("type")
	if typeof(packet_type) != TYPE_STRING:
		return null
	match packet_type:
		"hello":
			if not _is_string(d.get("playerId")) or not _is_string(d.get("roomCode")):
				return null
			return Hello.new(d["playerId"], d["roomCode"])
		"snapshot":
			var view: Variant = d.get("view")
			if typeof(view) != TYPE_DICTIONARY or not _is_number(d.get("lastEventId")):
				return null
			var away_raw: Variant = d.get("away")
			if typeof(away_raw) != TYPE_ARRAY:
				return null
			var away: Array[String] = []
			for item in away_raw:
				if not _is_string(item):
					return null
				away.append(item)
			return Snapshot.new(view, int(d["lastEventId"]), away)
		"event":
			var event: Variant = d.get("event")
			if not _is_number(d.get("id")) or typeof(event) != TYPE_DICTIONARY:
				return null
			return EventPacket.new(int(d["id"]), event)
		"chat":
			var message: Variant = _decode_chat_message(d.get("message"))
			if message == null:
				return null
			return Chat.new(message)
		"chatLog":
			var messages_raw: Variant = d.get("messages")
			if typeof(messages_raw) != TYPE_ARRAY:
				return null
			var messages: Array[ChatMessage] = []
			for raw_message in messages_raw:
				var message: Variant = _decode_chat_message(raw_message)
				if message == null:
					return null
				messages.append(message)
			return ChatLog.new(messages)
		"roomList":
			var rooms_raw: Variant = d.get("rooms")
			if typeof(rooms_raw) != TYPE_ARRAY:
				return null
			var rooms: Array[RoomSummary] = []
			for raw_room in rooms_raw:
				var room: Variant = _decode_room_summary(raw_room)
				if room == null:
					return null
				rooms.append(room)
			return RoomList.new(rooms)
		"playerGone":
			if not _is_string(d.get("playerId")) or not _is_string(d.get("name")):
				return null
			return PlayerGone.new(d["playerId"], d["name"])
		"playerBack":
			if not _is_string(d.get("playerId")) or not _is_string(d.get("name")):
				return null
			return PlayerBack.new(d["playerId"], d["name"])
		"roomClosed":
			if not _is_string(d.get("code")):
				return null
			var params: Variant = _decode_params(d.get("params"))
			if params == null:
				return null
			return RoomClosed.new(d["code"], params)
		"error":
			if not _is_string(d.get("code")):
				return null
			var params: Variant = _decode_params(d.get("params"))
			if params == null:
				return null
			return ErrorPacket.new(d["code"], params)
		_:
			return null


## Encode a typed client packet (or a Dictionary that already has the wire
## shape) to JSON. Returns "" when the packet is invalid; `Net.send` surfaces
## that as an error.
static func encode_client(packet: Variant) -> String:
	var dict: Dictionary
	if packet is Dictionary:
		dict = packet
	elif packet is ClientPacket:
		dict = (packet as ClientPacket).to_dict()
	else:
		return ""
	if not _valid_client_packet(dict):
		return ""
	return JSON.stringify(dict)


static func _valid_client_packet(d: Dictionary) -> bool:
	var packet_type: Variant = d.get("type")
	if typeof(packet_type) != TYPE_STRING:
		return false
	match packet_type:
		"createRoom":
			return _is_string(d.get("name")) and _is_int_in_range(d.get("capacity"), 2, 4)
		"joinRoom":
			return _is_string(d.get("roomCode")) and _is_string(d.get("name"))
		"playCard":
			return _is_int_in_range(d.get("which"), 0, 1)
		"choice":
			return _valid_choice(d.get("choice"))
		"nextRound", "rematch", "leave", "startWithRobots", "roomList":
			return true
		"resume":
			return _is_string(d.get("playerId")) and _is_number(d.get("lastEventId"))
		"chat":
			return _is_string(d.get("text"))
		_:
			return false


static func _valid_choice(value: Variant) -> bool:
	if typeof(value) != TYPE_DICTIONARY:
		return false
	var choice: Dictionary = value
	var kind: Variant = choice.get("kind")
	if typeof(kind) != TYPE_STRING or not CHOICE_KINDS.has(kind):
		return false
	if not _is_string(choice.get("targetPlayerId")):
		return false
	if kind == "guard":
		return _is_int_in_range(choice.get("namedRank"), 1, 8)
	return true


static func _decode_chat_message(value: Variant) -> Variant:
	if typeof(value) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = value
	if not _is_string(d.get("from")) or not _is_string(d.get("name")) or not _is_string(d.get("text")):
		return null
	return ChatMessage.new(d["from"], d["name"], d["text"])


static func _decode_room_summary(value: Variant) -> Variant:
	if typeof(value) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = value
	if not _is_string(d.get("code")) or not _is_string(d.get("host")):
		return null
	if not _is_int_in_range(d.get("seated"), 0, 4) or not _is_int_in_range(d.get("capacity"), 2, 4):
		return null
	var names_raw: Variant = d.get("names")
	if typeof(names_raw) != TYPE_ARRAY:
		return null
	var names: Array[String] = []
	for item in names_raw:
		if not _is_string(item):
			return null
		names.append(item)
	return RoomSummary.new(d["code"], d["host"], names, int(d["seated"]), int(d["capacity"]))


## `params` is optional on roomClosed/error; when present it must be a flat
## string/number map (WireParams).
static func _decode_params(value: Variant) -> Variant:
	if value == null:
		return {}
	if typeof(value) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = value
	for key in d:
		if not _is_string(key):
			return null
		var entry: Variant = d[key]
		if not (_is_string(entry) or _is_number(entry)):
			return null
	return d


static func _is_string(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING


static func _is_number(value: Variant) -> bool:
	if typeof(value) == TYPE_INT:
		return true
	return typeof(value) == TYPE_FLOAT and is_finite(value)


static func _is_int_in_range(value: Variant, low: int, high: int) -> bool:
	if not _is_number(value):
		return false
	var number := float(value)
	if number != floor(number):
		return false
	return number >= low and number <= high
