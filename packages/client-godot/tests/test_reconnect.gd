extends "res://tests/test_case.gd"

## Ticket 11: socket-drop auto-reconnect with lastEventId resume fold,
## snapshot + replay without double-apply, identity clearing/fallback to Home,
## intentional leave never resuming, and the Game reconnect banner + away
## badges.

const SessionScript = preload("res://app/session.gd")
const Prefs = preload("res://app/prefs.gd")
const Packets = preload("res://net/packets.gd")
const View = preload("res://game/view.gd")
const Messages = preload("res://game/messages.gd")
const Helpers = preload("res://tests/view_helpers.gd")
const Fixtures = preload("res://tests/fixture_helpers.gd")
const StubTransport = preload("res://tests/stub_transport.gd")
const GameScene = preload("res://screens/game.tscn")
const StubMoment = preload("res://tests/stub_moment.gd")

func _fresh_prefs(label: String) -> Prefs:
	var path := "user://test_reconnect_%s_%d.cfg" % [label, Time.get_ticks_usec()]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var prefs := Prefs.new(path)
	prefs.set_locale("en")
	return prefs

func _cleanup(prefs: Prefs) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs.path))

func _packet(raw: Dictionary) -> Variant:
	return Packets.decode_server(JSON.stringify(raw))

func _feed_stream(session, stub: StubTransport, stream: Array) -> void:
	for raw in stream:
		stub.emit_packet(_packet(raw))

func test_drop_auto_reconnects_with_last_event_id_and_replay_does_not_double_apply() -> void:
	var prefs := _fresh_prefs("resume_fold")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	var fixture := Fixtures.load_fixture("reconnect-resume.json")
	_feed_stream(session, stub, fixture["clients"]["alice-initial"])
	assert_true(session.view != null)
	assert_eq(session.last_event_id, 32)
	assert_eq(session.view.deck_count, 8)
	assert_eq(session.view.hand.size(), 1)
	assert_eq(prefs.player_id, "p0")
	# The socket drops while seated: the view stays, status shows reconnecting.
	stub.emit_disconnect()
	assert_eq(session.status, "connecting")
	assert_true(session.reconnecting)
	assert_true(session.view != null, "kept view survives the drop")
	assert_eq(session.last_event_id, 32)
	# poll advances the auto-reconnect attempt; the next poll opens and resumes.
	session.poll()
	assert_eq(stub.connect_calls.size(), 2)
	session.poll()
	assert_eq(session.status, "open")
	var resumes: Array = []
	for packet in stub.sent:
		if packet is Packets.Resume:
			resumes.append(packet)
	assert_eq(resumes.size(), 1)
	assert_eq(resumes[0].player_id, "p0")
	assert_eq(resumes[0].last_event_id, 32, "resume carries the last applied event id")
	# Replay: hello + snapshot + missed events. The kept view ignores the
	# snapshot and folds only newer events, so nothing double-applies.
	_feed_stream(session, stub, fixture["clients"]["alice-resumed"])
	assert_false(session.reconnecting)
	assert_eq(session.status, "open")
	assert_eq(session.last_event_id, 36)
	assert_eq(
		Helpers.canonical_game_state(View.view_to_dict(session.view)),
		Helpers.canonical_game_state(fixture["views"]["alice-resumed"]),
		"kept-view resume matches the fixture expected state",
	)
	assert_eq(session.view.hand.size(), 2)
	assert_eq(session.view.deck_count, 7)
	# Identity persisted across a reload.
	var reloaded := Prefs.new(prefs.path)
	assert_eq(reloaded.player_id, "p0")
	_cleanup(prefs)

func test_failed_reconnect_clears_identity_and_falls_back_to_home() -> void:
	var prefs := _fresh_prefs("resume_gone")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	var fixture := Fixtures.load_fixture("reconnect-resume.json")
	_feed_stream(session, stub, fixture["clients"]["alice-initial"])
	stub.emit_disconnect()
	session.poll()
	session.poll()
	assert_eq(session.status, "open")
	# The room is gone: the server rejects the resume.
	stub.emit_packet(Packets.ErrorPacket.new("no_seat_found", {}))
	assert_eq(prefs.player_id, "")
	assert_false(session.reconnecting)
	assert_false(session.is_in_room())
	assert_eq(session.status, "open")
	assert_eq(session.error["code"], "no_seat_found")
	# Home is immediately usable — no stuck state.
	session.set_player_name("Alice")
	assert_true(session.create_room(2))
	assert_true(stub.sent[stub.sent.size() - 1] is Packets.CreateRoom)
	_cleanup(prefs)

func test_deliberate_leave_never_auto_resumes() -> void:
	var prefs := _fresh_prefs("leave_no_resume")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	var fixture := Fixtures.load_fixture("reconnect-resume.json")
	_feed_stream(session, stub, fixture["clients"]["alice-initial"])
	session.leave()
	assert_eq(prefs.player_id, "")
	assert_false(session.is_in_room())
	assert_false(session.reconnecting)
	stub.emit_disconnect()
	session.poll()
	session.poll()
	assert_eq(session.status, "open")
	assert_eq(session.reconnecting, false)
	for packet in stub.sent:
		assert_false(packet is Packets.Resume, "intentional leave never sends resume")
	assert_false(session.is_in_room())
	_cleanup(prefs)

func _round_view() -> Dictionary:
	return {
		"phase": "round",
		"roomCode": "ABCD",
		"capacity": 2,
		"tokenTarget": 7,
		"roundNumber": 1,
		"players": [
			{"id": "p0", "name": "Alice", "robot": false, "tokens": 0, "out": false, "protected": false, "discardPile": [], "handCount": 1},
			{"id": "p1", "name": "Bob", "robot": false, "tokens": 0, "out": false, "protected": false, "discardPile": [], "handCount": 1},
		],
		"currentTurn": "p0",
		"pendingChoice": null,
		"deckCount": 10,
		"burnedCount": 1,
		"faceUpRemoved": [],
		"roundWinnerIds": [],
		"matchWinnerId": null,
		"hand": [{"rank": 1, "name": "Guard"}],
		"log": [],
		"logSeq": 0,
		"roster": {"p0": "Alice", "p1": "Bob"},
	}

func _seat_labels(seat: Node) -> Array:
	var out: Array = []
	_collect_labels(seat, out)
	return out

func _collect_labels(node: Node, out: Array) -> void:
	if node is Label:
		out.append(node.text)
	for child in node.get_children():
		_collect_labels(child, out)

func test_game_shows_reconnect_banner_and_away_badges() -> void:
	var prefs := _fresh_prefs("game_banner")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	stub.emit_packet(Packets.Hello.new("p0", "ABCD"))
	stub.emit_packet(Packets.Snapshot.new(_round_view(), 0, []))
	var game = GameScene.instantiate()
	game.bind(session)
	game.director.moment_factory = func(_moment):
		return StubMoment.new()
	# Away badges follow playerGone / playerBack.
	var ring: Control = game.get_node("%TableRing")
	var seat: Control = ring.get_child(ring.get_child_count() - 1)
	assert_false(_seat_labels(seat).has(Messages.t("en", "table.reconnecting")))
	stub.emit_packet(Packets.PlayerGone.new("p1", "Bob"))
	seat = ring.get_child(ring.get_child_count() - 1)
	assert_true(_seat_labels(seat).has(Messages.t("en", "table.reconnecting")))
	stub.emit_packet(Packets.PlayerBack.new("p1", "Bob"))
	seat = ring.get_child(ring.get_child_count() - 1)
	assert_false(_seat_labels(seat).has(Messages.t("en", "table.reconnecting")))
	# Socket drop while seated: reconnecting banner shows, input locks.
	assert_false(game.get_node("%ReconnectBanner").visible)
	stub.emit_disconnect()
	assert_true(game.get_node("%ReconnectBanner").visible)
	assert_true(game.interaction.busy, "input locks while reconnecting")
	# Reconnect + hello clears the banner and unlocks.
	session.poll()
	session.poll()
	stub.emit_packet(Packets.Hello.new("p0", "ABCD"))
	stub.emit_packet(Packets.Snapshot.new(_round_view(), 0, []))
	assert_false(game.get_node("%ReconnectBanner").visible)
	assert_false(game.interaction.busy)
	game.director.clear()
	game.free()
	_cleanup(prefs)


func test_reconnect_does_not_recreate_a_connecting_socket_every_poll() -> void:
	# A real WebSocketPeer connects asynchronously (is_open false while
	# CONNECTING); the session must wait for that attempt instead of calling
	# connect_to again on every frame.
	var prefs := _fresh_prefs("slow_connect")
	var stub := StubTransport.new()
	stub.auto_open = false
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	stub.complete_connect()
	session.poll()
	assert_eq(session.status, "open")
	var fixture := Fixtures.load_fixture("reconnect-resume.json")
	_feed_stream(session, stub, fixture["clients"]["alice-initial"])
	stub.emit_disconnect()
	session.poll()
	assert_eq(stub.connect_calls.size(), 2)
	# Several polls while the new socket is still CONNECTING must not churn it.
	for i in 5:
		session.poll()
	assert_eq(stub.connect_calls.size(), 2, "one in-flight reconnect attempt")
	assert_eq(session.status, "connecting")
	stub.complete_connect()
	session.poll()
	assert_eq(session.status, "open")
	var resumes := 0
	for packet in stub.sent:
		if packet is Packets.Resume:
			resumes += 1
	assert_eq(resumes, 1)
	_cleanup(prefs)
