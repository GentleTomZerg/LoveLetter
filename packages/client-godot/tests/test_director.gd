extends "res://tests/test_case.gd"

## Ticket 06: TableDirector queue ordering/await sequencing, skip and reduced
## motion instant finish, held-draw release timing, and the ADR-0011 duration
## budget.

const Moments = preload("res://game/moments.gd")
const Durations = preload("res://game/moment_durations.gd")
const Director = preload("res://game/table_director.gd")
const StubMoment = preload("res://tests/stub_moment.gd")
const View = preload("res://game/view.gd")

func _entry(id: int, kind: String, params: Dictionary = {}) -> View.LogEntry:
	return View.LogEntry.new(id, kind, params)

func _moment(kind: String, entries: Array) -> Moments.Moment:
	return Moments.Moment.new(kind, entries)

func _play_moment(id: int, rank: int = 4) -> Moments.Moment:
	return _moment("play", [_entry(id, "play", {"playerId": "A", "rank": rank})])

func _director() -> Node:
	var d = Director.new()
	var made: Array = []
	d.moment_factory = func(moment):
		var stub = StubMoment.new()
		stub.name = "Moment%d" % moment.last_entry_id()
		made.append(stub)
		return stub
	d.set_meta("made", made)
	return d

func _stubs(d) -> Array:
	return d.get_meta("made")

func test_director_plays_moments_in_order_without_overlap_or_drops() -> void:
	var d = _director()
	var m1 := _play_moment(2)
	var m2 := _play_moment(5)
	var m3 := _play_moment(9)
	var started: Array = []
	d.moment_started.connect(func(m): started.append(m.last_entry_id()))
	d.enqueue_many([m1, m2, m3])
	var stubs := _stubs(d)
	assert_eq(stubs.size(), 1, "only the head moment is instantiated")
	assert_eq(stubs[0].play_count, 1)
	assert_true(stubs[0].active)
	assert_eq(started, [2])
	assert_eq(d.story_position([_entry(1, "info"), _entry(2, "play"), _entry(5, "play"), _entry(9, "play")]), 2)
	d.finish_current_now()
	stubs = _stubs(d)
	assert_eq(stubs.size(), 2, "next moment starts after the current finishes")
	assert_false(stubs[0].active)
	assert_true(stubs[1].active)
	assert_eq(stubs[1].play_count, 1)
	assert_eq(started, [2, 5])
	assert_eq(d.story_position([_entry(1, "info"), _entry(2, "play"), _entry(5, "play"), _entry(9, "play")]), 5)
	d.finish_current_now()
	assert_eq(_stubs(d).size(), 3)
	assert_true(_stubs(d)[2].active)
	d.finish_current_now()
	assert_eq(_stubs(d).size(), 3, "no extra moments were created or dropped")
	assert_false(d.is_busy())
	assert_eq(started, [2, 5, 9])
	# Every moment was played once, in order, and only one was active at a time.
	for stub in _stubs(d):
		assert_eq(stub.play_count, 1)
		assert_false(stub.active)
	d.free()

func test_skip_finishes_only_the_current_moment() -> void:
	var d = _director()
	var m1 := _play_moment(2)
	var m2 := _play_moment(5)
	d.enqueue_many([m1, m2])
	assert_eq(d.queue_size(), 1, "one moment waits behind the current one")
	d.finish_current_now()
	assert_eq(d.queue_size(), 0)
	assert_eq(_stubs(d).size(), 2)
	assert_true(_stubs(d)[1].active)
	assert_eq(_stubs(d)[0].finish_count, 1)
	assert_eq(_stubs(d)[1].finish_count, 0, "skip must not finish the next moment")
	d.free()

func test_reduced_motion_instant_drains_and_releases_draws() -> void:
	var d = _director()
	d.reduced_motion = true
	var log := [_entry(2, "play", {"playerId": "A", "rank": 4}), _entry(5, "draw", {"playerId": "B", "shrunk": true})]
	var state := Moments.initial_state()
	var folded := Moments.moments_for(log, state, 2)
	d.enqueue_many([_play_moment(2), _moment("draw", [log[1]])])
	assert_false(d.is_busy(), "reduced motion drains every queued moment immediately")
	assert_eq(_stubs(d).size(), 2)
	for stub in _stubs(d):
		assert_eq(stub.play_count, 1)
		assert_eq(stub.finish_count, 1)
		assert_true(stub.context["reduced_motion"])
		assert_false(stub.active)
	# The position is the newest log id, so held draws release immediately.
	assert_eq(d.story_position(log), 5)
	assert_eq(d.held_draws(folded.state, log).size(), 0)
	assert_eq(d.held(folded.state, log).released.size(), 1)
	d.free()

func test_held_draw_release_timing_matches_director_position() -> void:
	var d = _director()
	var log := [
		_entry(1, "info", {"what": "roundStarted", "roundNumber": 1}),
		_entry(2, "play", {"playerId": "A", "rank": 4}),
		_entry(3, "draw", {"playerId": "B", "shrunk": true}),
		_entry(5, "play", {"playerId": "B", "rank": 4}),
		_entry(7, "draw", {"playerId": "A", "shrunk": true}),
	]
	var state := Moments.initial_state()
	var result := Moments.moments_for(log, state, 2)
	var m1 := _play_moment(2)
	var m2 := _moment("draw", [log[2]])
	var m3 := _play_moment(5)
	var m4 := _moment("draw", [log[4]])
	d.enqueue_many([m1, m2, m3, m4])
	# Head moment tells up to entry 2: both draws are still ahead → held.
	assert_eq(d.story_position(log), 2)
	assert_eq(_ids(d.held_draws(result.state, log)), [3, 7])
	d.finish_current_now()
	# The draw moment (entry 3) is current: its own draw stays held until the
	# moment lands (Draw A — hold & land); draw 7 is still ahead.
	assert_eq(d.story_position(log), 2)
	assert_eq(_ids(d.held_draws(result.state, log)), [3, 7])
	assert_eq(d.held(result.state, log).released.size(), 0)
	d.finish_current_now()
	# The play moment (entry 5) finishes the draw: draw 3 releases, draw 7 stays held.
	assert_eq(d.story_position(log), 5)
	assert_eq(_ids(d.held_draws(result.state, log)), [7])
	assert_eq(_ids(d.held(result.state, log).released), [3])
	d.finish_current_now()
	# The draw moment for entry 7 holds its own draw too (position stays at 5).
	assert_eq(d.story_position(log), 5)
	assert_eq(_ids(d.held_draws(result.state, log)), [7])
	assert_eq(_ids(d.held(result.state, log).released), [3])
	d.finish_current_now()
	# Drained → position stays the newest log id (7): the last draw releases.
	assert_false(d.is_busy())
	assert_eq(d.story_position(log), 7)
	assert_eq(d.held_draws(result.state, log).size(), 0)
	assert_eq(_ids(d.held(result.state, log).released), [3, 7])
	d.free()

func test_a_draw_moment_holds_its_draw_until_it_finishes() -> void:
	var d = _director()
	var log := [_entry(1, "draw", {"playerId": "A", "shrunk": true})]
	var result := Moments.moments_for(log, Moments.initial_state(), 1)
	var m := _moment("draw", [log[0]])
	d.enqueue(m)
	assert_true(d.is_busy())
	assert_eq(d.story_position(log), 0, "the draw moment holds its draw at the pre-draw position")
	assert_eq(_ids(d.held_draws(result.state, log)), [1])
	d.finish_current_now()
	assert_false(d.is_busy())
	assert_eq(d.story_position(log), 1, "the draw releases once the moment finishes")
	assert_eq(d.held_draws(result.state, log).size(), 0)
	d.free()


func _ids(draws: Array) -> Array:
	var out: Array = []
	for raw in draws:
		out.append((raw as Moments.DrawRecord).entry_id)
	return out

func test_skip_releases_held_draws_immediately_when_the_queue_drains() -> void:
	var d = _director()
	var log := [_entry(2, "play", {"playerId": "A", "rank": 4}), _entry(6, "draw", {"playerId": "B", "shrunk": true})]
	var result := Moments.moments_for(log, Moments.initial_state(), 2)
	d.enqueue(_play_moment(2))
	assert_eq(_ids(d.held_draws(result.state, log)), [6])
	d.finish_current_now()
	assert_eq(d.story_position(log), 6)
	assert_eq(d.held_draws(result.state, log).size(), 0)
	d.free()

func test_moment_duration_constants_fit_the_adr_0011_slot_budget() -> void:
	assert_eq(Durations.ADVANCE_SLOT_MS, 3500, "ADR-0011 advance slot floor")
	assert_eq(Durations.NARRATION_SLOT_MS, 4800, "ADR-0011 narration slot floor")
	for piece in Durations.PIECES:
		var ms: int = Durations.PIECES[piece]
		assert_true(ms >= 600, "%s must be at least 0.6s" % piece)
		assert_true(ms <= Durations.MAX_BANNER_MS, "%s within the 2.8s banner bound" % piece)
		assert_true(ms <= Durations.ceiling_for_piece(piece), "%s within its moment ceiling" % piece)
		assert_true(ms <= Durations.ADVANCE_SLOT_MS, "%s within the advance slot" % piece)
		assert_true(ms <= Durations.NARRATION_SLOT_MS, "%s within the narration slot" % piece)
	assert_true(Durations.MAX_CARD_PLAY_MS <= 2400, "card-play ceiling ~2.2-2.4s")
	assert_true(Durations.MAX_DRAW_MS <= 1500, "draw ceiling 1.5s")
	assert_true(Durations.MAX_ELIMINATE_MS <= 2000, "elimination ceiling 2.0s")
	for kind in Durations.MOMENT_PIECES:
		var duration := Durations.duration_for_piece(Durations.MOMENT_PIECES[kind])
		assert_true(duration > 0 and duration <= Durations.ADVANCE_SLOT_MS, "%s moment duration fits the slot" % kind)

func test_every_moment_piece_scene_instantiates_and_honours_the_contract() -> void:
	for piece in Durations.PIECES:
		var path := Durations.scene_path_for_piece(piece)
		assert_true(ResourceLoader.exists(path), "%s scene exists" % piece)
		var scene: PackedScene = load(path)
		assert_true(scene != null, "%s scene loads" % piece)
		var node = scene.instantiate()
		assert_eq(node.piece, piece)
		assert_true(node.has_method("play"), "%s exposes play" % piece)
		assert_true(node.has_method("finish_now"), "%s exposes finish_now" % piece)
		assert_true(node.has_signal("finished"), "%s exposes finished" % piece)
		assert_true(node.get_node_or_null("AnimationPlayer") != null, "%s has an AnimationPlayer" % piece)
		var finished_count := [0]
		node.finished.connect(func(): finished_count[0] += 1)
		node.play({"moment": null, "reduced_motion": true, "entry_ids": [], "entries": []})
		assert_eq(finished_count[0], 1, "%s reduced-motion play finishes once" % piece)
		node.finish_now()
		assert_eq(finished_count[0], 1, "%s finish_now is idempotent" % piece)
		node.free()

func test_click_or_space_input_skips_the_current_moment_before_gui() -> void:
	var d = _director()
	d.enqueue_many([_play_moment(2), _play_moment(5)])
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	d._input(click)
	assert_eq(_stubs(d).size(), 2, "a click over the table skips only the current moment")
	assert_true(_stubs(d)[1].active)
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	d._input(space)
	assert_false(d.is_busy(), "Space finishes the next moment")
	d.free()

func test_director_context_carries_view_seats_targets_and_entry_ids() -> void:
	var d = _director()
	d.view = View.view_from_dict({"phase": "round", "roomCode": "ABCD"})
	d.self_id = "A"
	d.roster = {"A": "Alice"}
	d.context_provider = func(_moment):
		return {"seats": {"A": "seat_a"}, "targets": {"seat_positions": {"A": Vector2(100, 200)}}}
	var m := _play_moment(4)
	d.enqueue(m)
	var ctx: Dictionary = _stubs(d)[0].context
	assert_eq(ctx["entry_ids"], [4])
	assert_eq(ctx["entries"].size(), 1)
	assert_true(ctx["view"] != null)
	assert_eq(ctx["seats"]["A"], "seat_a")
	assert_eq(ctx["targets"]["seat_positions"]["A"], Vector2(100, 200))
	assert_eq(ctx["self_id"], "A")
	assert_eq(ctx["roster"]["A"], "Alice")
	d.free()


func test_director_and_moments_honour_the_narration_speed() -> void:
	var d = _director()
	d.speed_scale = 0.6
	d.enqueue(_play_moment(4))
	var ctx: Dictionary = _stubs(d)[0].context
	assert_true(is_equal_approx(ctx["speed_scale"], 0.6), "context carries the director speed")
	d.free()
	# Moment scenes read the context speed; the round banner never slows below
	# normal so it stays inside the server advance slot (ADR-0011).
	for row in [["guard", 0.6, 0.6], ["draw", 1.4, 1.4], ["round_banner", 0.6, 1.0], ["match_banner", 0.6, 0.6]]:
		var scene_path: String = Durations.scene_path_for_piece(str(row[0]))
		var node = load(scene_path).instantiate()
		node.play({"moment": null, "reduced_motion": true, "entry_ids": [], "entries": [], "speed_scale": row[1]})
		assert_true(is_equal_approx(node.motion_speed(), row[2]),
			"%s at %s -> %s" % [str(row[0]), str(row[1]), str(node.motion_speed())])
		node.free()
	var normal = load(Durations.scene_path_for_piece("play")).instantiate()
	normal.play({"moment": null, "reduced_motion": true, "entry_ids": [], "entries": []})
	assert_true(is_equal_approx(normal.motion_speed(), 1.0), "default speed is normal")
	normal.free()

func test_moment_motion_uses_deck_start_pile_end_and_draw_name_rank() -> void:
	var targets := {
		"seat_positions": {"A": Vector2(100, 100)},
		"pile_positions": {"A": Vector2(150, 200)},
		"deck_position": Vector2(300, 100),
		"hand_positions": {"A": Vector2(400, 500)},
		"center": Vector2(200, 150),
	}
	# Draw starts at the deck, lands on the new hand slot (Draw A) and resolves
	# the private draw name to the face-up rank.
	var draw_node = load("res://game/moments/draw.tscn").instantiate()
	var draw_moment := _moment("draw", [_entry(1, "draw", {"playerId": "A", "shrunk": true, "name": "Priest"})])
	var draw_ctx := {"moment": draw_moment, "targets": targets, "reduced_motion": true, "locale": "en", "self_id": "A"}
	draw_node.play(draw_ctx)
	assert_eq(draw_node._start_position(), Vector2(210, -29), "draw starts at the deck center")
	assert_eq(draw_node._end_position(), Vector2(310, 371), "draw lands on the hand slot when supplied")
	assert_eq(draw_node.draw_rank(), 2, "draw name resolves to the card rank")
	assert_true(draw_node.get_node("%Card").texture.resource_path.ends_with("/2.png"), "draw name maps to the card face")
	draw_node.free()
	# Without hand_positions the draw falls back to the actor's seat center.
	var fallback_targets := {
		"seat_positions": {"A": Vector2(100, 100)},
		"pile_positions": {"A": Vector2(150, 200)},
		"deck_position": Vector2(300, 100),
		"center": Vector2(200, 150),
	}
	var draw_fallback = load("res://game/moments/draw.tscn").instantiate()
	draw_fallback.play({"moment": draw_moment, "targets": fallback_targets, "reduced_motion": true, "locale": "en", "self_id": "A"})
	assert_eq(draw_fallback._end_position(), Vector2(10, -29), "draw falls back to the actor's seat center")
	draw_fallback.free()
	# Discard lands on the actor's discard pile, not back at the seat center.
	var discard_node = load("res://game/moments/discard.tscn").instantiate()
	var discard_moment := _moment("discard", [_entry(2, "discard", {"playerId": "A", "rank": 3, "reason": "prince"})])
	var discard_ctx := {"moment": discard_moment, "targets": targets, "reduced_motion": true, "locale": "en"}
	discard_node.play(discard_ctx)
	assert_eq(discard_node._end_position(), Vector2(60, 71), "discard ends at the pile center")
	discard_node.free()
