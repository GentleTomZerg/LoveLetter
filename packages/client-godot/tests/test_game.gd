extends "res://tests/test_case.gd"

## Ticket 09: the Game table scene renders the ring/center/dock from a round
## view, and click-select + confirm / target + Guard chips send exactly the
## expected packets.

const GameScene = preload("res://screens/game.tscn")
const SessionScript = preload("res://app/session.gd")
const Prefs = preload("res://app/prefs.gd")
const Packets = preload("res://net/packets.gd")
const Messages = preload("res://game/messages.gd")
const StubTransport = preload("res://tests/stub_transport.gd")

func _fresh_prefs(label: String) -> Prefs:
	var path := "user://test_game_%s_%d.cfg" % [label, Time.get_ticks_usec()]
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
			{
				"id": "p0", "name": "Alice", "robot": false, "tokens": 2,
				"out": false, "protected": false, "discardPile": [{"rank": 4, "name": "Handmaid"}], "handCount": 2,
			},
			{
				"id": "p1", "name": "Bob", "robot": true, "tokens": 1,
				"out": false, "protected": true, "discardPile": [{"rank": 1, "name": "Guard"}], "handCount": 1,
			},
		],
		"currentTurn": "p0",
		"pendingChoice": null,
		"deckCount": 10,
		"burnedCount": 1,
		"faceUpRemoved": [{"rank": 2, "name": "Priest"}, {"rank": 3, "name": "Baron"}],
		"roundWinnerIds": [],
		"matchWinnerId": null,
		"hand": [{"rank": 1, "name": "Guard"}, {"rank": 4, "name": "Handmaid"}],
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
	parts[0].free()
	_cleanup(parts[3])

func _collect_labels(node: Node, out: Array) -> void:
	if node is Label:
		out.append(node.text)
	for child in node.get_children():
		_collect_labels(child, out)

func _labels(node: Node) -> Array:
	var out: Array = []
	_collect_labels(node, out)
	return out

func _mouse_event(pressed: bool, pos: Vector2 = Vector2(10, 10), button: int = MOUSE_BUTTON_LEFT) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	return ev

func test_game_renders_heart_hub_seat_ring_dock_and_fan_without_scrolling() -> void:
	var parts := _mount("render")
	var game = parts[0]
	# Heart hub: round + deck count under the deck at table centre; no meta rail.
	assert_contains(game.get_node("%RoundLabel").text, "Round 1")
	assert_eq(game.get_node("%DeckCount").text, "10")
	assert_true(game.get_node("%BurnedCard").visible)
	assert_eq(game.get_node("%BurnedCaption").text, Messages.t("en", "game.burnedShort"))
	assert_eq(game.get_node("%FaceUpRemoved").get_child_count(), 2)
	assert_eq(game.get_node("%FaceUpCaption").text, Messages.t("en", "game.faceUp"))
	assert_true(game.get_node("%FaceUpCaption").visible)
	# The old top-left meta rail is gone.
	assert_eq(game.get_node_or_null("%RoomLabel"), null)
	assert_eq(game.get_node_or_null("%DeckLabel"), null)
	# 2p opponent ring sits on the top arc at the shared coordinate.
	var ring: Control = game.get_node("%TableRing")
	var seats: Array = []
	for child in ring.get_children():
		if child.name.begins_with("Seat_"):
			seats.append(child)
	assert_eq(seats.size(), 1, "one opponent seat for a 2p match")
	assert_eq(seats[0].get_meta("player_id"), "p1")
	assert_eq(seats[0].position + Vector2(150, 150), Vector2(960, 190), "2p ring top-centre")
	var seat_labels := _labels(seats[0])
	assert_true(seat_labels.has("Bob"))
	assert_true(seats[0].get_meta("protected"), "protection is carried on the seat for the wax seal")
	assert_true(seats[0].get_meta("out") == false)
	var table: Control = game.get_node("%TableLayer")
	var seat_data: Dictionary = table.data["seats"][0]
	assert_eq(seat_data["tokens"], 1)
	assert_eq(seat_data["discards"], [1], "discard pile is drawn as a real card fan")
	assert_eq(seat_data["hand_count"], 1)
	# Own dock: medallion label carries the player's name; hand cards live in the fan.
	var own_labels := _labels(game.get_node("%OwnDock"))
	assert_true(own_labels.has("Alice"))
	var fan: Control = game.get_node("%HandFan")
	assert_true(_labels(fan).has("Guard"))
	assert_true(_labels(fan).has("Handmaid"))
	assert_eq(fan.get_child_count(), 2)
	assert_true(fan.get_child(0).has_node("Shadow"), "hand cards carry a soft shadow")
	assert_false(game.get_node("%EmptyHand").visible)
	# The table stage itself does not scroll; only the right-hand drawer scrolls.
	var scrollers: Array = game.find_children("*", "ScrollContainer", true, false)
	assert_eq(scrollers.size(), 1, "only the right-hand drawer owns a scroll")
	var drawer: Node = game.get_node("%Drawer")
	for scroller in scrollers:
		assert_true(drawer.is_ancestor_of(scroller), "the table stage itself never scrolls")
	_unmount(parts)

func test_click_select_then_enter_sends_exactly_one_playcard_and_no_chip() -> void:
	var parts := _mount("play")
	var game = parts[0]
	var stub: StubTransport = parts[2]
	var fan: Control = game.get_node("%HandFan")
	var card0: Control = fan.get_child(0)
	var button: TextureButton = card0.get_node("Button")
	stub.sent.clear()
	button.gui_input.emit(_mouse_event(true))
	button.gui_input.emit(_mouse_event(false))
	assert_eq(stub.sent.size(), 0, "selecting alone sends nothing")
	# Refresh rebuilds the fan; the selected slot lifts with a glow but no Play chip.
	var refreshed: Control = fan.get_child(0)
	assert_false(refreshed.has_node("PlayChip"), "the on-card Play button is gone")
	assert_true(refreshed.has_node("Glow"), "selecting still lifts/highlights the card")
	assert_true(refreshed.position.y < card0.position.y, "selected card lifts")
	game._unhandled_input(_key(KEY_ENTER))
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.PlayCard)
	assert_eq(stub.sent[0].which, 0)
	# The selection reset; pressing Enter again sends nothing.
	game._unhandled_input(_key(KEY_ENTER))
	assert_eq(stub.sent.size(), 1)
	_unmount(parts)

func _key(keycode: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	return ev

func test_second_click_commits_and_right_click_cancels() -> void:
	var parts := _mount("second_click")
	var game = parts[0]
	var stub: StubTransport = parts[2]
	var fan: Control = game.get_node("%HandFan")
	var card1: Control = fan.get_child(1)
	var button: TextureButton = card1.get_node("Button")
	stub.sent.clear()
	# Right-click cancels a selection without sending.
	button.gui_input.emit(_mouse_event(true))
	button.gui_input.emit(_mouse_event(false))
	assert_eq(game.interaction.selected_index, 1, "first click selects")
	var refreshed: Control = fan.get_child(1)
	var refreshed_button: TextureButton = refreshed.get_node("Button")
	refreshed_button.gui_input.emit(_mouse_event(true, Vector2(10, 10), MOUSE_BUTTON_RIGHT))
	assert_eq(stub.sent.size(), 0)
	assert_eq(game.interaction.selected_index, -1, "right-click cancels the selection")
	assert_false(fan.get_child(1).has_node("Glow"))
	# Select then click the same card again (double-click): one playCard.
	button = fan.get_child(1).get_node("Button")
	button.gui_input.emit(_mouse_event(true))
	button.gui_input.emit(_mouse_event(false))
	refreshed_button = fan.get_child(1).get_node("Button")
	refreshed_button.gui_input.emit(_mouse_event(true))
	refreshed_button.gui_input.emit(_mouse_event(false))
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.PlayCard)
	assert_eq(stub.sent[0].which, 1)
	_unmount(parts)

func test_target_selection_lights_legal_seats_and_sends_choice() -> void:
	var parts := _mount("choice", {
		"pendingChoice": {"kind": "priest", "playerId": "p0", "targets": ["p1"]},
	})
	var game = parts[0]
	var stub: StubTransport = parts[2]
	var ring: Control = game.get_node("%TableRing")
	var seat: Control = null
	for child in ring.get_children():
		if child.name == "Seat_p1":
			seat = child
	assert_true(seat != null)
	assert_true(seat.get_meta("selectable"), "legal target is lit")
	var table: Control = game.get_node("%TableLayer")
	assert_true(table.data["selection_mode"], "targeting dims the table")
	assert_true(table.data["selectable"].has("p1"))
	assert_true(game.get_node("%OwnDock").modulate.a < 1.0, "non-target seat is dimmed")
	assert_contains(game.get_node("%ChoiceHint").text, "Priest")
	stub.sent.clear()
	seat.gui_input.emit(_mouse_event(true))
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.Choice)
	assert_eq(stub.sent[0].choice, {"kind": "priest", "targetPlayerId": "p1"})
	_unmount(parts)

func test_guard_choice_waits_for_rank_chip_and_sends_guard_choice() -> void:
	var parts := _mount("guard", {
		"pendingChoice": {"kind": "guard", "playerId": "p0", "targets": ["p1"], "namedOptions": [2, 3, 5]},
	})
	var game = parts[0]
	var stub: StubTransport = parts[2]
	var ring: Control = game.get_node("%TableRing")
	var seat: Control = null
	for child in ring.get_children():
		if child.name == "Seat_p1":
			seat = child
	assert_contains(game.get_node("%ChoiceHint").text, "Guard")
	var fan: Control = game.get_node("%GuardFan")
	assert_false(fan.visible, "no fan before the target is chosen")
	stub.sent.clear()
	seat.gui_input.emit(_mouse_event(true))
	assert_eq(stub.sent.size(), 0, "Guard records the target first")
	assert_true(fan.visible)
	assert_contains(game.get_node("%ChoiceHint").text, "card")
	assert_contains(game.get_node("%ChoiceHint").text, "Bob")
	assert_true(fan.card_node(2) != null)
	assert_true(fan.card_node(3) != null)
	assert_true(fan.card_node(5) != null)
	assert_true(fan.card_node(8) == null, "only legal ranks appear in the fan")
	fan.card_node(3).picked.emit(3)
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.Choice)
	assert_eq(stub.sent[0].choice, {"kind": "guard", "targetPlayerId": "p1", "namedRank": 3})
	_unmount(parts)

func test_others_pending_choice_shows_choosing_and_leave_sends_leave() -> void:
	var parts := _mount("other_choice", {
		"pendingChoice": {"kind": "king", "playerId": "p1", "targets": ["p0"]},
	})
	var game = parts[0]
	var stub: StubTransport = parts[2]
	assert_contains(game.get_node("%ChoiceHint").text, "Bob")
	stub.sent.clear()
	game.get_node("%LeaveButton").pressed.emit()
	assert_eq(stub.sent.size(), 0, "leave asks for confirmation first")
	assert_true(game.get_node("%LeaveOverlay").visible)
	game.get_node("%LeaveCancelButton").pressed.emit()
	assert_false(game.get_node("%LeaveOverlay").visible)
	assert_eq(stub.sent.size(), 0)
	game.get_node("%LeaveButton").pressed.emit()
	game.get_node("%LeaveConfirmButton").pressed.emit()
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.Leave)
	_unmount(parts)


func test_moment_context_supplies_hand_landing_slot_and_own_position() -> void:
	var parts := _mount("context")
	var game = parts[0]
	var ctx: Dictionary = game._moment_context(null)
	var targets: Dictionary = ctx["targets"]
	assert_eq(targets["own_position"], Vector2(140, 958), "own dock medallion position")
	assert_eq(targets["hand_positions"]["p0"], Vector2(1124, 888), "3rd hand slot (the drawn card's landing slot)")
	assert_eq(targets["hand_positions"]["p1"], Vector2(828, 162), "2p opponent hand anchor (seat + fan offset)")
	_unmount(parts)
