extends "res://tests/test_case.gd"

## Ticket 07: the Session controller with the transport stubbed — URL
## normalization/persistence, resume success/failure, live room directory,
## identity clearing on leave/roomClosed, and connection status.

const SessionScript = preload("res://app/session.gd")
const Prefs = preload("res://app/prefs.gd")
const NetScript = preload("res://net/net.gd")
const Packets = preload("res://net/packets.gd")
const StubTransport = preload("res://tests/stub_transport.gd")
const Fixtures = preload("res://tests/fixture_helpers.gd")

func _fresh_prefs(label: String) -> Prefs:
	var path := "user://test_session_%s_%d.cfg" % [label, Time.get_ticks_usec()]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return Prefs.new(path)

func _cleanup(prefs: Prefs) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs.path))

func _fixture_packet(fixture_name: String, client: String, index: int) -> Variant:
	var fixture := Fixtures.load_fixture(fixture_name)
	var stream: Array = fixture["clients"][client]
	return Packets.decode_server(JSON.stringify(stream[index]))

func _enter_room(session, stub: StubTransport, prefs: Prefs) -> void:
	prefs.set_player_id("p0")
	session.start()
	session.poll()
	stub.emit_packet(_fixture_packet("reconnect-resume.json", "alice-resumed-fresh", 0))
	stub.emit_packet(_fixture_packet("reconnect-resume.json", "alice-resumed-fresh", 1))

func test_server_url_is_normalized_and_persisted() -> void:
	var prefs := _fresh_prefs("url")
	var session := SessionScript.new(StubTransport.new(), prefs)
	assert_eq(session.server_url, NetScript.DEFAULT_URL)
	assert_true(session.set_server_url("localhost:3002"))
	assert_eq(session.server_url, "ws://localhost:3002/ws")
	assert_eq(prefs.server_url, "ws://localhost:3002/ws")
	assert_false(session.set_server_url("ftp://bad"))
	assert_eq(session.server_url, "ws://localhost:3002/ws")
	var reloaded := Prefs.new(prefs.path)
	assert_eq(reloaded.server_url, "ws://localhost:3002/ws")
	var resumed := SessionScript.new(StubTransport.new(), reloaded)
	assert_eq(resumed.server_url, "ws://localhost:3002/ws")
	_cleanup(prefs)

func test_stored_bare_server_url_is_normalized_on_load() -> void:
	var prefs := _fresh_prefs("url_load")
	prefs.set_server_url("  localhost:3003  ")
	var session := SessionScript.new(StubTransport.new(), prefs)
	assert_eq(session.server_url, "ws://localhost:3003/ws")
	assert_eq(prefs.server_url, "ws://localhost:3003/ws")
	_cleanup(prefs)

func test_connect_requests_the_room_directory() -> void:
	var prefs := _fresh_prefs("connect")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	assert_true(session.start())
	assert_eq(session.status, "connecting")
	session.poll()
	assert_eq(session.status, "open")
	assert_eq(stub.connect_calls, [NetScript.DEFAULT_URL])
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.RoomListRequest)
	_cleanup(prefs)

func test_stored_identity_resumes_on_launch() -> void:
	var prefs := _fresh_prefs("resume_ok")
	prefs.set_player_id("p0")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	assert_true(session.start())
	session.poll()
	assert_eq(stub.sent.size(), 2)
	assert_true(stub.sent[0] is Packets.Resume)
	assert_eq(stub.sent[0].player_id, "p0")
	assert_eq(stub.sent[0].last_event_id, -1)
	assert_true(stub.sent[1] is Packets.RoomListRequest)
	stub.emit_packet(_fixture_packet("reconnect-resume.json", "alice-resumed-fresh", 0))
	assert_eq(session.self_id, "p0")
	stub.emit_packet(_fixture_packet("reconnect-resume.json", "alice-resumed-fresh", 1))
	assert_true(session.view != null)
	assert_eq(session.view.room_code, "AAAA")
	assert_eq(session.last_event_id, 36)
	assert_true(session.is_in_room())
	assert_eq(prefs.player_id, "p0")
	_cleanup(prefs)

func test_failed_resume_clears_identity_and_returns_to_home() -> void:
	var prefs := _fresh_prefs("resume_fail")
	prefs.set_player_id("p0")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	assert_true(stub.sent[0] is Packets.Resume)
	stub.emit_packet(Packets.ErrorPacket.new("no_seat_found", {}))
	assert_eq(prefs.player_id, "")
	assert_eq(session.self_id, "")
	assert_false(session.is_in_room())
	assert_eq(session.status, "open")
	assert_true(session.error != null)
	assert_eq(session.error["code"], "no_seat_found")
	# Home is usable immediately: the next create goes out.
	session.set_player_name("Alice")
	assert_true(session.create_room(2))
	assert_true(stub.sent[stub.sent.size() - 1] is Packets.CreateRoom)
	_cleanup(prefs)

func test_room_directory_updates_live_and_removes_full_rooms() -> void:
	var prefs := _fresh_prefs("directory")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	var fixture := Fixtures.load_fixture("room-directory.json")
	var stream: Array = fixture["clients"]["browser"]
	var expected_counts := [0, 1, 1, 1, 0]
	for i in stream.size():
		stub.emit_packet(Packets.decode_server(JSON.stringify(stream[i])))
		assert_eq(session.rooms.size(), expected_counts[i], "step %d" % i)
		if i == 1:
			assert_eq(session.rooms[0].code, "AAAA")
			assert_eq(session.rooms[0].host, "Alice")
			assert_eq(session.rooms[0].seated, 1)
			assert_eq(session.rooms[0].capacity, 3)
	# newest-first order from the server is preserved
	var ordered = Packets.decode_server(
		'{"type":"roomList","rooms":['
		+ '{"code":"BBBB","host":"Bob","names":["Bob"],"seated":1,"capacity":2},'
		+ '{"code":"CCCC","host":"Carol","names":["Carol"],"seated":1,"capacity":2}]}'
	)
	stub.emit_packet(ordered)
	assert_eq(session.rooms.size(), 2)
	assert_eq(session.rooms[0].code, "BBBB")
	assert_eq(session.rooms[1].code, "CCCC")
	_cleanup(prefs)

func test_leave_clears_identity_and_returns_home() -> void:
	var prefs := _fresh_prefs("leave")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	_enter_room(session, stub, prefs)
	assert_true(session.is_in_room())
	session.leave()
	assert_true(stub.sent[stub.sent.size() - 1] is Packets.Leave)
	assert_eq(prefs.player_id, "")
	assert_false(session.is_in_room())
	assert_eq(session.self_id, "")
	assert_eq(session.status, "connecting")
	# The server closes the leaving socket; that opens a fresh browsing socket.
	stub.emit_disconnect()
	session.poll()
	assert_eq(stub.connect_calls.size(), 2)
	assert_eq(session.status, "open")
	assert_true(stub.sent[stub.sent.size() - 1] is Packets.RoomListRequest)
	var resumes := 0
	for packet in stub.sent:
		if packet is Packets.Resume:
			resumes += 1
	assert_eq(resumes, 1, "fresh socket must not resume the forgotten seat")
	_cleanup(prefs)

func test_intentional_leave_ignores_a_raced_room_closed_notice() -> void:
	var prefs := _fresh_prefs("leave_race")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	_enter_room(session, stub, prefs)
	session.leave()
	# A 2p match tears the room down and tells the leaving socket roomClosed.
	stub.emit_packet(Packets.RoomClosed.new("player_left", {"name": "Alice"}))
	assert_eq(session.room_closed, null)
	assert_false(session.is_in_room())
	assert_eq(prefs.player_id, "")
	stub.emit_disconnect()
	session.poll()
	assert_eq(session.status, "open")
	assert_eq(session.room_closed, null)
	_cleanup(prefs)

func test_room_closed_clears_identity_and_go_home_reconnects() -> void:
	var prefs := _fresh_prefs("room_closed")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	_enter_room(session, stub, prefs)
	stub.emit_packet(Packets.RoomClosed.new("player_left", {"name": "Bob"}))
	assert_eq(prefs.player_id, "")
	assert_false(session.is_in_room())
	assert_true(session.room_closed != null)
	assert_eq(session.room_closed["code"], "player_left")
	session.go_home()
	assert_eq(session.room_closed, null)
	assert_eq(stub.connect_calls.size(), 2)
	session.poll()
	assert_eq(session.status, "open")
	assert_true(stub.sent[stub.sent.size() - 1] is Packets.RoomListRequest)
	_cleanup(prefs)

func test_create_and_join_send_trimmed_wire_packets() -> void:
	var prefs := _fresh_prefs("send")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	stub.sent.clear()
	assert_false(session.create_room(2))
	session.set_player_name("  Alice  ")
	assert_false(session.create_room(5))
	assert_true(session.create_room(3))
	assert_true(stub.sent[0] is Packets.CreateRoom)
	assert_eq(stub.sent[0].name, "Alice")
	assert_eq(stub.sent[0].capacity, 3)
	assert_true(session.join_room("  abcd "))
	assert_true(stub.sent[1] is Packets.JoinRoom)
	assert_eq(stub.sent[1].room_code, "ABCD")
	assert_eq(stub.sent[1].name, "Alice")
	_cleanup(prefs)

func test_changing_server_url_keeps_identity_until_resume_fails() -> void:
	var prefs := _fresh_prefs("url_change")
	prefs.set_player_id("p0")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	assert_true(session.set_server_url("https://example.trycloudflare.com"))
	assert_eq(session.server_url, "wss://example.trycloudflare.com/ws")
	assert_eq(prefs.server_url, "wss://example.trycloudflare.com/ws")
	assert_eq(prefs.player_id, "p0", "a URL typo fix must not lose the stored identity")
	assert_eq(stub.connect_calls[stub.connect_calls.size() - 1], "wss://example.trycloudflare.com/ws")
	session.poll()
	assert_eq(session.status, "open")
	assert_true(stub.sent[stub.sent.size() - 1] is Packets.RoomListRequest)
	var resumes := 0
	for packet in stub.sent:
		if packet is Packets.Resume:
			resumes += 1
	assert_eq(resumes, 2, "the stored identity tries to resume on the new URL")
	# If the new server does not know that seat, the failure clears it.
	stub.emit_packet(Packets.ErrorPacket.new("no_seat_found", {}))
	assert_eq(prefs.player_id, "")
	_cleanup(prefs)

func test_name_and_reduced_motion_persist_in_user_dir() -> void:
	var prefs := _fresh_prefs("persist")
	var session := SessionScript.new(StubTransport.new(), prefs)
	session.set_player_name("Alice")
	session.set_reduced_motion(true)
	var reloaded := Prefs.new(prefs.path)
	assert_eq(reloaded.player_name, "Alice")
	assert_true(reloaded.reduced_motion)
	var session2 := SessionScript.new(StubTransport.new(), reloaded)
	assert_eq(session2.player_name, "Alice")
	assert_true(session2.reduced_motion)
	_cleanup(prefs)

func test_narration_speed_persists_and_validates() -> void:
	var prefs := _fresh_prefs("speed")
	var session := SessionScript.new(StubTransport.new(), prefs)
	assert_true(is_equal_approx(session.narration_speed, Prefs.SPEED_NORMAL))
	session.set_narration_speed(Prefs.SPEED_SLOW)
	assert_true(is_equal_approx(session.narration_speed, Prefs.SPEED_SLOW))
	assert_true(is_equal_approx(prefs.narration_speed, Prefs.SPEED_SLOW))
	session.set_narration_speed(0.9)
	assert_true(is_equal_approx(session.narration_speed, Prefs.SPEED_SLOW), "off-preset speed is ignored")
	session.set_narration_speed(Prefs.SPEED_FAST)
	var reloaded := Prefs.new(prefs.path)
	assert_true(is_equal_approx(reloaded.narration_speed, Prefs.SPEED_FAST))
	var session2 := SessionScript.new(StubTransport.new(), reloaded)
	assert_true(is_equal_approx(session2.narration_speed, Prefs.SPEED_FAST))
	var config := ConfigFile.new()
	config.load(prefs.path)
	config.set_value("client", "narration_speed", 9.9)
	config.save(prefs.path)
	var corrupt := Prefs.new(prefs.path)
	assert_true(is_equal_approx(corrupt.narration_speed, Prefs.SPEED_NORMAL), "corrupt speed falls back to normal")
	_cleanup(prefs)

func test_disconnect_marks_connection_closed_and_retry_reconnects() -> void:
	var prefs := _fresh_prefs("retry")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	assert_eq(session.status, "open")
	stub.emit_disconnect()
	assert_eq(session.status, "closed")
	assert_true(session.reconnect())
	session.poll()
	assert_eq(session.status, "open")
	assert_eq(stub.connect_calls.size(), 2)
	_cleanup(prefs)

## --- Ticket 08: lobby actions and phase transition ---

func _lobby_snapshot(code: String, capacity: int, names: Array) -> Packets.Snapshot:
	var players: Array = []
	for i in names.size():
		players.append({"id": "p%d" % i, "name": names[i], "robot": false})
	var view := {
		"phase": "lobby",
		"roomCode": code,
		"capacity": capacity,
		"players": players,
		"hand": [],
		"log": [],
		"logSeq": 0,
		"roster": {},
	}
	for i in names.size():
		view["roster"]["p%d" % i] = names[i]
	return Packets.Snapshot.new(view, 0, [])

func _enter_lobby(session, stub: StubTransport, prefs: Prefs, capacity: int = 2, names: Array = ["Alice"]) -> void:
	session.start()
	session.poll()
	stub.emit_packet(Packets.Hello.new("p0", "ABCD"))
	stub.emit_packet(_lobby_snapshot("ABCD", capacity, names))

func test_start_with_robots_sends_packet_and_stale_press_is_silent() -> void:
	var prefs := _fresh_prefs("robots")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	_enter_lobby(session, stub, prefs)
	stub.sent.clear()
	assert_true(session.start_with_robots())
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.StartWithRobots)
	# The engine deals a round and folds into the round phase.
	stub.emit_packet(Packets.EventPacket.new(1, {
		"type": "roundStarted",
		"roundNumber": 1,
		"deckCount": 10,
		"faceUpRemoved": [],
		"firstPlayerId": "p0",
	}))
	assert_eq(session.view.phase, "round")
	stub.sent.clear()
	assert_false(session.start_with_robots(), "stale press after start is silent")
	assert_eq(stub.sent.size(), 0)
	assert_eq(session.error, null, "stale press shows no error banner")
	_cleanup(prefs)

func test_full_lobby_auto_starts_into_round_and_rejects_robot_press() -> void:
	var prefs := _fresh_prefs("full_lobby")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	_enter_lobby(session, stub, prefs, 2, ["Alice", "Bob"])
	stub.sent.clear()
	assert_false(session.start_with_robots(), "a full lobby needs no robots")
	assert_eq(stub.sent.size(), 0)
	# Auto-start: the server's roundStarted event moves the folded view into round.
	stub.emit_packet(Packets.EventPacket.new(1, {
		"type": "roundStarted",
		"roundNumber": 1,
		"deckCount": 10,
		"faceUpRemoved": [],
		"firstPlayerId": "p0",
	}))
	assert_eq(session.view.phase, "round")
	_cleanup(prefs)


func test_locale_auto_detects_system_and_persists_override() -> void:
	var prefs := _fresh_prefs("locale")
	assert_eq(prefs.locale, "")
	var session := SessionScript.new(StubTransport.new(), prefs)
	assert_eq(session.locale, SessionScript.system_locale())
	assert_true(session.locale == "en" or session.locale == "zh")
	var changes := [0]
	session.changed.connect(func(): changes[0] += 1)
	session.set_locale("zh")
	assert_eq(session.locale, "zh")
	assert_eq(prefs.locale, "zh")
	assert_true(changes[0] >= 1)
	var reloaded := Prefs.new(prefs.path)
	assert_eq(reloaded.locale, "zh")
	var session2 := SessionScript.new(StubTransport.new(), reloaded)
	assert_eq(session2.locale, "zh")
	session2.set_locale("en")
	assert_eq(session2.locale, "en")
	assert_eq(reloaded.locale, "en")
	session2.set_locale("zh")
	assert_eq(session2.locale, "zh")
	# Invalid values are ignored.
	session2.set_locale("fr")
	assert_eq(session2.locale, "zh")
	_cleanup(prefs)

func test_zh_locale_formats_the_log_and_chat_through_the_session_locale() -> void:
	var prefs := _fresh_prefs("zh_screen")
	prefs.set_locale("zh")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	assert_eq(session.locale, "zh")
	stub.emit_packet(Packets.Hello.new("p0", "ABCD"))
	stub.emit_packet(Packets.Snapshot.new({
		"phase": "round", "roomCode": "ABCD", "capacity": 2, "tokenTarget": 7, "roundNumber": 1,
		"players": [
			{"id": "p0", "name": "小明", "robot": false, "tokens": 0, "out": false, "protected": false, "discardPile": [], "handCount": 1},
			{"id": "p1", "name": "小雯", "robot": false, "tokens": 0, "out": false, "protected": false, "discardPile": [], "handCount": 1},
		],
		"currentTurn": "p0", "pendingChoice": null, "deckCount": 10, "burnedCount": 1, "faceUpRemoved": [],
		"roundWinnerIds": [], "matchWinnerId": null,
		"hand": [{"rank": 1, "name": "Guard"}], "log": [], "logSeq": 0, "roster": {"p0": "小明", "p1": "小雯"},
	}, 0, []))
	stub.emit_packet(Packets.EventPacket.new(1, {
		"type": "cardPlayed", "playerId": "p0", "card": {"rank": 1, "name": "Guard"}, "which": 0,
	}))
	assert_eq(session.view.log.size(), 1)
	assert_eq(session.locale, "zh")
	_cleanup(prefs)
