extends "res://tests/test_case.gd"

## Ticket 04: log formatting golden strings per kind/info sub-key/activity
## line, name resolution ("You"/"yourself"/roster/raw id), entry ranks, and
## merged log ordering — mirroring logFormat.test.ts.

const View = preload("res://game/view.gd")
const LogFormat = preload("res://game/log_format.gd")
const Fixtures = preload("res://tests/fixture_helpers.gd")
const Helpers = preload("res://tests/view_helpers.gd")

func _view():
	var view = Helpers.base_view("A", "B")
	view.roster["C"] = "Carol"
	return view

func _format(kind: String, params: Dictionary, self_id: String = "A", view = null) -> String:
	if view == null:
		view = _view()
	return LogFormat.format_log_entry(view, View.LogEntry.new(1, kind, params), "en", self_id)

func _entry(kind: String, params: Dictionary, id: int = 1):
	return View.LogEntry.new(id, kind, params)

func test_play_fizzle_and_choice_lines() -> void:
	assert_eq(_format("play", {"playerId": "A", "rank": 3}), "You played Baron")
	assert_eq(_format("play", {"playerId": "B", "rank": 1}), "Bob played Guard")
	assert_eq(_format("fizzle", {"playerId": "B", "rank": 5}), "Bob's Prince had no legal target")
	assert_eq(_format("choice", {"playerId": "A"}), "You must choose a target and a card")
	assert_eq(_format("choice", {"playerId": "B"}), "Bob is choosing…")

func test_guard_baron_prince_and_king_lines() -> void:
	assert_eq(_format("guard", {"playerId": "A", "targetId": "B", "rank": 2}), "You guessed Bob has Priest")
	assert_eq(_format("baron", {"playerId": "A", "targetId": "B"}), "You compared hands with Bob")
	# Prince's target uses the "yourself" form for the viewer.
	assert_eq(_format("prince", {"playerId": "B", "targetId": "A"}), "Bob targeted yourself with the Prince")
	assert_eq(_format("king", {"playerId": "B", "targetId": "A"}), "Bob traded hands with You")
	assert_eq(_format("king", {"playerId": "B", "targetId": "C"}), "Bob traded hands with Carol")

func test_draw_lines_name_the_card_only_when_known() -> void:
	assert_eq(_format("draw", {"playerId": "B", "shrunk": true}), "Bob drew a card")
	assert_eq(_format("draw", {"playerId": "A", "shrunk": true, "name": "Countess"}), "You drew Countess")
	assert_eq(_format("draw", {"playerId": "A", "shrunk": true, "name": "Mystery"}), "You drew Mystery")
	assert_eq(_format("draw", {"playerId": "B", "shrunk": true}), "Bob drew a card")

func test_miss_and_tie_lines_use_self_and_other_forms() -> void:
	assert_eq(
		_format("miss", {"playerId": "A", "targetId": "B", "rank": 2, "played": 1}),
		"Your Guard missed — Bob didn't have the Priest",
	)
	assert_eq(
		_format("miss", {"playerId": "B", "targetId": "A", "rank": 2, "played": 1}),
		"Bob's Guard missed — You didn't have the Priest",
	)
	assert_eq(_format("tie", {"playerId": "A", "targetId": "B", "rank": 3}), "Your Baron tied Bob")
	assert_eq(_format("tie", {"playerId": "B", "targetId": "A", "rank": 3}), "Bob's Baron tied You")

func test_peek_lines() -> void:
	assert_eq(_format("peek", {"playerId": "A", "targetId": "B", "rank": 7}), "You looked at Bob's hand: Countess")
	assert_eq(_format("peek", {"playerId": "A", "targetId": "B"}), "You looked at Bob's hand")
	assert_eq(_format("peek", {"playerId": "B", "targetId": "C"}), "Bob looked at Carol's hand")

func test_discard_reveal_and_eliminate_lines() -> void:
	assert_eq(_format("discard", {"playerId": "A", "rank": 7, "reason": "countess"}), "You discarded the Countess (forced)")
	assert_eq(_format("discard", {"playerId": "B", "rank": 5, "reason": "prince"}), "Bob discarded Prince (Prince)")
	assert_eq(_format("reveal", {"playerId": "B", "rank": 8}), "Bob revealed Princess")
	assert_eq(_format("eliminate", {"playerId": "B", "reason": "guard"}), "Bob is out")
	assert_eq(_format("eliminate", {"playerId": "A", "reason": "fold"}), "You folded (disconnected)")

func test_round_match_join_and_leave_lines() -> void:
	assert_eq(
		_format("round", {"winners": ["A", "B"], "reason": "last-standing"}),
		"You and Bob won the round (last player standing)",
	)
	assert_eq(
		_format("round", {"winners": ["A", "B", "C"], "reason": "highest-hand"}),
		"You, Bob and Carol won the round (highest hand)",
	)
	assert_eq(_format("round", {"winners": ["B"], "reason": "highest-hand"}), "Bob won the round (highest hand)")
	assert_eq(_format("match", {"winnerId": "A"}), "You won the match!")
	assert_eq(_format("match", {"winnerId": "B"}), "Bob won the match!")
	# Join/leave use the stored roster name, never "You".
	assert_eq(_format("join", {"playerId": "A"}), "Alice joined")
	assert_eq(_format("leave", {"playerId": "A"}), "Alice left the game")
	assert_eq(_format("join", {"playerId": "B"}), "Bob joined")

func test_info_lines_and_activity_lines() -> void:
	assert_eq(_format("info", {"what": "roomCreated", "roomCode": "ABCD"}), "Room ABCD created")
	assert_eq(_format("info", {"what": "roundStarted", "roundNumber": 2}), "Round 2 begins")
	assert_eq(_format("info", {"what": "rematchStarted"}), "Rematch — a new match begins")
	assert_eq(_format("info", {"what": "choiceAbandoned", "playerId": "B"}), "Bob left — their choice was abandoned")
	assert_eq(_format("info", {"what": "choiceAbandoned", "playerId": "A"}), "You left — their choice was abandoned")
	assert_eq(_format("info", {"what": "playerGone", "name": "Bob"}), "Bob disconnected — seat held")
	assert_eq(_format("info", {"what": "playerBack", "name": "Bob"}), "Bob reconnected")
	assert_eq(LogFormat.format_activity_line("playerGone", "Bob"), "Bob disconnected — seat held")
	assert_eq(LogFormat.format_activity_line("playerBack", "Alice"), "Alice reconnected")
	# Activity lines work without a view (roster empty).
	assert_eq(
		LogFormat.format_log_entry(
			null, View.LogEntry.new(9, "info", {"what": "playerGone", "name": "Bob"}), "en", "A",
		),
		"Bob disconnected — seat held",
	)

func test_missing_roster_name_falls_back_to_the_raw_id() -> void:
	assert_eq(_format("guard", {"playerId": "Z", "targetId": "B", "rank": 1}), "Z guessed Bob has Guard")
	assert_eq(_format("match", {"winnerId": "Z"}), "Z won the match!")

func test_unknown_kinds_and_info_fall_back_gracefully() -> void:
	assert_eq(_format("futureKind", {"text": "raw text"}), "raw text")
	assert_eq(_format("futureKind", {}), "")
	assert_eq(_format("info", {"what": "futureInfo"}), "")
	assert_eq(_format("info", {"what": "futureInfo", "text": "raw info"}), "raw info")
	# Unknown locale falls back to English.
	assert_eq(
		LogFormat.format_log_entry(_view(), _entry("play", {"playerId": "B", "rank": 1}), "zz", "A"),
		"Bob played Guard",
	)

func test_entry_rank_matches_the_web_rules() -> void:
	assert_eq(LogFormat.entry_rank(_entry("play", {"playerId": "A", "rank": 3})), 3)
	assert_eq(LogFormat.entry_rank(_entry("fizzle", {"playerId": "A", "rank": 1})), 1)
	assert_eq(LogFormat.entry_rank(_entry("guard", {"playerId": "A", "targetId": "B", "rank": 8})), 8)
	assert_eq(LogFormat.entry_rank(_entry("reveal", {"playerId": "B", "rank": 5})), 5)
	assert_eq(LogFormat.entry_rank(_entry("discard", {"playerId": "B", "rank": 2, "reason": "prince"})), 2)
	assert_eq(LogFormat.entry_rank(_entry("peek", {"playerId": "A", "targetId": "B", "rank": 7})), 7)

	assert_eq(LogFormat.entry_rank(_entry("baron", {"playerId": "A", "targetId": "B"})), 0)
	assert_eq(LogFormat.entry_rank(_entry("round", {"winners": ["A"], "reason": "last-standing"})), 0)
	assert_eq(LogFormat.entry_rank(_entry("info", {"what": "roomCreated", "roomCode": "ABCD"})), 0)
	assert_eq(LogFormat.entry_rank(_entry("discard", {"playerId": "B", "reason": "countess"})), 0)
	assert_eq(LogFormat.entry_rank(_entry("peek", {"playerId": "A", "targetId": "B"})), 0)
	assert_eq(LogFormat.entry_rank(_entry("choice", {"playerId": "A"})), 0)
	# A draw carries the drawn card's name, not a rank: no thumbnail.
	assert_eq(LogFormat.entry_rank(_entry("draw", {"playerId": "A", "shrunk": true, "name": "Countess"})), 0)
	assert_eq(LogFormat.entry_rank(_entry("play", {"playerId": "A", "rank": 9})), 0)

func _play(id: int, rank: int):
	return _entry("play", {"playerId": "A", "rank": rank}, id)

func _info(id: int, what: String):
	return _entry("info", {"what": what}, id)

func _line(id: int, what: String, arrival: int):
	return LogFormat.ActivityLine.new(id, what, arrival)

func _plain(entry) -> Dictionary:
	return {"id": entry.id, "kind": entry.kind, "params": entry.params}

func test_latest_log_entry_follows_socket_arrival_order() -> void:
	var log := [_play(1, 3)]
	var activity := [_line(0, "playerGone", 2), _line(1, "playerBack", 3)]
	assert_eq(
		Helpers.canonical(_plain(LogFormat.latest_log_entry(log, activity, {1: 1}))),
		Helpers.canonical(_plain(_info(1, "playerBack"))),
	)
	var log2 := [_play(1, 3), _play(2, 5)]
	assert_eq(
		Helpers.canonical(_plain(LogFormat.latest_log_entry(log2, activity, {1: 1, 2: 4}))),
		Helpers.canonical(_plain(_play(2, 5))),
	)
	var activity2 := activity + [_line(2, "playerGone", 5)]
	assert_eq(
		Helpers.canonical(_plain(LogFormat.latest_log_entry(log2, activity2, {1: 1, 2: 4}))),
		Helpers.canonical(_plain(_info(2, "playerGone"))),
	)
	# Falls back to the newest log entry when activity is empty.
	assert_eq(
		Helpers.canonical(_plain(LogFormat.latest_log_entry([_play(1, 3), _play(2, 5)], [], {1: 1, 2: 2}))),
		Helpers.canonical(_plain(_play(2, 5))),
	)
	assert_eq(LogFormat.latest_log_entry([], [], {}), null)

func test_merge_log_is_newest_first_with_stable_keys() -> void:
	var log := [_play(1, 3), _play(2, 5)]
	var activity := [_line(0, "playerGone", 3), _line(1, "playerBack", 5)]
	var merged: Array = LogFormat.merge_log(log, activity, {1: 1, 2: 2})
	var keys: Array = []
	var entries: Array = []
	for item in merged:
		keys.append(item.key)
		entries.append(Helpers.canonical(_plain(item.entry)))
	var expected_entries := [
		Helpers.canonical(_plain(_info(1, "playerBack"))),
		Helpers.canonical(_plain(_info(0, "playerGone"))),
		Helpers.canonical(_plain(_play(2, 5))),
		Helpers.canonical(_plain(_play(1, 3))),
	]
	assert_eq(keys, ["a1", "a0", "v2", "v1"])
	assert_eq(entries, expected_entries)

func test_merge_log_sorts_missing_arrival_stamps_as_oldest() -> void:
	var merged: Array = LogFormat.merge_log([_play(2, 5)], [_line(0, "playerBack", 3)], {})
	assert_eq(merged[0].key, "a0")
	assert_eq(merged[1].key, "v2")

func test_every_fixture_log_entry_formats_cleanly() -> void:
	for file_name in Fixtures.PROTOCOL_FIXTURE_FILES:
		var fixture := Fixtures.load_fixture(file_name)
		for label in fixture["views"]:
			var expected: Variant = fixture["views"][label]
			if expected == null:
				continue
			var view = View.view_from_dict(expected)
			var self_id := ""
			for raw in fixture["clients"][label]:
				if raw["type"] == "hello":
					self_id = raw["playerId"]
					break
			for entry in view.log:
				var line := LogFormat.format_log_entry(view, entry, "en", self_id)
				assert_true(line != "", "%s/%s log entry %s formatted empty" % [file_name, label, entry.kind])
				assert_false(line.contains("{"), "%s/%s left a placeholder: %s" % [file_name, label, line])
