extends "res://tests/test_case.gd"

## Ticket 03: snapshot ingestion rules mirror the web client — a fresh client
## takes the first snapshot as its base view; a kept view ignores the snapshot
## and folds replay events on top; events fold only when id > lastEventId.

const View = preload("res://game/view.gd")
const ViewFold = preload("res://game/view_fold.gd")
const Packets = preload("res://net/packets.gd")
const Helpers = preload("res://tests/view_helpers.gd")

func test_events_before_a_snapshot_are_ignored() -> void:
	var fold = ViewFold.new()
	fold.apply_hello(Packets.Hello.new("p0", "AAAA"))
	assert_eq(fold.view, null)
	assert_false(fold.apply_event(Packets.EventPacket.new(0, {"type": "turnStarted", "playerId": "p0"})))
	assert_eq(fold.view, null)
	assert_eq(fold.last_event_id, -1)

func test_fresh_snapshot_becomes_the_base_and_newer_events_fold() -> void:
	var fold = ViewFold.new()
	fold.apply_hello(Packets.Hello.new("p0", "AAAA"))
	fold.apply_snapshot(Packets.Snapshot.new(Helpers.base_view_dict("p0", "p1"), 2, []))
	assert_true(fold.view != null)
	assert_eq(fold.self_id, "p0")
	assert_eq(fold.last_event_id, 2)
	assert_eq(fold.view.current_turn, "p0")

	assert_true(fold.apply_event(Packets.EventPacket.new(3, {
		"type": "cardDealt", "playerId": "p0", "card": Helpers.card(1),
	})))
	assert_eq(fold.last_event_id, 3)
	assert_eq(fold.view.hand.size(), 1)
	assert_eq(fold.view.hand[0].rank, 1)
	assert_eq(fold.view.log_seq, 0) # cardDealt adds no log entry

func test_redelivered_events_and_stale_ids_are_ignored() -> void:
	var fold = ViewFold.new()
	fold.apply_hello(Packets.Hello.new("p0", "AAAA"))
	fold.apply_snapshot(Packets.Snapshot.new(Helpers.base_view_dict("p0", "p1"), 2, []))
	var before := Helpers.canonical(View.view_to_dict(fold.view))
	assert_false(fold.apply_event(Packets.EventPacket.new(1, {"type": "turnStarted", "playerId": "p1"})))
	assert_false(fold.apply_event(Packets.EventPacket.new(2, {"type": "turnStarted", "playerId": "p1"})))
	assert_eq(fold.last_event_id, 2)
	assert_eq(Helpers.canonical(View.view_to_dict(fold.view)), before)

	assert_true(fold.apply_event(Packets.EventPacket.new(3, {"type": "turnStarted", "playerId": "p1"})))
	assert_false(fold.apply_event(Packets.EventPacket.new(3, {"type": "turnStarted", "playerId": "p0"})))
	assert_eq(fold.view.current_turn, "p1")
	assert_eq(fold.last_event_id, 3)

func test_kept_view_ignores_the_snapshot_and_folds_replayed_events_on_top() -> void:
	var fold = ViewFold.new()
	fold.apply_hello(Packets.Hello.new("p0", "AAAA"))
	fold.apply_snapshot(Packets.Snapshot.new(Helpers.base_view_dict("p0", "p1"), 2, []))
	assert_true(fold.apply_event(Packets.EventPacket.new(3, {
		"type": "cardDealt", "playerId": "p0", "card": Helpers.card(1),
	})))
	var stored := Helpers.canonical(View.view_to_dict(fold.view))

	# A resume sends hello first — it must not clear the stored view — then a
	# snapshot covering the whole log, which the kept view ignores.
	fold.apply_hello(Packets.Hello.new("p0", "AAAA"))
	assert_eq(Helpers.canonical(View.view_to_dict(fold.view)), stored)
	var fresh_snapshot := Helpers.base_view_dict("p0", "p1")
	fresh_snapshot["deckCount"] = 99
	fresh_snapshot["currentTurn"] = "p1"
	fold.apply_snapshot(Packets.Snapshot.new(fresh_snapshot, 8, []))
	assert_eq(fold.last_event_id, 3)
	assert_eq(Helpers.canonical(View.view_to_dict(fold.view)), stored)

	# Replayed events after the stored position fold on top; older ids stay ignored.
	assert_false(fold.apply_event(Packets.EventPacket.new(3, {
		"type": "cardDealt", "playerId": "p0", "card": Helpers.card(8),
	})))
	assert_true(fold.apply_event(Packets.EventPacket.new(4, {"type": "turnStarted", "playerId": "p1"})))
	assert_eq(fold.last_event_id, 4)
	assert_eq(fold.view.current_turn, "p1")
	assert_eq(fold.view.hand[0].rank, 1)

func test_reset_clears_identity_view_and_position() -> void:
	var fold = ViewFold.new()
	fold.apply_hello(Packets.Hello.new("p0", "AAAA"))
	fold.apply_snapshot(Packets.Snapshot.new(Helpers.base_view_dict("p0", "p1"), 2, []))
	fold.reset()
	assert_eq(fold.self_id, "")
	assert_eq(fold.view, null)
	assert_eq(fold.last_event_id, -1)
	# A fresh snapshot after reset is accepted again.
	fold.apply_hello(Packets.Hello.new("p0", "AAAA"))
	fold.apply_snapshot(Packets.Snapshot.new(Helpers.base_view_dict("p0", "p1"), 5, []))
	assert_eq(fold.last_event_id, 5)
