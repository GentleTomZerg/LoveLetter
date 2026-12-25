extends "res://tests/test_case.gd"

## Ticket 05: pure moment grouping (log entries -> moments in order) and the
## held-draw ledger — the correctness contract of the web `story.ts`, with
## none of `scenes.ts`'s DOM staging. Mirrors `story.test.ts` plus moment
## ordering over every committed fixture stream.

const View = preload("res://game/view.gd")
const Moments = preload("res://game/moments.gd")
const Helpers = preload("res://tests/view_helpers.gd")
const Fixtures = preload("res://tests/fixture_helpers.gd")
const ViewFold = preload("res://game/view_fold.gd")
const Packets = preload("res://net/packets.gd")

func _entry(id: int, kind: String, params: Dictionary = {}) -> View.LogEntry:
	return View.LogEntry.new(id, kind, params)

func _draw(id: int, player_id: String, opts: Dictionary = {}) -> View.LogEntry:
	var params := {
		"playerId": player_id,
		"shrunk": opts.get("shrunk", true),
	}
	if opts.has("name"):
		params["name"] = opts["name"]
	return _entry(id, "draw", params)

func _state() -> Moments.StoryState:
	return Moments.initial_state()

func _run(entries: Array, state: Moments.StoryState = null, position: int = Moments.NO_POSITION) -> Moments.MomentsResult:
	if state == null:
		state = _state()
	return Moments.moments_for(entries, state, position)

func _ids(draws: Array) -> Array:
	var out: Array = []
	for raw in draws:
		out.append((raw as Moments.DrawRecord).entry_id)
	return out

func _moment_ids(moments: Array) -> Array:
	var out: Array = []
	for raw in moments:
		var moment: Moments.Moment = raw
		out.append(moment.entry_ids.duplicate())
	return out

func _moment_kinds(moments: Array) -> Array:
	var out: Array = []
	for raw in moments:
		out.append((raw as Moments.Moment).kind)
	return out

func _base_view() -> View.ViewState:
	var d := Helpers.base_view_dict("A", "B")
	d["players"][0]["handCount"] = 2
	d["players"][1]["handCount"] = 1
	d["hand"] = [Helpers.card(1)]
	return View.view_from_dict(d)

## --- Ledger basics (story.test.ts heldAndReleased + storyPosition) ---

func test_held_and_released_splits_draws_against_the_story_position() -> void:
	var draws := [
		Moments.DrawRecord.new(11, "B", true, "", false),
		Moments.DrawRecord.new(13, "C", true, "", false),
	]
	var at_four := Moments.held_and_released(draws, 4)
	assert_eq(_ids(at_four.held), [11, 13])
	assert_eq(at_four.released.size(), 0)

	var at_twelve := Moments.held_and_released(draws, 12)
	assert_eq(_ids(at_twelve.held), [13])
	assert_eq(_ids(at_twelve.released), [11])

	var at_thirteen := Moments.held_and_released(draws, 13)
	assert_eq(at_thirteen.held.size(), 0)
	assert_eq(_ids(at_thirteen.released), [11, 13])

	# No position (empty log / mount baseline) classifies nothing.
	var none := Moments.held_and_released(draws, Moments.NO_POSITION)
	assert_eq(none.held.size(), 0)
	assert_eq(none.released.size(), 0)

func test_cancelled_draws_never_release_or_hold() -> void:
	var draws := [Moments.DrawRecord.new(6, "B", true, "", true)]
	assert_eq(Moments.held_and_released(draws, 4).held.size(), 0)
	assert_eq(Moments.held_and_released(draws, 4).released.size(), 0)
	assert_eq(Moments.held_and_released(draws, 8).held.size(), 0)
	assert_eq(Moments.held_and_released(draws, 8).released.size(), 0)

func test_held_draws_reads_the_states_ledger() -> void:
	var state := _state()
	state.draws.append(Moments.DrawRecord.new(6, "B", true, "", false))
	state.draws.append(Moments.DrawRecord.new(9, "C", true, "", false))
	assert_eq(_ids(Moments.held_draws(state, 5)), [6, 9])
	assert_eq(_ids(Moments.held_draws(state, 6)), [9])
	assert_eq(Moments.held_draws(state, 9).size(), 0)

func test_story_position_is_the_head_moments_last_entry_id_or_newest_id() -> void:
	var first := _entry(1, "info", {"what": "roundStarted", "roundNumber": 1})
	var play := _entry(2, "play", {"playerId": "A", "rank": 4})
	var log := [first, play]
	var head := Moments.Moment.new("play", [play])
	assert_eq(Moments.story_position(log, head), 2)
	assert_eq(Moments.story_position(log, null), 2)
	assert_eq(Moments.story_position([], null), Moments.NO_POSITION)
	# A multi-entry moment positions at its completion (last) entry.
	var guard_moment := Moments.Moment.new("guard", [
		_entry(3, "play", {"playerId": "A", "rank": 1}),
		_entry(4, "choice", {"playerId": "A"}),
		_entry(5, "guard", {"playerId": "A", "targetId": "B", "rank": 2}),
		_entry(6, "miss", {"playerId": "A", "targetId": "B", "rank": 2, "played": 1}),
	])
	assert_eq(Moments.story_position([guard_moment.entries[0], guard_moment.entries[1], guard_moment.entries[2], guard_moment.entries[3]], guard_moment), 6)

## --- Ledger folding via moments_for (story.test.ts storyFor cases) ---

func test_moments_for_folds_draws_into_the_ledger_and_emits_their_moments() -> void:
	var result := _run([
		_entry(1, "play", {"playerId": "A", "rank": 4}),
		_draw(2, "B"),
	])
	assert_eq(_moment_kinds(result.moments), ["play", "draw"])
	assert_eq(_moment_ids(result.moments), [[1], [2]])
	assert_eq(result.state.draws.size(), 1)
	var record: Moments.DrawRecord = result.state.draws[0]
	assert_eq(record.entry_id, 2)
	assert_eq(record.player_id, "B")
	assert_true(record.shrunk)
	assert_eq(record.name, "")
	assert_false(record.cancelled)

func test_draw_name_is_carried_only_when_the_stream_knows_it() -> void:
	var mine := _run([_draw(2, "A", {"name": "Countess"})])
	assert_eq(mine.state.draws[0].name, "Countess")
	var theirs := _run([_draw(2, "A")])
	assert_eq(theirs.state.draws[0].name, "")
	assert_false(theirs.state.draws[0].name == "Countess")

func test_ledger_remembers_draws_across_batches() -> void:
	var first := _run([_draw(6, "B")])
	var second := _run([
		_entry(7, "play", {"playerId": "C", "rank": 4}),
		_draw(8, "C"),
	], first.state)
	assert_eq(_ids(second.state.draws), [6, 8])

func test_a_draw_is_held_until_its_moment_is_reached_then_released_once() -> void:
	# Busy with an earlier moment (position 8) — the draw (11) folds held.
	var first := _run([_draw(11, "B"), _entry(12, "play", {"playerId": "C", "rank": 4})], _state(), 8)
	assert_eq(_ids(first.held), [11])
	assert_eq(first.released.size(), 0)
	assert_eq(_ids(Moments.held_draws(first.state, 8)), [11])

	# The story reaches the draw moment (last entry id 11): the draw releases.
	var reached := Moments.held_and_released(first.state.draws, 11)
	assert_eq(reached.held.size(), 0)
	assert_eq(_ids(reached.released), [11])
	assert_eq(Moments.held_draws(first.state, 11).size(), 0)
	# Re-classifying stays stable — released exactly once, never duplicated.
	var again := Moments.held_and_released(first.state.draws, 11)
	assert_eq(_ids(again.released), [11])
	assert_eq(again.held.size(), 0)

func test_draws_behind_multiple_queued_moments_release_together_on_drain() -> void:
	var s := _state()
	var first := _run([_draw(11, "B")], s, 4)
	var second := _run([_draw(13, "C")], first.state, 4)
	var split := Moments.held_and_released(second.state.draws, 4)
	assert_eq(_ids(split.held), [11, 13])
	assert_eq(split.released.size(), 0)
	var drained := Moments.held_and_released(second.state.draws, 13)
	assert_eq(drained.held.size(), 0)
	assert_eq(_ids(drained.released), [11, 13])

func test_reduced_motion_releases_draws_immediately() -> void:
	# Reduced motion enqueues nothing, so the position is always the newest id.
	var result := _run([_draw(11, "B")], _state(), 11)
	assert_eq(result.held.size(), 0)
	assert_eq(_ids(result.released), [11])
	assert_eq(Moments.held_draws(result.state, 11).size(), 0)

func test_mount_baseline_and_empty_ledger_hold_nothing() -> void:
	var result := _run([], _state(), 8)
	assert_eq(result.moments.size(), 0)
	assert_eq(result.held.size(), 0)
	assert_eq(result.released.size(), 0)
	assert_eq(result.state.draws.size(), 0)
	assert_eq(Moments.held_draws(Moments.initial_state(), 8).size(), 0)

## --- Edge ①: the forced-Countess cancellation ---

func test_countess_collision_cancels_a_held_draw_on_the_drawers_own_stream() -> void:
	var first := _run([_draw(6, "B", {"name": "Countess"})], _state(), 5)
	assert_eq(_ids(first.held), [6])
	var after := _run([
		_entry(7, "discard", {"playerId": "B", "rank": 7, "reason": "countess"}),
	], first.state, 5)
	assert_true(after.state.draws[0].cancelled)
	# A cancelled draw never releases — releasing it would show a gone card
	# and underflow the hand count.
	assert_eq(Moments.held_and_released(after.state.draws, 7).released.size(), 0)
	assert_eq(Moments.held_and_released(after.state.draws, 7).held.size(), 0)

func test_countess_collision_cancels_the_most_recent_held_draw_without_a_name() -> void:
	# Other viewers see no card name; the hand count is public, so it must not
	# underflow there either.
	var first := _run([_draw(6, "B")], _state(), 5)
	var after := _run([
		_entry(7, "discard", {"playerId": "B", "rank": 7, "reason": "countess"}),
	], first.state, 5)
	assert_true(after.state.draws[0].cancelled)

func test_countess_collision_cancels_only_the_matching_draw_in_a_two_draw_burst() -> void:
	var first := _run([_draw(9, "B", {"name": "Countess"})], _state(), 8)
	var after := _run([
		_entry(10, "discard", {"playerId": "B", "rank": 7, "reason": "countess"}),
		_entry(11, "play", {"playerId": "C", "rank": 4}),
		_draw(12, "C", {"name": "King"}),
	], first.state, 8)
	var by_id := {}
	for raw in after.state.draws:
		by_id[(raw as Moments.DrawRecord).entry_id] = raw
	assert_true(by_id[9].cancelled)
	assert_false(by_id[12].cancelled)
	assert_eq(_ids(after.held), [12])

func test_countess_collision_ignores_prince_discards_and_released_draws() -> void:
	var first := _run([_draw(6, "B")], _state(), 5)
	var prince := _run([
		_entry(7, "discard", {"playerId": "B", "rank": 3, "reason": "prince"}),
	], first.state, 5)
	assert_false(prince.state.draws[0].cancelled)
	# A released draw (entryId <= position) was already applied — cancelling
	# it would drop it from the display retroactively.
	var released := _run([
		_entry(7, "discard", {"playerId": "B", "rank": 7, "reason": "countess"}),
	], first.state, 6)
	assert_false(released.state.draws[0].cancelled)

## --- Edge ③: two draws in one burst ---

func test_two_draws_in_one_burst_hold_and_release_together() -> void:
	var burst := _run([
		_draw(9, "B", {"name": "Guard"}),
		_entry(10, "play", {"playerId": "C", "rank": 4}),
		_draw(11, "C"),
	], _state(), 8)
	assert_eq(_ids(burst.held), [9, 11])
	assert_eq(burst.released.size(), 0)
	var drained := Moments.held_and_released(burst.state.draws, 11)
	assert_eq(drained.held.size(), 0)
	assert_eq(_ids(drained.released), [9, 11])

## --- Edge ②: burned-card draw + lagged display view ---

func test_burned_card_draw_never_inflates_the_deck() -> void:
	var result := _run([_draw(6, "B", {"shrunk": false})], _state(), 5)
	assert_eq(result.state.draws[0].shrunk, false)
	var v := _base_view()
	v.deck_count = 0
	var lagged := Moments.lag_view_of(v, result.held)
	assert_eq(lagged.deck_count, 0) # the deck never shrank — not inflated
	assert_eq(lagged.players[1].hand_count, 0) # B's held draw is still withheld

func test_lag_view_withholds_held_draws_by_hand_identity_deck_and_counts() -> void:
	var d := Helpers.base_view_dict("A", "B")
	d["deckCount"] = 10
	d["hand"] = [Helpers.card(1), Helpers.card(1), Helpers.card(2)]
	d["players"][0]["handCount"] = 3
	d["players"][1]["handCount"] = 2
	var v := View.view_from_dict(d)
	var held := [
		Moments.DrawRecord.new(6, "A", true, "Guard", false),
		Moments.DrawRecord.new(7, "B", true, "", false),
	]
	var lagged := Moments.lag_view_of(v, held)
	assert_eq(lagged.deck_count, 12) # both held draws shrank the deck — inflated back
	assert_eq(lagged.players[0].hand_count, 2) # A's held draw withheld
	assert_eq(lagged.players[1].hand_count, 1) # B's held draw withheld
	assert_eq(lagged.hand.size(), 2) # the held Guard removed by identity
	assert_eq(lagged.hand[0].name, "Guard") # the duplicate keeps its own slot
	assert_eq(lagged.hand[1].name, "Priest")
	# Everything else is untouched.
	assert_eq(lagged.phase, "round")
	assert_eq(lagged.players[0].tokens, 0)
	assert_eq(lagged.current_turn, "A")
	# And the true view was not mutated.
	assert_eq(v.deck_count, 10)
	assert_eq(v.hand.size(), 3)

func test_lag_view_returns_the_same_view_when_nothing_is_held() -> void:
	var v := _base_view()
	assert_true(Moments.lag_view_of(v, []) == v)

## --- Ordering across every committed fixture stream ---

func _fixture_logs() -> Array:
	var logs: Array = []
	for file_name in Fixtures.PROTOCOL_FIXTURE_FILES:
		var fixture := Fixtures.load_fixture(file_name)
		for label in fixture["clients"]:
			var fold = ViewFold.new()
			for raw in fixture["clients"][label]:
				var packet = Packets.decode_server(JSON.stringify(raw))
				match packet.type:
					"hello":
						fold.apply_hello(packet)
					"snapshot":
						fold.apply_snapshot(packet)
					"event":
						fold.apply_event(packet)
			if fold.view == null or fold.view.log.is_empty():
				continue
			logs.append({"label": "%s/%s" % [file_name, label], "log": fold.view.log})
	return logs

func test_moments_preserve_log_order_for_every_fixture_stream() -> void:
	var logs := _fixture_logs()
	assert_true(logs.size() > 0, "expected fixture logs to exercise")
	for item in logs:
		var log: Array = item["log"]
		var result := _run(log, _state(), log[log.size() - 1].id)
		var flattened: Array[int] = []
		var last_id := -1
		for raw in result.moments:
			var moment: Moments.Moment = raw
			for entry_id in moment.entry_ids:
				assert_true(entry_id > last_id, "%s moment order" % item["label"])
				last_id = entry_id
				flattened.append(entry_id)
		# Every entry is narrated exactly once — emitted or still pending.
		var covered: Array[int] = flattened.duplicate()
		if result.state.pending != null:
			for entry in result.state.pending.entries:
				covered.append(entry.id)
		var expected_ids: Array[int] = []
		for entry in log:
			expected_ids.append(entry.id)
		covered.sort()
		assert_eq(covered, expected_ids, "%s covers every log entry once" % item["label"])

func test_grouping_is_independent_of_batch_boundaries() -> void:
	var logs := _fixture_logs()
	assert_true(logs.size() > 0)
	for item in logs:
		var log: Array = item["log"]
		var one_batch := _run(log, _state(), log[log.size() - 1].id)
		var state := _state()
		var per_entry_moments: Array = []
		for entry in log:
			var step := _run([entry], state, entry.id)
			state = step.state
			per_entry_moments.append_array(step.moments)
		assert_eq(_moment_ids(per_entry_moments), _moment_ids(one_batch.moments), "%s batch parity" % item["label"])
		assert_eq(_moment_kinds(per_entry_moments), _moment_kinds(one_batch.moments), "%s batch kind parity" % item["label"])
