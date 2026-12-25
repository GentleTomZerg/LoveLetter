extends "res://tests/test_case.gd"

## Ticket 03: reducer semantics mirror `packages/core/src/view.ts` — state
## transitions, log entries, privacy, hand sync, protection, and immutability.

const View = preload("res://game/view.gd")
const Helpers = preload("res://tests/view_helpers.gd")

func _player(view, player_id: String):
	return View.player_by_id(view, player_id)

func _log_kinds(view) -> Array:
	var kinds: Array = []
	for entry in view.log:
		kinds.append(entry.kind)
	return kinds

func _find_log(view, kind: String):
	for entry in view.log:
		if entry.kind == kind:
			return entry
	return null

func test_guard_only_round_from_the_self_perspective() -> void:
	var view = Helpers.base_view("A", "B")
	view = View.reduce_view(view, {
		"type": "roundStarted", "roundNumber": 1, "firstPlayerId": "A", "deckCount": 10,
		"faceUpRemoved": [Helpers.card(1), Helpers.card(3), Helpers.card(5)],
	}, "A")
	assert_eq(view.phase, "round")
	assert_eq(view.deck_count, 10)
	assert_eq(view.face_up_removed.size(), 3)
	assert_eq(view.burned_count, 1)
	assert_eq(view.current_turn, "A")
	assert_eq(_player(view, "A").hand_count, 0)

	view = View.reduce_view(view, {"type": "cardDealt", "playerId": "A", "card": Helpers.card(1)}, "A")
	view = View.reduce_view(view, {"type": "cardDealt", "playerId": "B", "card": Helpers.card(2)}, "A")
	assert_eq(view.hand.size(), 1)
	assert_eq(view.hand[0].rank, 1)
	assert_eq(_player(view, "B").hand_count, 1)

	view = View.reduce_view(view, {"type": "turnStarted", "playerId": "A"}, "A")
	view = View.reduce_view(view, {"type": "cardDrawn", "playerId": "A", "card": Helpers.card(1)}, "A")
	assert_eq(view.hand.size(), 2)
	assert_eq(view.deck_count, 9)
	view = View.reduce_view(view, {"type": "cardDrawn", "playerId": "B", "card": null}, "A")
	assert_eq(view.deck_count, 8)
	assert_eq(view.hand.size(), 2)

	view = View.reduce_view(view, {"type": "cardPlayed", "playerId": "A", "which": 0, "card": Helpers.card(1)}, "A")
	assert_eq(view.hand.size(), 1)
	assert_eq(_player(view, "A").discard_pile.size(), 1)
	assert_eq(_player(view, "A").hand_count, 1)

	var pending := {"kind": "guard", "playerId": "A", "targets": ["B"], "namedOptions": [2, 3, 4, 5, 6, 7, 8]}
	view = View.reduce_view(view, {"type": "choiceRequired", "playerId": "A", "pendingChoice": pending}, "A")
	assert_true(view.pending_choice != null)
	assert_eq(view.pending_choice.kind, "guard")
	assert_eq(view.pending_choice.targets.size(), 1)
	assert_eq(view.pending_choice.named_options.size(), 7)

	view = View.reduce_view(view, {
		"type": "choiceMade", "playerId": "A",
		"choice": {"kind": "guard", "targetPlayerId": "B", "namedRank": 2},
	}, "A")
	assert_eq(view.pending_choice, null)

	view = View.reduce_view(view, {"type": "handRevealed", "playerId": "B", "card": Helpers.card(2)}, "A")
	view = View.reduce_view(view, {"type": "playerEliminated", "playerId": "B", "reason": "guard"}, "A")
	assert_true(_player(view, "B").out)
	assert_eq(_player(view, "B").discard_pile.size(), 1)
	assert_eq(_player(view, "B").hand_count, 1)

	view = View.reduce_view(view, {"type": "roundEnded", "winnerIds": ["A"], "reason": "last-standing"}, "A")
	assert_eq(view.phase, "roundEnded")
	assert_eq(view.round_winner_ids, ["A"])
	assert_eq(view.current_turn, null)
	assert_eq(_player(view, "A").tokens, 1)

	view = View.reduce_view(view, {"type": "matchEnded", "winnerId": "A"}, "A")
	assert_eq(view.phase, "matchEnded")
	assert_eq(view.match_winner_id, "A")

	var kinds := _log_kinds(view)
	for expected in ["play", "choice", "reveal", "eliminate", "round", "match"]:
		assert_true(kinds.has(expected), "missing log kind %s" % expected)
	var play_entry = _find_log(view, "play")
	assert_eq(play_entry.params["playerId"], "A")
	assert_eq(play_entry.params["rank"], 1)
	var guard_entry = _find_log(view, "guard")
	assert_eq(guard_entry.params["playerId"], "A")
	assert_eq(guard_entry.params["targetId"], "B")
	assert_eq(guard_entry.params["rank"], 2)

func test_private_payloads_never_cross_seats_in_the_fold() -> void:
	var view = Helpers.base_view("A", "B")
	view = View.reduce_view(view, {"type": "cardDealt", "playerId": "A", "card": Helpers.card(1)}, "A")
	view = View.reduce_view(view, {"type": "cardDealt", "playerId": "B", "card": Helpers.card(2)}, "A")
	assert_eq(view.hand.size(), 1)
	assert_eq(view.hand[0].rank, 1)

	# Even if another seat's private payload were non-null, it never enters my hand or my log rank.
	view = View.reduce_view(view, {"type": "cardDrawn", "playerId": "A", "card": Helpers.card(3)}, "A")
	var draw_entry = view.log[view.log.size() - 1]
	assert_eq(draw_entry.kind, "draw")
	assert_eq(draw_entry.params["name"], "Baron")
	assert_eq(draw_entry.params["shrunk"], true)
	view = View.reduce_view(view, {"type": "cardDrawn", "playerId": "B", "card": Helpers.card(8)}, "A")
	draw_entry = view.log[view.log.size() - 1]
	assert_false(draw_entry.params.has("name"))
	assert_eq(view.hand.size(), 2)

	view = View.reduce_view(view, {"type": "handPeeked", "playerId": "A", "targetPlayerId": "B", "card": Helpers.card(8)}, "A")
	var peek_entry = view.log[view.log.size() - 1]
	assert_eq(peek_entry.kind, "peek")
	assert_eq(peek_entry.params["rank"], 8)
	assert_eq(peek_entry.params["targetId"], "B")
	view = View.reduce_view(view, {"type": "handPeeked", "playerId": "B", "targetPlayerId": "A", "card": Helpers.card(8)}, "A")
	peek_entry = view.log[view.log.size() - 1]
	assert_false(peek_entry.params.has("rank"))

	view = View.reduce_view(view, {"type": "handTraded", "playerId": "A", "cards": [Helpers.card(5)], "count": 1}, "A")
	assert_eq(view.hand.size(), 1)
	assert_eq(view.hand[0].rank, 5)
	view = View.reduce_view(view, {"type": "handTraded", "playerId": "B", "cards": [Helpers.card(7)], "count": 2}, "A")
	assert_eq(view.hand.size(), 1)
	assert_eq(view.hand[0].rank, 5)
	assert_eq(_player(view, "B").hand_count, 2)

func test_hand_sync_countess_prince_trade_and_reveal() -> void:
	var view = Helpers.base_view("A", "B")
	view = View.reduce_view(view, {"type": "roundStarted", "roundNumber": 1, "firstPlayerId": "A", "deckCount": 10, "faceUpRemoved": []}, "A")
	view = View.reduce_view(view, {"type": "cardDealt", "playerId": "A", "card": Helpers.card(7)}, "A")
	view = View.reduce_view(view, {"type": "cardDrawn", "playerId": "A", "card": Helpers.card(6)}, "A")
	assert_eq(view.hand.size(), 2)
	assert_eq([view.hand[0].rank, view.hand[1].rank], [7, 6])

	# Forced Countess discard removes her from the hand.
	view = View.reduce_view(view, {"type": "cardDiscarded", "playerId": "A", "card": Helpers.card(7), "reason": "countess"}, "A")
	assert_eq(view.hand.size(), 1)
	assert_eq(view.hand[0].rank, 6)
	var discard_entry = view.log[view.log.size() - 1]
	assert_eq(discard_entry.kind, "discard")
	assert_eq(discard_entry.params["rank"], 7)
	assert_eq(discard_entry.params["reason"], "countess")

	# Prince'd discard removes that card too.
	view = View.reduce_view(view, {"type": "cardDiscarded", "playerId": "A", "card": Helpers.card(6), "reason": "prince"}, "A")
	assert_eq(view.hand.size(), 0)

	# A King trade replaces the whole hand; another seat's trade never touches mine.
	view = View.reduce_view(view, {"type": "handTraded", "playerId": "A", "cards": [Helpers.card(3)], "count": 1}, "A")
	assert_eq(view.hand.size(), 1)
	view = View.reduce_view(view, {"type": "handTraded", "playerId": "B", "cards": null, "count": 2}, "A")
	assert_eq(view.hand.size(), 1)
	assert_eq(view.hand[0].rank, 3)

	# Elimination reveal drops the revealed card from my hand.
	view = View.reduce_view(view, {"type": "cardDealt", "playerId": "A", "card": Helpers.card(8)}, "A")
	view = View.reduce_view(view, {"type": "cardDrawn", "playerId": "A", "card": Helpers.card(1)}, "A")
	assert_eq(view.hand.size(), 2)
	view = View.reduce_view(view, {"type": "handRevealed", "playerId": "A", "card": Helpers.card(1)}, "A")
	assert_eq(view.hand.size(), 1)
	assert_eq(view.hand[0].rank, 8)
	view = View.reduce_view(view, {"type": "handRevealed", "playerId": "A", "card": Helpers.card(8)}, "A")
	assert_eq(view.hand.size(), 0)

func test_empty_king_trade_rebuilds_the_hand_to_empty() -> void:
	var view = Helpers.base_view("A", "B")
	view = View.reduce_view(view, {"type": "roundStarted", "roundNumber": 1, "firstPlayerId": "A", "deckCount": 8, "faceUpRemoved": []}, "A")
	view = View.reduce_view(view, {"type": "cardDealt", "playerId": "A", "card": Helpers.card(6)}, "A")
	view = View.reduce_view(view, {"type": "cardDrawn", "playerId": "A", "card": Helpers.card(5)}, "A")
	view = View.reduce_view(view, {"type": "cardPlayed", "playerId": "A", "which": 0, "card": Helpers.card(6)}, "A")
	view = View.reduce_view(view, {"type": "choiceMade", "playerId": "A", "choice": {"kind": "king", "targetPlayerId": "B"}}, "A")
	view = View.reduce_view(view, {"type": "handTraded", "playerId": "A", "cards": [], "count": 0}, "A")
	view = View.reduce_view(view, {"type": "handTraded", "playerId": "B", "cards": [Helpers.card(3)], "count": 1}, "A")
	assert_eq(view.hand.size(), 0)
	assert_eq(_player(view, "A").hand_count, 0)
	view = View.reduce_view(view, {"type": "turnStarted", "playerId": "B"}, "A")
	view = View.reduce_view(view, {"type": "cardDrawn", "playerId": "B", "card": null}, "A")
	assert_eq(view.hand.size(), 0)
	assert_eq(_player(view, "A").hand_count, 0)

func test_countess_draw_collision_keeps_the_hand_count_net_zero() -> void:
	var view = Helpers.base_view("A", "B")
	view = View.reduce_view(view, {"type": "roundStarted", "roundNumber": 1, "firstPlayerId": "A", "deckCount": 8, "faceUpRemoved": []}, "A")
	view = View.reduce_view(view, {"type": "cardDealt", "playerId": "A", "card": Helpers.card(6)}, "A")
	view = View.reduce_view(view, {"type": "cardDrawn", "playerId": "A", "card": Helpers.card(7)}, "A")
	assert_eq(view.hand.size(), 2)
	assert_eq(_player(view, "A").hand_count, 2)
	# The drawn Countess is forced to discard in the same burst: net hand count 1.
	view = View.reduce_view(view, {"type": "cardDiscarded", "playerId": "A", "card": Helpers.card(7), "reason": "countess"}, "A")
	assert_eq(view.hand.size(), 1)
	assert_eq(view.hand[0].rank, 6)
	assert_eq(_player(view, "A").hand_count, 1)
	assert_eq(view.log[view.log.size() - 2].kind, "draw")
	assert_eq(view.log[view.log.size() - 1].kind, "discard")

	# Other seats see the draw card nulled, then the public discard: same net count.
	var other = Helpers.base_view("B", "A")
	other = View.reduce_view(other, {"type": "roundStarted", "roundNumber": 1, "firstPlayerId": "A", "deckCount": 8, "faceUpRemoved": []}, "B")
	other = View.reduce_view(other, {"type": "cardDealt", "playerId": "A", "card": null}, "B")
	other = View.reduce_view(other, {"type": "cardDrawn", "playerId": "A", "card": null}, "B")
	other = View.reduce_view(other, {"type": "cardDiscarded", "playerId": "A", "card": Helpers.card(7), "reason": "countess"}, "B")
	assert_eq(_player(other, "A").hand_count, 1)
	assert_eq(other.hand.size(), 0)

func test_burned_card_draw_on_an_empty_deck() -> void:
	var view = Helpers.base_view("A", "B")
	view = View.reduce_view(view, {"type": "roundStarted", "roundNumber": 1, "firstPlayerId": "A", "deckCount": 0, "faceUpRemoved": []}, "A")
	view = View.reduce_view(view, {"type": "cardDealt", "playerId": "A", "card": Helpers.card(1)}, "A")
	assert_eq(view.burned_count, 1)
	view = View.reduce_view(view, {"type": "cardDrawn", "playerId": "A", "card": null}, "A")
	assert_eq(view.burned_count, 0)
	assert_eq(view.deck_count, 0)
	assert_eq(_player(view, "A").hand_count, 2)
	assert_eq(view.hand.size(), 1) # card was null on this seat's stream
	var draw_entry = view.log[view.log.size() - 1]
	assert_eq(draw_entry.kind, "draw")
	assert_eq(draw_entry.params["shrunk"], false)

func test_handmaid_protection_clears_on_turn_start_and_round_start() -> void:
	var view = Helpers.base_view("A", "B")
	view = View.reduce_view(view, {"type": "roundStarted", "roundNumber": 1, "firstPlayerId": "A", "deckCount": 8, "faceUpRemoved": []}, "A")
	view = View.reduce_view(view, {"type": "cardPlayed", "playerId": "A", "which": 0, "card": Helpers.card(4)}, "A")
	assert_true(_player(view, "A").is_protected)
	view = View.reduce_view(view, {"type": "turnStarted", "playerId": "B"}, "A")
	assert_true(_player(view, "A").is_protected)
	view = View.reduce_view(view, {"type": "turnStarted", "playerId": "A"}, "A")
	assert_false(_player(view, "A").is_protected)

	view = View.reduce_view(view, {"type": "playerEliminated", "playerId": "B", "reason": "guard"}, "A")
	assert_true(_player(view, "B").out)
	view = View.reduce_view(view, {"type": "roundStarted", "roundNumber": 2, "firstPlayerId": "B", "deckCount": 8, "faceUpRemoved": []}, "A")
	assert_false(_player(view, "B").out)
	assert_eq(_player(view, "B").discard_pile.size(), 0)
	assert_eq(_player(view, "A").hand_count, 0)
	assert_eq(view.round_number, 2)
	assert_eq(view.burned_count, 1)

func test_player_left_removes_the_seat_keeps_the_roster_and_filters_winners() -> void:
	var view = Helpers.base_view("A", "B")
	view = View.reduce_view(view, {
		"type": "playerJoined", "player": {"id": "C", "name": "Carol", "robot": true},
	}, "A")
	assert_eq(view.players.size(), 3)
	assert_eq(view.roster["C"], "Carol")
	var join_entry = view.log[view.log.size() - 1]
	assert_eq(join_entry.kind, "join")
	assert_eq(join_entry.params["playerId"], "C")

	view = View.reduce_view(view, {"type": "roundEnded", "winnerIds": ["A", "B"], "reason": "highest-hand"}, "A")
	assert_eq(_player(view, "A").tokens, 1)
	assert_eq(_player(view, "B").tokens, 1)
	assert_eq(view.round_winner_ids.size(), 2)

	view = View.reduce_view(view, {"type": "playerLeft", "playerId": "B", "name": "Bob"}, "A")
	assert_eq(view.players.size(), 2)
	assert_eq(view.players[0].id, "A")
	assert_eq(view.players[1].id, "C")
	assert_eq(view.round_winner_ids, ["A"])
	assert_eq(view.roster["B"], "Bob")
	var leave_entry = view.log[view.log.size() - 1]
	assert_eq(leave_entry.kind, "leave")
	assert_eq(leave_entry.params["playerId"], "B")

func test_room_created_and_rematch_reset_the_scoreboard() -> void:
	var view = Helpers.base_view("A", "B")
	view = View.reduce_view(view, {"type": "roomCreated", "roomCode": "ZZZZ", "capacity": 3}, "A")
	assert_eq(view.room_code, "ZZZZ")
	assert_eq(view.capacity, 3)
	var created = view.log[view.log.size() - 1]
	assert_eq(created.kind, "info")
	assert_eq(created.params["what"], "roomCreated")
	assert_eq(created.params["roomCode"], "ZZZZ")
	assert_eq(created.params["capacity"], 3)

	_player(view, "A").tokens = 5
	_player(view, "B").tokens = 2
	_player(view, "A").out = true
	_player(view, "A").is_protected = true
	_player(view, "A").discard_pile.append(View.Card.new(1, "Guard"))
	view.round_number = 4
	view.match_winner_id = "A"
	view.round_winner_ids.clear()
	view.round_winner_ids.append("A")
	view.hand.append(View.Card.new(2, "Priest"))
	_player(view, "A").hand_count = 1

	view = View.reduce_view(view, {"type": "rematchStarted"}, "A")
	for player in view.players:
		assert_eq(player.tokens, 0)
		assert_eq(player.out, false)
		assert_eq(player.is_protected, false)
		assert_eq(player.hand_count, 0)
		assert_eq(player.discard_pile.size(), 0)
	assert_eq(view.round_number, 0)
	assert_eq(view.match_winner_id, null)
	assert_eq(view.round_winner_ids.size(), 0)
	assert_eq(view.hand.size(), 0)
	var rematch = view.log[view.log.size() - 1]
	assert_eq(rematch.kind, "info")
	assert_eq(rematch.params["what"], "rematchStarted")

func test_reduce_view_is_pure_and_handles_a_null_view() -> void:
	var original = Helpers.base_view("A", "B")
	var before := Helpers.canonical(View.view_to_dict(original))
	var folded = View.reduce_view(original, {"type": "turnStarted", "playerId": "B"}, "A")
	assert_eq(Helpers.canonical(View.view_to_dict(original)), before, "input view mutated")
	assert_eq(folded.current_turn, "B")
	assert_true(folded != original)
	assert_eq(View.reduce_view(null, {"type": "turnStarted", "playerId": "B"}, "A"), null)

func test_a_sequence_covers_every_event_type_and_every_log_kind() -> void:
	var view = Helpers.base_view("p0", "p1")
	var events := [
		{"type": "roomCreated", "roomCode": "AAAA", "capacity": 2},
		{"type": "playerJoined", "player": {"id": "p2", "name": "Carol", "robot": true}},
		{"type": "roundStarted", "roundNumber": 1, "firstPlayerId": "p0", "deckCount": 8, "faceUpRemoved": []},
		{"type": "cardDealt", "playerId": "p0", "card": Helpers.card(1)},
		{"type": "turnStarted", "playerId": "p0"},
		{"type": "cardDrawn", "playerId": "p0", "card": Helpers.card(2)},
		{"type": "cardPlayed", "playerId": "p0", "which": 0, "card": Helpers.card(1)},
		{"type": "cardFizzled", "playerId": "p0", "card": Helpers.card(1)},
		{"type": "choiceRequired", "playerId": "p0", "pendingChoice": {"kind": "guard", "playerId": "p0", "targets": ["p1"], "namedOptions": [2]}},
		{"type": "choiceMade", "playerId": "p0", "choice": {"kind": "guard", "targetPlayerId": "p1", "namedRank": 2}},
		{"type": "choiceMade", "playerId": "p0", "choice": {"kind": "baron", "targetPlayerId": "p1"}},
		{"type": "choiceMade", "playerId": "p0", "choice": {"kind": "prince", "targetPlayerId": "p1"}},
		{"type": "choiceMade", "playerId": "p0", "choice": {"kind": "king", "targetPlayerId": "p1"}},
		{"type": "choiceMade", "playerId": "p0", "choice": {"kind": "priest", "targetPlayerId": "p1"}},
		{"type": "choiceRequired", "playerId": "p0", "pendingChoice": {"kind": "priest", "playerId": "p0", "targets": ["p1"]}},
		{"type": "choiceAbandoned", "playerId": "p0"},
		{"type": "handPeeked", "playerId": "p0", "targetPlayerId": "p1", "card": Helpers.card(8)},
		{"type": "cardDiscarded", "playerId": "p1", "card": Helpers.card(7), "reason": "countess"},
		{"type": "handRevealed", "playerId": "p1", "card": Helpers.card(8)},
		{"type": "playerEliminated", "playerId": "p1", "reason": "guard"},
		{"type": "handTraded", "playerId": "p0", "cards": [], "count": 0},
		{"type": "guardMissed", "playerId": "p0", "targetId": "p1", "guessRank": 3, "rank": 1},
		{"type": "baronTied", "playerId": "p0", "targetId": "p1", "rank": 3},
		{"type": "playerLeft", "playerId": "p2", "name": "Carol"},
		{"type": "roundEnded", "winnerIds": ["p0"], "reason": "last-standing"},
		{"type": "matchEnded", "winnerId": "p0"},
		{"type": "rematchStarted"},
	]
	var seen_events: Dictionary = {}
	for event in events:
		seen_events[event["type"]] = true
		view = View.reduce_view(view, event, "p0")
		assert_true(view != null, "reduce returned null for %s" % event["type"])

	var expected_event_types := [
		"roomCreated", "playerJoined", "rematchStarted", "roundStarted",
		"cardDealt", "turnStarted", "cardDrawn", "cardPlayed", "cardFizzled",
		"choiceRequired", "choiceMade", "choiceAbandoned", "guardMissed",
		"baronTied", "handTraded", "handPeeked", "cardDiscarded", "handRevealed",
		"playerEliminated", "playerLeft", "roundEnded", "matchEnded",
	]
	assert_eq(seen_events.size(), expected_event_types.size())
	for event_type in expected_event_types:
		assert_true(seen_events.has(event_type), "sequence missing event type %s" % event_type)

	var expected_kinds := [
		"play", "fizzle", "choice", "guard", "baron", "prince", "king",
		"peek", "discard", "draw", "reveal", "eliminate", "round", "match",
		"join", "leave", "info", "miss", "tie",
	]
	assert_eq(View.LOG_KINDS, expected_kinds)
	var kinds := _log_kinds(view)
	for kind in expected_kinds:
		assert_true(kinds.has(kind), "sequence never produced log kind %s" % kind)
