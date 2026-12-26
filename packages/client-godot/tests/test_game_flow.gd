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
const Paint = preload("res://theme/table_paint.gd")
const Helpers = preload("res://tests/view_helpers.gd")
const Fixtures = preload("res://tests/fixture_helpers.gd")
const StubMoment = preload("res://tests/stub_moment.gd")
const StubTransport = preload("res://tests/stub_transport.gd")

func _fresh_prefs(label: String) -> Prefs:
	var path := "user://test_flow_%s_%d.cfg" % [label, Time.get_ticks_usec()]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var prefs := Prefs.new(path)
	prefs.set_locale("en")
	return prefs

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
	# Finish the play moment → the draw moment becomes current, but Draw A holds
	# the drawn card out of the hand until the draw moment finishes.
	game.director.finish_current_now()
	assert_true(game.director.is_busy(), "the draw moment is now playing")
	assert_eq(game.display_view.deck_count, 10, "hold & land: the draw stays withheld while it flies")
	assert_eq(game.display_view.hand.size(), 1, "the new card is not in the hand during the flight")
	assert_eq(View.player_by_id(game.display_view, "p0").hand_count, 1)
	# Finishing the draw moment releases it: hand 2, deck 9, count 2.
	game.director.finish_current_now()
	assert_eq(game.display_view.deck_count, 9, "the draw releases when its moment finishes")
	assert_eq(game.display_view.hand.size(), 2)
	assert_eq(View.player_by_id(game.display_view, "p0").hand_count, 2)
	_drain(game)
	assert_false(game.director.is_busy())
	assert_false(game.interaction.busy)
	assert_true(game.interaction.can_play())
	_unmount(parts)

func test_band_caption_hands_off_to_the_moment_while_one_plays() -> void:
	var parts := _mount("caption", {"currentTurn": "p1"})
	var game = parts[0]
	var stub: StubTransport = parts[2]
	_use_stub_moments(game)
	stub.emit_packet(Packets.EventPacket.new(1, {
		"type": "cardPlayed",
		"playerId": "p1",
		"card": {"rank": 4, "name": "Handmaid"},
		"which": 0,
	}))
	assert_true(game.director.is_busy())
	assert_false(game.get_node("%Caption").visible, "the moment scene owns the narration band while playing")
	_drain(game)
	assert_true(game.get_node("%Caption").visible)
	assert_contains(game.get_node("%Caption").text, "Handmaid")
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
	assert_contains(game.get_node("%MatchRematchLabel").text, "First to 7 tokens")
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

func test_game_passes_narration_speed_to_the_director() -> void:
	var parts := _mount("speed")
	var game = parts[0]
	var session = parts[1]
	session.set_narration_speed(Prefs.SPEED_SLOW)
	assert_true(is_equal_approx(game.director.speed_scale, Prefs.SPEED_SLOW))
	session.set_narration_speed(Prefs.SPEED_FAST)
	assert_true(is_equal_approx(game.director.speed_scale, Prefs.SPEED_FAST))
	session.set_narration_speed(Prefs.SPEED_NORMAL)
	assert_true(is_equal_approx(game.director.speed_scale, Prefs.SPEED_NORMAL))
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

func test_story_drawer_merges_activity_lines_and_highlights_newest() -> void:
	var parts := _mount("log")
	var game = parts[0]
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
	var drawer: Control = game.get_node("%Drawer")
	assert_true(drawer.visible)
	assert_eq(drawer.active, "story")
	var list: VBoxContainer = drawer._list
	assert_eq(list.get_child_count(), 2)
	assert_contains(list.get_child(0).text, "Bob disconnected")
	assert_eq(list.get_child(0).get_theme_color("font_color"), Paint.INK_RED, "newest line is highlighted")
	assert_contains(list.get_child(1).text, "played Handmaid")
	# The drawer is non-modal: nothing dims the table, and Esc closes it.
	game._unhandled_input(_key(KEY_ESCAPE))
	assert_false(drawer.visible)
	assert_true(game.get_node("%LogStrip").visible)
	_unmount(parts)

func test_chat_drawer_renders_messages_sends_and_stays_open() -> void:
	var parts := _mount("chat")
	var game = parts[0]
	var stub: StubTransport = parts[2]
	_use_stub_moments(game)
	stub.emit_packet(Packets.ChatLog.new([Packets.ChatMessage.new("p1", "Bob", "hello")]))
	var toggle: Control = game.get_node("%ChatToggle")
	assert_true(toggle.dot, "unread chat leaves a dot on the toggle")
	toggle.pressed.emit()
	var drawer: Control = game.get_node("%Drawer")
	assert_true(drawer.visible)
	assert_eq(drawer.active, "chat")
	assert_false(toggle.visible, "drawer covers the top-right toggle while open")
	assert_true(_labels(drawer._list).has("Bob"))
	assert_true(_labels(drawer._list).has("hello"))
	drawer._chat_input.text = "  hi there  "
	stub.sent.clear()
	drawer._send.pressed.emit()
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.Chat)
	assert_eq(stub.sent[0].text, "hi there")
	assert_true(drawer.visible, "sending keeps the drawer open")
	assert_eq(drawer._chat_input.text, "")
	stub.emit_packet(Packets.ChatPacket.new(Packets.ChatMessage.new("p0", "Alice", "hi there")))
	assert_true(_labels(drawer._list).has(Messages.t("en", "common.you")))
	assert_true(_labels(drawer._list).has("hi there"))
	# Tabs switch between Chronicle and Chat on the same sheet.
	drawer._tab_buttons["story"].pressed.emit()
	assert_eq(drawer.active, "story")
	assert_true(_labels(drawer._list).has("Bob disconnected") == false)
	drawer._tab_buttons["chat"].pressed.emit()
	assert_eq(drawer.active, "chat")
	assert_true(_labels(drawer._list).has("hi there"))
	drawer._close_button.pressed.emit()
	assert_false(drawer.visible)
	assert_true(toggle.visible)
	_unmount(parts)

func test_game_zh_locale_renders_prompts_controls_and_card_names() -> void:
	var parts := _mount("zh", {
		"pendingChoice": {"kind": "priest", "playerId": "p0", "targets": ["p1"]},
		"hand": [{"rank": 1, "name": "Guard"}],
	})
	var game = parts[0]
	var session = parts[1]
	session.set_locale("zh")
	assert_eq(game.get_node("%ChoiceHint").text, Messages.t("zh", "choice.priestPrompt"))
	assert_eq(game.get_node("%ChatToggle").text, "聊天")
	assert_eq(game.get_node("%LeaveButton").text, "离开游戏")
	assert_eq(game.get_node("%BurnedCaption").text, "暗牌")
	assert_eq(game.get_node("%FaceUpCaption").text, "移除的明牌")
	assert_true(_labels(game.get_node("%HandFan")).has("守卫"))
	assert_eq(game.get_node("%OwnDock").get_node("OwnName").text, "Alice")
	session.set_locale("en")
	assert_eq(game.get_node("%ChoiceHint").text, Messages.t("en", "choice.priestPrompt"))
	_unmount(parts)

func _key(keycode: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	return ev
