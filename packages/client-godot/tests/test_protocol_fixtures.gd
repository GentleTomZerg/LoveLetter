extends "res://tests/test_case.gd"

## Ticket 02: every packet in the server-generated fixtures decodes into its
## typed Godot packet with all fields intact.

const Packets = preload("res://net/packets.gd")
const FIXTURE_DIR := "res://tests/fixtures"
const EXPECTED_FILES := [
	"errors-and-close.json",
	"four-player-room.json",
	"reconnect-resume.json",
	"room-directory.json",
	"three-player-room.json",
	"two-player-room.json",
]
const SERVER_PACKET_TYPES := [
	"hello", "snapshot", "event", "chat", "chatLog",
	"roomList", "playerGone", "playerBack", "roomClosed", "error",
]

func _fixture_file_names() -> Array[String]:
	var dir := DirAccess.open(FIXTURE_DIR)
	if dir == null:
		return []
	var files: Array[String] = []
	for file_name in dir.get_files():
		if file_name.ends_with(".json"):
			files.append(file_name)
	files.sort()
	return files

func _load_fixture(file_name: String) -> Dictionary:
	var text := FileAccess.get_file_as_string("%s/%s" % [FIXTURE_DIR, file_name])
	return JSON.parse_string(text) as Dictionary

func test_the_expected_fixture_files_are_present() -> void:
	var files := _fixture_file_names()
	assert_eq(files.size(), EXPECTED_FILES.size())
	for file_name in EXPECTED_FILES:
		assert_true(files.has(file_name), "missing fixture %s — run npm run protocol:fixtures" % file_name)

func test_every_fixture_packet_decodes_to_its_typed_packet() -> void:
	var types_seen: Dictionary = {}
	for file_name in EXPECTED_FILES:
		var fixture := _load_fixture(file_name)
		assert_true(fixture.has("clients"), "%s: missing clients" % file_name)
		var clients: Dictionary = fixture["clients"]
		for client_label in clients:
			var packets: Array = clients[client_label]
			assert_true(not packets.is_empty(), "%s/%s: empty stream" % [file_name, client_label])
			for raw_packet in packets:
				var encoded: String = JSON.stringify(raw_packet)
				var packet = Packets.decode_server(encoded)
				assert_true(packet != null, "%s/%s: undecodable packet %s" % [file_name, client_label, encoded.left(120)])
				if packet == null:
					continue
				var expected_type: String = raw_packet["type"]
				assert_eq(packet.type, expected_type, "%s/%s: packet type" % [file_name, client_label])
				types_seen[expected_type] = true
				_assert_packet_fields(file_name, raw_packet, packet)
	for expected_type in SERVER_PACKET_TYPES:
		assert_true(types_seen.has(expected_type), "fixtures never contain packet type %s" % expected_type)

func _assert_packet_fields(file_name: String, raw: Dictionary, packet) -> void:
	var where := "%s (%s)" % [file_name, raw["type"]]
	match raw["type"]:
		"hello":
			assert_true(packet is Packets.Hello, where)
			assert_eq(packet.player_id, raw["playerId"], where)
			assert_eq(packet.room_code, raw["roomCode"], where)
		"snapshot":
			assert_true(packet is Packets.Snapshot, where)
			assert_eq(packet.last_event_id, int(raw["lastEventId"]), where)
			assert_eq(JSON.stringify(packet.away), JSON.stringify(raw["away"]), where)
			assert_true(typeof(packet.view) == TYPE_DICTIONARY, where)
			assert_true(packet.view.has("players"), where)
		"event":
			assert_true(packet is Packets.EventPacket, where)
			assert_eq(packet.id, int(raw["id"]), where)
			assert_true(typeof(packet.event) == TYPE_DICTIONARY, where)
			assert_eq(packet.event["type"], (raw["event"] as Dictionary)["type"], where)
		"chat":
			assert_true(packet is Packets.ChatPacket, where)
			_assert_chat_message(packet.message, raw["message"], where)
		"chatLog":
			assert_true(packet is Packets.ChatLog, where)
			var raw_messages: Array = raw["messages"]
			assert_eq(packet.messages.size(), raw_messages.size(), where)
			for i in raw_messages.size():
				_assert_chat_message(packet.messages[i], raw_messages[i], where)
		"roomList":
			assert_true(packet is Packets.RoomList, where)
			var raw_rooms: Array = raw["rooms"]
			assert_eq(packet.rooms.size(), raw_rooms.size(), where)
			for i in raw_rooms.size():
				var raw_room: Dictionary = raw_rooms[i]
				var room = packet.rooms[i]
				assert_eq(room.code, raw_room["code"], where)
				assert_eq(room.host, raw_room["host"], where)
				assert_eq(room.names.size(), (raw_room["names"] as Array).size(), where)
				for n in room.names.size():
					assert_eq(room.names[n], (raw_room["names"] as Array)[n], where)
				assert_eq(room.seated, int(raw_room["seated"]), where)
				assert_eq(room.capacity, int(raw_room["capacity"]), where)
		"playerGone":
			assert_true(packet is Packets.PlayerGone, where)
			assert_eq(packet.player_id, raw["playerId"], where)
			assert_eq(packet.name, raw["name"], where)
		"playerBack":
			assert_true(packet is Packets.PlayerBack, where)
			assert_eq(packet.player_id, raw["playerId"], where)
			assert_eq(packet.name, raw["name"], where)
		"roomClosed":
			assert_true(packet is Packets.RoomClosed, where)
			assert_eq(packet.code, raw["code"], where)
			assert_eq(JSON.stringify(packet.params), JSON.stringify(_params_of(raw)), where)
		"error":
			assert_true(packet is Packets.ErrorPacket, where)
			assert_eq(packet.code, raw["code"], where)
			assert_eq(JSON.stringify(packet.params), JSON.stringify(_params_of(raw)), where)

func _assert_chat_message(message, raw: Dictionary, where: String) -> void:
	assert_eq(message.from, raw["from"], where)
	assert_eq(message.name, raw["name"], where)
	assert_eq(message.text, raw["text"], where)

func _params_of(raw: Dictionary) -> Dictionary:
	var params: Variant = raw.get("params")
	return params if typeof(params) == TYPE_DICTIONARY else {}

func test_a_snapshot_fixture_reports_away_seats() -> void:
	var found := false
	for file_name in EXPECTED_FILES:
		var fixture := _load_fixture(file_name)
		var clients: Dictionary = fixture["clients"]
		for client_label in clients:
			for raw_packet in clients[client_label]:
				if raw_packet["type"] != "snapshot" or (raw_packet["away"] as Array).is_empty():
					continue
				var packet = Packets.decode_server(JSON.stringify(raw_packet))
				assert_true(packet is Packets.Snapshot, "%s/%s" % [file_name, client_label])
				assert_eq(JSON.stringify(packet.away), JSON.stringify(raw_packet["away"]))
				found = true
	assert_true(found, "fixtures never carry a non-empty snapshot.away")

func test_fixtures_carry_private_payloads_for_owners_and_null_for_others() -> void:
	var seen := {
		"cardDealt": {"owner": false, "nulled": false},
		"cardDrawn": {"owner": false, "nulled": false},
		"handPeeked": {"owner": false, "nulled": false},
		"handTraded": {"owner": false, "nulled": false},
	}
	for file_name in EXPECTED_FILES:
		var fixture := _load_fixture(file_name)
		var clients: Dictionary = fixture["clients"]
		for client_label in clients:
			for raw_packet in clients[client_label]:
				if raw_packet["type"] != "event":
					continue
				var event: Dictionary = raw_packet["event"]
				var event_type: String = event["type"]
				if not seen.has(event_type):
					continue
				if event_type == "handTraded":
					if event.get("cards") != null:
						seen[event_type]["owner"] = true
					else:
						seen[event_type]["nulled"] = true
				else:
					if event.get("card") != null:
						seen[event_type]["owner"] = true
					else:
						seen[event_type]["nulled"] = true
	for event_type in seen:
		assert_true(seen[event_type]["owner"], "%s: owner payload missing from fixtures" % event_type)
		assert_true(seen[event_type]["nulled"], "%s: private payload never nulled in fixtures" % event_type)
