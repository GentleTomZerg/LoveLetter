extends "res://tests/test_case.gd"

## Ticket 09: pure Game table interaction state — click-select/confirm/cancel,
## drag-to-table, tap-the-seat choices, Guard's two-step rank chips, legality,
## and world-change reset.

const View = preload("res://game/view.gd")
const Interaction = preload("res://game/interaction.gd")

func _view(over: Dictionary = {}) -> View.ViewState:
	var d := {
		"phase": "round",
		"roomCode": "ABCD",
		"capacity": 2,
		"tokenTarget": 7,
		"roundNumber": 1,
		"players": [
			{"id": "A", "name": "Alice", "robot": false, "tokens": 0, "out": false, "protected": false, "discardPile": [], "handCount": 2},
			{"id": "B", "name": "Bob", "robot": false, "tokens": 0, "out": false, "protected": false, "discardPile": [], "handCount": 1},
		],
		"currentTurn": "A",
		"pendingChoice": null,
		"deckCount": 10,
		"burnedCount": 1,
		"faceUpRemoved": [],
		"roundWinnerIds": [],
		"matchWinnerId": null,
		"hand": [{"rank": 1, "name": "Guard"}, {"rank": 4, "name": "Handmaid"}],
		"log": [],
		"logSeq": 0,
		"roster": {"A": "Alice", "B": "Bob"},
	}
	for key in over:
		d[key] = over[key]
	return View.view_from_dict(d)

func _pending(kind: String, player_id: String = "A", targets: Array = ["B"], named: Array = [2, 3, 4]) -> Dictionary:
	var pc := {"kind": kind, "playerId": player_id, "targets": targets}
	if kind == "guard":
		pc["namedOptions"] = named
	return pc

func _fresh(over: Dictionary = {}, self_id: String = "A", busy: bool = false) -> Interaction:
	var state = Interaction.new()
	state.sync(_view(over), self_id, busy)
	return state

func test_select_confirm_and_cancel_produce_exactly_one_play_or_none() -> void:
	var state := _fresh()
	assert_eq(state.click_card(1), null, "first click only selects")
	assert_eq(state.selected_index, 1)
	assert_eq(state.confirm()["which"], 1, "confirm plays the selected card")
	assert_eq(state.selected_index, -1)
	# After a play, confirm/cancel do nothing.
	assert_eq(state.confirm(), null)
	assert_eq(state.click_card(0), null)
	state.cancel()
	assert_eq(state.selected_index, -1)
	assert_eq(state.confirm(), null, "cancelled selection sends nothing")
	# A second click on the selected card commits it (the on-card confirm).
	assert_eq(state.click_card(0), null)
	var intent: Variant = state.click_card(0)
	assert_true(intent != null)
	assert_eq(intent["type"], "playCard")
	assert_eq(intent["which"], 0)
	assert_eq(state.selected_index, -1)
	# Illegal indexes and non-playable states produce nothing.
	assert_eq(state.click_card(5), null)
	assert_eq(_fresh({"currentTurn": "B"}).click_card(0), null)
	assert_eq(_fresh({"pendingChoice": _pending("priest")}).click_card(0), null)
	assert_eq(_fresh({}, "A", true).click_card(0), null)
	assert_eq(_fresh({"phase": "roundEnded"}).confirm(), null)

func test_drag_commit_over_table_plays_and_drag_cancel_does_not() -> void:
	var state := _fresh()
	assert_true(state.drag_start_card(1, Vector2(10, 20)))
	state.drag_move(Vector2(200, 300))
	assert_true(state.drag_active)
	assert_eq(state.drag_end(false), null, "releasing outside the table cancels")
	assert_eq(state.selected_index, -1)
	assert_false(state.drag_active)
	assert_true(state.drag_start_card(0, Vector2(5, 5)))
	var intent: Variant = state.drag_end(true)
	assert_true(intent != null)
	assert_eq(intent["type"], "playCard")
	assert_eq(intent["which"], 0)
	assert_false(state.drag_active)
	# Cannot start a drag while busy or not the turn.
	var busy := _fresh({}, "A", true)
	assert_false(busy.drag_start_card(0, Vector2.ZERO))
	assert_eq(busy.drag_end(true), null)

func test_target_choice_sends_only_legal_targets() -> void:
	var state := _fresh({"pendingChoice": _pending("priest", "A", ["B"])})
	assert_true(state.is_target_selectable("B"))
	assert_false(state.is_target_selectable("A"), "non-targets are dimmed")
	assert_eq(state.select_target("A"), null, "illegal target sends nothing")
	var intent: Variant = state.select_target("B")
	assert_true(intent != null)
	assert_eq(intent["type"], "choice")
	assert_eq(intent["choice"], {"kind": "priest", "targetPlayerId": "B"})
	# Others' pending choices are not selectable.
	var other := _fresh({"pendingChoice": _pending("priest", "B", ["A"])})
	assert_false(other.is_target_selectable("A"))
	assert_eq(other.select_target("A"), null)
	# Busy locks the choice (round waits for the story).
	var busy := _fresh({"pendingChoice": _pending("priest", "A", ["B"])}, "A", true)
	assert_false(busy.is_target_selectable("B"))
	assert_eq(busy.select_target("B"), null)

func test_guard_choice_is_two_step_target_then_rank_chip() -> void:
	var state := _fresh({"pendingChoice": _pending("guard", "A", ["B"], [2, 3, 5])})
	assert_eq(state.select_target("B"), null, "Guard records the target first")
	assert_eq(state.guard_target, "B")
	assert_true(state.guard_chips_visible())
	assert_true(state.is_guard_rank_selectable(3))
	assert_false(state.is_guard_rank_selectable(8), "illegal named rank")
	assert_eq(state.select_guard_rank(8), null)
	var intent: Variant = state.select_guard_rank(3)
	assert_true(intent != null)
	assert_eq(intent["choice"], {"kind": "guard", "targetPlayerId": "B", "namedRank": 3})
	assert_eq(state.guard_target, "")
	assert_false(state.guard_chips_visible())
	# Tapping another lit seat switches the Guard target.
	assert_eq(state.select_target("B"), null)
	state.cancel()
	assert_eq(state.guard_target, "")
	assert_eq(state.select_guard_rank(2), null, "no target -> no Guard choice")
	# A forced self-Prince target is legal when the server lists it.
	var self_prince := _fresh({"pendingChoice": _pending("prince", "A", ["A"])})
	assert_true(self_prince.is_target_selectable("A"))
	assert_eq(self_prince.select_target("A")["choice"], {"kind": "prince", "targetPlayerId": "A"})

func test_sync_resets_local_selection_when_the_world_changes() -> void:
	var state := _fresh()
	state.click_card(1)
	assert_eq(state.selected_index, 1)
	# Same world keeps the selection.
	state.sync(_view(), "A", false)
	assert_eq(state.selected_index, 1)
	# Turn passes → reset.
	state.sync(_view({"currentTurn": "B"}), "A", false)
	assert_eq(state.selected_index, -1)
	# Pending choice opens → reset.
	state.click_card(0)
	state.sync(_view({"pendingChoice": _pending("priest")}), "A", false)
	assert_eq(state.selected_index, -1)
	# Hand reshapes (draw) → reset.
	state.sync(_view(), "A", false)
	state.click_card(0)
	state.sync(_view({"hand": [{"rank": 1, "name": "Guard"}, {"rank": 4, "name": "Handmaid"}, {"rank": 2, "name": "Priest"}]}), "A", false)
	assert_eq(state.selected_index, -1)
	# Busy only toggles the gate, not the pending selection.
	state.sync(_view(), "A", false)
	state.click_card(0)
	state.sync(_view(), "A", true)
	assert_eq(state.selected_index, 0)
	assert_eq(state.confirm(), null, "busy blocks the play")
