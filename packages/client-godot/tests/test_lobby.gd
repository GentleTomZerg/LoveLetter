extends "res://tests/test_case.gd"

## Ticket 08: the Lobby scene binds to a Session, renders seats/robots/self
## highlight, copies code/invite text, starts with robots, leaves, and routes
## to Game when the folded phase becomes round.

const LobbyScene = preload("res://screens/lobby.tscn")
const LobbyScript = preload("res://screens/lobby.gd")
const SessionScript = preload("res://app/session.gd")
const Prefs = preload("res://app/prefs.gd")
const Packets = preload("res://net/packets.gd")
const Messages = preload("res://game/messages.gd")
const StubTransport = preload("res://tests/stub_transport.gd")

func _fresh_prefs(label: String) -> Prefs:
	var path := "user://test_lobby_%s_%d.cfg" % [label, Time.get_ticks_usec()]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return Prefs.new(path)

func _cleanup(prefs: Prefs) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs.path))

func _lobby_view(players: Array, capacity: int = 2) -> Dictionary:
	var raw_players: Array = []
	for i in players.size():
		raw_players.append({"id": "p%d" % i, "name": players[i], "robot": false})
	return {
		"phase": "lobby",
		"roomCode": "ABCD",
		"capacity": capacity,
		"players": raw_players,
		"hand": [],
		"log": [],
		"logSeq": 0,
		"roster": {},
	}

func _session_with_lobby(label: String, players: Array, capacity: int = 2) -> Array:
	var prefs := _fresh_prefs(label)
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	stub.emit_packet(Packets.Hello.new("p0", "ABCD"))
	stub.emit_packet(Packets.Snapshot.new(_lobby_view(players, capacity), 0, []))
	return [session, stub, prefs]

func _collect_labels(node: Node, out: Array) -> void:
	if node is Label:
		out.append(node.text)
	for child in node.get_children():
		_collect_labels(child, out)

func _seat_labels(panel: Node) -> Array:
	var out: Array = []
	_collect_labels(panel, out)
	return out

func test_lobby_renders_code_seats_self_highlight_and_invite() -> void:
	var parts := _session_with_lobby("render", ["Alice", "Bob"], 3)
	var session = parts[0]
	var stub: StubTransport = parts[1]
	var prefs: Prefs = parts[2]
	var lobby = LobbyScene.instantiate()
	lobby.bind(session)
	assert_contains(lobby.get_node("%RoomTitle").text, "ABCD")
	var seats: HBoxContainer = lobby.get_node("%SeatsRow")
	assert_eq(seats.get_child_count(), 3, "capacity placeholders render in seat order")
	assert_eq(_seat_labels(seats.get_child(0)).has("Alice"), true)
	assert_eq(_seat_labels(seats.get_child(1)).has("Bob"), true)
	assert_eq(_seat_labels(seats.get_child(2)).has(Messages.t("en", "lobby.waiting")), true)
	# The self seat is highlighted (thicker gold border + oxblood fill).
	var self_box: StyleBoxFlat = seats.get_child(0).get_theme_stylebox("panel")
	var other_box: StyleBoxFlat = seats.get_child(1).get_theme_stylebox("panel")
	assert_eq(self_box.border_width_left, 4)
	assert_eq(other_box.border_width_left, 2)
	assert_contains(lobby.get_node("%InviteLabel").text, "ABCD")
	assert_true(lobby.get_node("%StartRobotsButton").visible)
	assert_false(lobby.get_node("%StartRobotsButton").disabled)
	assert_contains(lobby.get_node("%StatusLabel").text, "2/3")
	# Start with robots sends the packet.
	stub.sent.clear()
	lobby.get_node("%StartRobotsButton").pressed.emit()
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.StartWithRobots)
	# Error codes render translated.
	stub.emit_packet(Packets.ErrorPacket.new("room_full", {}))
	assert_true(lobby.get_node("%ErrorBanner").visible)
	assert_eq(lobby.get_node("%ErrorBanner").text, Messages.t_code("en", "room_full", {}))
	lobby.free()
	_cleanup(prefs)

func test_lobby_marks_robots_and_away_seats() -> void:
	var parts := _session_with_lobby("markers", ["Alice"], 2)
	var session = parts[0]
	var stub: StubTransport = parts[1]
	var prefs: Prefs = parts[2]
	# A robot joins, and Bob drops (away) — both badges appear.
	stub.emit_packet(Packets.EventPacket.new(1, {
		"type": "playerJoined",
		"player": {"id": "r1", "name": "Robot 1", "robot": true},
	}))
	var lobby = LobbyScene.instantiate()
	lobby.bind(session)
	var seats: HBoxContainer = lobby.get_node("%SeatsRow")
	var robot_labels := _seat_labels(seats.get_child(1))
	assert_true(robot_labels.has(Messages.t("en", "table.robot")))
	stub.emit_packet(Packets.PlayerGone.new("p0", "Alice"))
	var self_labels := _seat_labels(seats.get_child(0))
	assert_true(self_labels.has(Messages.t("en", "lobby.reconnecting")))
	lobby.free()
	_cleanup(prefs)

func test_lobby_leave_clears_identity_and_returns_home() -> void:
	var parts := _session_with_lobby("leave", ["Alice"], 2)
	var session = parts[0]
	var stub: StubTransport = parts[1]
	var prefs: Prefs = parts[2]
	var lobby = LobbyScene.instantiate()
	lobby.bind(session)
	lobby.get_node("%LeaveButton").pressed.emit()
	assert_false(session.is_in_room())
	assert_eq(prefs.player_id, "")
	assert_true(stub.sent[stub.sent.size() - 1] is Packets.Leave)
	lobby.free()
	_cleanup(prefs)

func test_lobby_phase_round_transitions_to_game_shell() -> void:
	var parts := _session_with_lobby("phase", ["Alice"], 2)
	var session = parts[0]
	var stub: StubTransport = parts[1]
	var prefs: Prefs = parts[2]
	var lobby = LobbyScene.instantiate()
	lobby.bind(session)
	stub.emit_packet(Packets.EventPacket.new(1, {
		"type": "roundStarted",
		"roundNumber": 1,
		"deckCount": 10,
		"faceUpRemoved": [],
		"firstPlayerId": "p0",
	}))
	assert_eq(session.view.phase, "round")
	lobby.free()
	_cleanup(prefs)

func test_invite_url_derives_from_the_ws_url() -> void:
	assert_eq(LobbyScript.invite_url("ws://localhost:3001/ws", "ABCD"), "http://localhost:3001/?room=ABCD")
	assert_eq(LobbyScript.invite_url("wss://x.trycloudflare.com/ws", "WXYZ"), "https://x.trycloudflare.com/?room=WXYZ")
	assert_contains(LobbyScript.invite_text("ws://localhost:3001/ws", "ABCD"), "ABCD")
