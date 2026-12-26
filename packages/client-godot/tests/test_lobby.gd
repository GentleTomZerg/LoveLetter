extends "res://tests/test_case.gd"

## Lobby — "the table before the deal": seats preview at the game's own ring
## positions, inlaid room code, copy-code / copy-invite inscriptions, status,
## wax-seal Start with robots, Leave, and the shared chat drawer. EN / 中文.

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
	var prefs := Prefs.new(path)
	prefs.set_locale("en")
	return prefs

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

func _labels(node: Node) -> Array:
	var out: Array = []
	_collect_labels(node, out)
	return out

func test_lobby_renders_code_seats_status_invite_and_start_robots() -> void:
	var parts := _session_with_lobby("render", ["Alice", "Bob"], 3)
	var session = parts[0]
	var stub: StubTransport = parts[1]
	var prefs: Prefs = parts[2]
	var lobby = LobbyScene.instantiate()
	lobby.bind(session)
	var seat_labels := _labels(lobby.seats)
	assert_true(seat_labels.has("Alice"))
	assert_true(seat_labels.has("Bob"))
	assert_true(seat_labels.has(Messages.t("en", "lobby.waiting")), "the empty seat shows Waiting…")
	assert_true(seat_labels.has(Messages.t("en", "lobby.you")), "self is marked you")
	assert_contains(lobby.status_label.text, "2/3")
	assert_eq(lobby.copy_code_button.text, Messages.t("en", "lobby.copyCode"))
	assert_eq(lobby.copy_invite_button.text, Messages.t("en", "lobby.copyInvite"))
	assert_true(lobby.start_robots_button.visible)
	assert_false(lobby.start_robots_button.disabled)
	assert_true(lobby.leave_button.visible)
	# Start with robots sends the packet.
	stub.sent.clear()
	lobby.start_robots_button.pressed.emit()
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.StartWithRobots)
	# Copying flashes "Copied!" on the pressed action.
	lobby.copy_code_button.pressed.emit()
	assert_eq(lobby.copy_code_button.text, Messages.t("en", "lobby.copied"))
	# Translated error banner + dismiss.
	stub.emit_packet(Packets.ErrorPacket.new("room_full", {}))
	assert_true(lobby.error_banner.visible)
	assert_eq(lobby.error_banner.text, Messages.t_code("en", "room_full", {}))
	lobby.error_banner.pressed.emit()
	assert_false(lobby.error_banner.visible)
	lobby.free()
	_cleanup(prefs)

func test_lobby_marks_robots_and_away_seats() -> void:
	var parts := _session_with_lobby("markers", ["Alice"], 2)
	var session = parts[0]
	var stub: StubTransport = parts[1]
	var prefs: Prefs = parts[2]
	stub.emit_packet(Packets.EventPacket.new(1, {
		"type": "playerJoined",
		"player": {"id": "r1", "name": "Robot 1", "robot": true},
	}))
	var lobby = LobbyScene.instantiate()
	lobby.bind(session)
	var seat_labels := _labels(lobby.seats)
	assert_true(seat_labels.has("Robot 1"))
	assert_true(seat_labels.has(Messages.t("en", "table.robot")))
	stub.emit_packet(Packets.PlayerGone.new("p0", "Alice"))
	seat_labels = _labels(lobby.seats)
	assert_true(seat_labels.has(Messages.t("en", "lobby.reconnecting")))
	lobby.free()
	_cleanup(prefs)

func test_lobby_leave_clears_identity_and_returns_home() -> void:
	var parts := _session_with_lobby("leave", ["Alice"], 2)
	var session = parts[0]
	var stub: StubTransport = parts[1]
	var prefs: Prefs = parts[2]
	var lobby = LobbyScene.instantiate()
	lobby.bind(session)
	lobby.leave_button.pressed.emit()
	assert_false(session.is_in_room())
	assert_eq(prefs.player_id, "")
	assert_true(stub.sent[stub.sent.size() - 1] is Packets.Leave)
	lobby.free()
	_cleanup(prefs)

func test_lobby_chat_drawer_opens_sends_and_stays_open() -> void:
	var parts := _session_with_lobby("chat", ["Alice"], 2)
	var session = parts[0]
	var stub: StubTransport = parts[1]
	var prefs: Prefs = parts[2]
	var lobby = LobbyScene.instantiate()
	lobby.bind(session)
	assert_false(lobby.drawer.visible)
	lobby.chat_toggle.pressed.emit()
	assert_true(lobby.drawer.visible)
	assert_eq(lobby.drawer.active, "chat")
	stub.emit_packet(Packets.ChatLog.new([Packets.ChatMessage.new("p1", "Bob", "hello")]))
	var drawer_labels := _labels(lobby.drawer._list)
	assert_true(drawer_labels.has("Bob"))
	assert_true(drawer_labels.has("hello"))
	lobby.drawer._chat_input.text = "  hi there  "
	stub.sent.clear()
	lobby.drawer._send.pressed.emit()
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.Chat)
	assert_eq(stub.sent[0].text, "hi there")
	assert_true(lobby.drawer.visible, "sending keeps the drawer open")
	assert_eq(lobby.drawer._chat_input.text, "")
	stub.emit_packet(Packets.ChatPacket.new(Packets.ChatMessage.new("p0", "Alice", "hi there")))
	drawer_labels = _labels(lobby.drawer._list)
	assert_true(drawer_labels.has(Messages.t("en", "common.you")))
	assert_true(drawer_labels.has("hi there"))
	lobby.drawer._close_button.pressed.emit()
	assert_false(lobby.drawer.visible)
	assert_true(lobby.chat_toggle.dot, "a message while closed leaves the unread dot")
	lobby.free()
	_cleanup(prefs)

func test_lobby_zh_copy_and_drawer() -> void:
	var parts := _session_with_lobby("zh", ["Alice"], 2)
	var session = parts[0]
	var stub: StubTransport = parts[1]
	var prefs: Prefs = parts[2]
	var lobby = LobbyScene.instantiate()
	lobby.bind(session)
	session.set_locale("zh")
	assert_true(lobby.status_label.text.contains("已就座"))
	assert_true(_labels(lobby.seats).has(Messages.t("zh", "lobby.waiting")))
	assert_eq(lobby.leave_button.text, "离开游戏")
	assert_eq(lobby.copy_code_button.text, "复制代码")
	lobby.chat_toggle.pressed.emit()
	stub.emit_packet(Packets.ChatLog.new([Packets.ChatMessage.new("p1", "小雯", "祝你好运！")]))
	assert_true(_labels(lobby.drawer._list).has("祝你好运！"))
	assert_eq(lobby.drawer._send.text, "发送")
	assert_eq(lobby.drawer._chat_input.placeholder_text, "说点什么…")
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

func test_invite_url_and_text_derive_from_the_ws_url() -> void:
	assert_eq(LobbyScript.invite_url("ws://localhost:3001/ws", "ABCD"), "http://localhost:3001/?room=ABCD")
	assert_eq(LobbyScript.invite_url("wss://x.trycloudflare.com/ws", "WXYZ"), "https://x.trycloudflare.com/?room=WXYZ")
	assert_contains(LobbyScript.invite_text("en", "ws://localhost:3001/ws", "ABCD"), "ABCD")
	assert_contains(LobbyScript.invite_text("en", "ws://localhost:3001/ws", "ABCD"), "Join Love Letter")
	assert_contains(LobbyScript.invite_text("zh", "ws://localhost:3001/ws", "ABCD"), "来玩 Love Letter")
	assert_eq(LobbyScript.invite_text("zh", "ws://localhost:3001/ws", ""), "房间 ")
