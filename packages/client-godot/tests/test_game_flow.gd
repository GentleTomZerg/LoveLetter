extends "res://tests/test_case.gd"

## Ticket 10: live narration pipeline (fixture stream → moments drain in
## order, held draws release at their moment, hand locked while busy),
## round/match panels gated on the story, log overlay + activity lines,
## chat dialog, and translated error banner.

const GameScene = preload("res://screens/game.tscn")
const SessionScript = preload("res://app/session.gd")
const Prefs = preload("res://app/prefs.gd")
const Packets = preload("res://net/packets.gd")
const Messages = preload("res://game/messages.gd")
const Moments = preload("res://game/moments.gd")
const View = preload("res://game/view.gd")
const Palette = preload("res://theme/palette.gd")
const Helpers = preload("res://tests/view_helpers.gd")
const Fixtures = preload("res://tests/fixture_helpers.gd")
const StubMoment = preload("res://tests/stub_moment.gd")
const StubTransport = preload("res://tests/stub_transport.gd")

func _fresh_prefs(label: String) -> Prefs:
	var path := "user://test_flow_%s_%d.cfg" % [label, Time.get_ticks_usec()]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return Prefs.new(path)

func _cleanup(prefs: Prefs) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs.path))

func _round_view(over: Dictionary = {}) -> Dictionary:
	var d := {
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
	for key in over:
		d[key] = over[key]
	return d

func _mount(label: String, view_over: Dictionary = {}) -> Array:
	var prefs := _fresh_prefs(label)
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	stub.emit_packet(Packets.Hello.new("p0", "ABCD"))
	stub.emit_packet(Packets.Snapshot.new(_round_view(view_over), 0, []))
	var game = GameScene.instantiate()
	game.bind(session)
	return [game, session, stub, prefs]

func _unmount(parts: Array) -> void:
	if parts[0].director != null:
		parts[0].director.clear()
	parts[0].free()
	_cleanup(parts[3])

func _use_stub_moments(game) -> void:
	game.director.moment_factory = func(_moment):
		return StubMoment.new()

func _drain(game) -> void:
	var guard := 0
	while game.director.is_busy() and guard < 500:
		game.director.finish_current_now()
		guard += 1

func _collect_labels(node: Node, out: Array) -> void:
	if node is Label:
		out.append(node.text)
	for child in node.get_children():
		_collect_labels(child, out)

func _labels(node: Node) -> Array:
	var out: Array = []
	_collect_labels(node, out)
	return out

func test_fixture_event_stream_folds_and_moments_drain_in_order() -> void:
	var prefs := _fresh_prefs("fixture")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	var fixture := Fixtures.load_fixture("three-player-room.json")
	var stream: Array = fixture["clients"]["seat0"]
	var snapshot_index := -1
	for i in stream.size():
		var packet = Packets.decode_server(JSON.stringify(stream[i]))
		stub.emit_packet(packet)
		if packet is Packets.Snapshot:
			snapshot_index = i
			break
	assert_true(snapshot_index >= 0)
	var game = GameScene.instantiate()
	game.bind(session)
	_use_stub_moments(game)
	var started_moments: Array = []
	game.director.moment_started.connect(func(m): started_moments.append(m))
	for i in range(snapshot_index + 1, stream.size()):
		var packet = Packets.decode_server(JSON.stringify(stream[i]))
		if packet is Packets.EventPacket:
			stub.emit_packet(packet)
	assert_true(session.view != null)
	assert_true(game.director.is_busy(), "the story queue is busy after the live stream")
	_drain(game)
	assert_false(game.director.is_busy())
	# Every moment's entries follow log order and cover the whole log exactly once.
	var flattened: Array = []
	var last_id := -1
	for raw in started_moments:
		var moment: Moments.Moment = raw
		for entry in moment.entries:
			assert_true(entry.id > last_id, "moments drain in log order")
			last_id = entry.id
			flattened.append(entry.id)
	var expected_ids: Array = []
	for entry in session.view.log:
		expected_ids.append(entry.id)
	assert_eq(flattened, expected_ids, "every log entry is narrated once, in order")
	assert_true(started_moments.size() > 0)
	# The display view matches the true view once the story has drained.
	assert_eq(
		Helpers.canonical(View.view_to_dict(game.display_view)),
		Helpers.canonical(View.view_to_dict(session.view)),
		"display catches up to the true view after drain",
	)
	assert_eq(session.view.phase, "roundEnded")
	assert_true(game.get_node("%RoundEndOverlay").visible)
	game.director.clear()
	game.free()
	_cleanup(prefs)

func test_held_draw_withheld_while_busy_then_released_at_its_moment() -> void:
	var parts := _mount("held_draw")
	var game = parts[0]
	var session = parts[1]
	var stub: StubTransport = parts[2]
	_use_stub_moments(game)
	# p1 plays a Handmaid (a play moment starts and holds the story position).
	stub.emit_packet(Packets.EventPacket.new(1, {
		"type": "cardPlayed",
		"playerId": "p1",
		"card": {"rank": 4, "name": "Handmaid"},
		"which": 0,
	}))
	assert_true(game.director.is_busy())
	assert_true(game.interaction.busy, "hand/choices lock while the story narrates")
	# p0 draws a Priest — the draw is held until its moment is reached.
	stub.emit_packet(Packets.EventPacket.new(2, {
		"type": "cardDrawn",
		"playerId": "p0",
		"card": {"rank": 2, "name": "Priest"},
	}))
	assert_eq(session.view.deck_count, 9)
	assert_eq(session.view.hand.size(), 2)
	assert_eq(game.display_view.deck_count, 10, "held draw keeps the deck count lagged")
	assert_eq(game.display_view.hand.size(), 1, "held draw keeps the card out of the hand")
	assert_eq(View.player_by_id(game.display_view, "p0").hand_count, 1)
	assert_false(game.interaction.can_play(), "still locked while the play moment narrates")
	# Finish the play moment → the draw moment becomes current, releasing the draw.
	game.director.finish_current_now()
	assert_true(game.director.is_busy(), "the draw moment is now playing")
	assert_eq(game.display_view.deck_count, 9, "draw released when its moment is reached")
	assert_eq(game.display_view.hand.size(), 2)
	assert_eq(View.player_by_id(game.display_view, "p0").hand_count, 2)
	_drain(game)
	assert_false(game.director.is_busy())
	assert_false(game.interaction.busy)
	assert_true(game.interaction.can_play())
	_unmount(parts)

func test_round_and_match_panels_wait_for_the_story_then_send_actions() -> void:
	var parts := _mount("panels")
	var game = parts[0]
	var session = parts[1]
	var stub: StubTransport = parts[2]
	_use_stub_moments(game)
	stub.emit_packet(Packets.EventPacket.new(1, {
		"type": "roundEnded",
		"winnerIds": ["p0"],
		"reason": "last-standing",
	}))
	assert_eq(session.view.phase, "roundEnded")
	assert_true(game.director.is_busy(), "the round banner moment is playing")
	assert_false(game.get_node("%RoundEndOverlay").visible, "panel waits for the banner")
	_drain(game)
	assert_true(game.get_node("%RoundEndOverlay").visible)
	assert_contains(game.get_node("%RoundEndLabel").text, "won the round")
	assert_contains(game.get_node("%RoundEndLabel").text, "You")
	assert_eq(game.get_node("%RoundReasonLabel").text, Messages.t("en", "game.roundReason.lastStanding"))
	stub.sent.clear()
	game.get_node("%NextRoundButton").pressed.emit()
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.NextRound)
	# Match end: the panel also waits for the match banner.
	stub.emit_packet(Packets.EventPacket.new(2, {
		"type": "matchEnded",
		"winnerId": "p0",
	}))
	assert_eq(session.view.phase, "matchEnded")
	assert_false(game.get_node("%MatchEndOverlay").visible)
	_drain(game)
	assert_true(game.get_node("%MatchEndOverlay").visible)
	assert_contains(game.get_node("%MatchEndLabel").text, "You won the match!")
	assert_contains(game.get_node("%MatchEndLabel").text, "First to 7 tokens")
	stub.sent.clear()
	game.get_node("%RematchButton").pressed.emit()
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.Rematch)
	_unmount(parts)

func test_reduced_motion_drains_moments_and_shows_panel_immediately() -> void:
	var parts := _mount("reduced")
	var game = parts[0]
	var session = parts[1]
	var stub: StubTransport = parts[2]
	_use_stub_moments(game)
	session.set_reduced_motion(true)
	stub.emit_packet(Packets.EventPacket.new(1, {
		"type": "roundEnded",
		"winnerIds": ["p1"],
		"reason": "last-standing",
	}))
	assert_false(game.director.is_busy(), "reduced motion instant-drains the banner")
	assert_true(game.get_node("%RoundEndOverlay").visible)
	assert_contains(game.get_node("%RoundEndLabel").text, "Bob")
	_unmount(parts)

func test_error_banner_renders_translated_code_and_dismisses() -> void:
	var parts := _mount("error")
	var game = parts[0]
	var stub: StubTransport = parts[2]
	stub.emit_packet(Packets.ErrorPacket.new("room_full", {}))
	assert_true(game.get_node("%ErrorBanner").visible)
	assert_eq(game.get_node("%ErrorBanner").text, Messages.t_code("en", "room_full", {}))
	game.get_node("%ErrorBanner").pressed.emit()
	assert_false(game.get_node("%ErrorBanner").visible)
	assert_eq(parts[1].error, null)
	_unmount(parts)

func test_log_overlay_merges_activity_lines_and_highlights_newest() -> void:
	var parts := _mount("log")
	var game = parts[0]
	var session = parts[1]
	var stub: StubTransport = parts[2]
	_use_stub_moments(game)
	stub.emit_packet(Packets.EventPacket.new(1, {
		"type": "cardPlayed",
		"playerId": "p1",
		"card": {"rank": 4, "name": "Handmaid"},
		"which": 0,
	}))
	_drain(game)
	# Room activity arrives after the log line → newest by arrival order.
	stub.emit_packet(Packets.PlayerGone.new("p1", "Bob"))
	assert_contains(game.get_node("%LogStrip").text, "Bob disconnected")
	game.get_node("%LogStrip").pressed.emit()
	assert_true(game.get_node("%LogOverlay").visible)
	var list: VBoxContainer = game.get_node("%LogList")
	assert_eq(list.get_child_count(), 2)
	assert_contains(list.get_child(0).text, "Bob disconnected")
	assert_eq(list.get_child(0).get_theme_color("font_color"), Color("#a11d1d"), "newest line is highlighted")
	assert_contains(list.get_child(1).text, "played Handmaid")
	game.get_node("%LogClose").pressed.emit()
	assert_false(game.get_node("%LogOverlay").visible)
	_unmount(parts)

func test_chat_dialog_renders_messages_and_sends_chat() -> void:
	var parts := _mount("chat")
	var game = parts[0]
	var session = parts[1]
	var stub: StubTransport = parts[2]
	_use_stub_moments(game)
	stub.emit_packet(Packets.ChatLog.new([Packets.ChatMessage.new("p1", "Bob", "hello")]))
	assert_contains(game.get_node("%ChatPill").text, "Bob: hello")
	game.get_node("%ChatPill").pressed.emit()
	assert_true(game.get_node("%ChatOverlay").visible)
	var log: VBoxContainer = game.get_node("%ChatLog")
	assert_eq(log.get_child_count(), 1)
	assert_contains(log.get_child(0).text, "hello")
	game.get_node("%ChatInput").text = "  hi there  "
	stub.sent.clear()
	game.get_node("%ChatSend").pressed.emit()
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.Chat)
	assert_eq(stub.sent[0].text, "hi there")
	assert_false(game.get_node("%ChatOverlay").visible, "sending closes the dialog")
	stub.emit_packet(Packets.ChatPacket.new(Packets.ChatMessage.new("p0", "Alice", "hi there")))
	assert_contains(game.get_node("%ChatPill").text, "You: hi there")
	game.get_node("%ChatPill").pressed.emit()
	assert_eq(game.get_node("%ChatLog").get_child_count(), 2)
	game.get_node("%ChatClose").pressed.emit()
	assert_false(game.get_node("%ChatOverlay").visible)
	_unmount(parts)
