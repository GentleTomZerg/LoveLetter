extends "res://tests/test_case.gd"

## Ticket 02: every ClientPacket encodes to its exact wire shape and invalid
## packets are rejected; malformed server packets decode to null.

const Packets = preload("res://net/packets.gd")

## Godot's JSON.stringify sorts object keys, and JSON.parse_string turns every
## number into a float — so compare canonical encodings of both sides (content
## equality, independent of key order and int/float representation).
func _canonical(value: Dictionary) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(value)))

func _expect_encoding(packet: Variant, expected: Dictionary, label: String = "") -> String:
	var raw: String = Packets.encode_client(packet)
	var tag := label if label != "" else JSON.stringify(expected)
	assert_true(raw != "", "empty encoding for %s" % tag)
	if raw == "":
		return raw
	var parsed: Variant = JSON.parse_string(raw)
	assert_eq(JSON.stringify(parsed), _canonical(expected), tag)
	return raw

func test_every_client_packet_encodes_to_the_wire_shape() -> void:
	_expect_encoding(Packets.CreateRoom.new("Alice", 3), {"type": "createRoom", "name": "Alice", "capacity": 3})
	_expect_encoding(Packets.JoinRoom.new("ABCD", "Bob"), {"type": "joinRoom", "roomCode": "ABCD", "name": "Bob"})

	var zero := _expect_encoding(Packets.PlayCard.new(0), {"type": "playCard", "which": 0})
	assert_contains(zero, '"which":0')
	var one := _expect_encoding(Packets.PlayCard.new(1), {"type": "playCard", "which": 1})
	assert_contains(one, '"which":1')

	_expect_encoding(
		Packets.Choose.new({"kind": "guard", "targetPlayerId": "p1", "namedRank": 3}),
		{"type": "choice", "choice": {"kind": "guard", "targetPlayerId": "p1", "namedRank": 3}},
		"guard choice",
	)
	for kind in ["priest", "baron", "prince", "king"]:
		_expect_encoding(
			Packets.Choose.new({"kind": kind, "targetPlayerId": "p1"}),
			{"type": "choice", "choice": {"kind": kind, "targetPlayerId": "p1"}},
			"%s choice" % kind,
		)

	_expect_encoding(Packets.NextRound.new(), {"type": "nextRound"})
	_expect_encoding(Packets.Rematch.new(), {"type": "rematch"})
	_expect_encoding(Packets.Leave.new(), {"type": "leave"})
	_expect_encoding(Packets.Resume.new("p0", 7), {"type": "resume", "playerId": "p0", "lastEventId": 7})
	_expect_encoding(Packets.StartWithRobots.new(), {"type": "startWithRobots"})
	_expect_encoding(Packets.SendChat.new("hello"), {"type": "chat", "text": "hello"})
	_expect_encoding(Packets.RequestRoomList.new(), {"type": "roomList"})

func test_encoded_packets_parse_to_the_expected_json_shape() -> void:
	var packets := [
		Packets.CreateRoom.new("Alice", 4),
		Packets.JoinRoom.new("ABCD", "Bob"),
		Packets.PlayCard.new(1),
		Packets.Choose.new({"kind": "baron", "targetPlayerId": "p0"}),
		Packets.NextRound.new(),
		Packets.Rematch.new(),
		Packets.Leave.new(),
		Packets.Resume.new("p1", 42),
		Packets.StartWithRobots.new(),
		Packets.SendChat.new("hi"),
		Packets.RequestRoomList.new(),
	]
	for packet in packets:
		var raw: String = Packets.encode_client(packet)
		assert_true(raw != "", "empty encoding for %s" % packet.type)
		var parsed: Variant = JSON.parse_string(raw)
		assert_true(typeof(parsed) == TYPE_DICTIONARY, raw)
		assert_eq(parsed["type"], packet.type, raw)

func test_wire_shaped_dictionaries_encode_too() -> void:
	_expect_encoding({"type": "nextRound"}, {"type": "nextRound"})
	_expect_encoding({"type": "playCard", "which": 1}, {"type": "playCard", "which": 1})
	_expect_encoding(
		{"type": "resume", "playerId": "p0", "lastEventId": -1},
		{"type": "resume", "playerId": "p0", "lastEventId": -1},
	)

func test_invalid_client_packets_are_rejected() -> void:
	assert_eq(Packets.encode_client(null), "")
	assert_eq(Packets.encode_client("playCard"), "")
	assert_eq(Packets.encode_client({"type": "bogus"}), "")
	assert_eq(Packets.encode_client(Packets.PlayCard.new(2)), "")
	assert_eq(Packets.encode_client({"type": "createRoom", "name": "Alice", "capacity": 5}), "")
	assert_eq(Packets.encode_client({"type": "createRoom", "name": "Alice", "capacity": 2.5}), "")
	assert_eq(Packets.encode_client({"type": "joinRoom", "roomCode": "ABCD"}), "")
	assert_eq(Packets.encode_client({"type": "choice", "choice": {"kind": "guard", "targetPlayerId": "p1"}}), "")
	assert_eq(Packets.encode_client({"type": "choice", "choice": {"kind": "guard", "targetPlayerId": "p1", "namedRank": 9}}), "")
	assert_eq(Packets.encode_client({"type": "choice", "choice": {"kind": "wizard", "targetPlayerId": "p1"}}), "")
	assert_eq(Packets.encode_client({"type": "resume", "playerId": "p0"}), "")
	assert_eq(Packets.encode_client({"type": "chat"}), "")

func test_malformed_server_packets_decode_to_null() -> void:
	assert_eq(Packets.decode_server("not json"), null)
	assert_eq(Packets.decode_server("[1, 2]"), null)
	assert_eq(Packets.decode_server('{"type":"bogus"}'), null)
	assert_eq(Packets.decode_server('{"type":"hello"}'), null)
	assert_eq(Packets.decode_server('{"type":"snapshot","view":{}}'), null)
	assert_eq(Packets.decode_server('{"type":"snapshot","view":{},"lastEventId":0,"away":"p0"}'), null)
	assert_eq(Packets.decode_server('{"type":"error"}'), null)
	assert_eq(Packets.decode_server('{"type":"error","code":"x","params":[1]}'), null)
	assert_eq(Packets.decode_server('{"type":"roomList","rooms":[{"code":"AAAA"}]}'), null)
	assert_eq(Packets.decode_server('{"type":"chat","message":{"from":"p0"}}'), null)
