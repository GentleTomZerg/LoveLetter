extends "res://tests/test_case.gd"

## Ticket 03: fixture replay parity — every fixture's snapshot + event stream
## folds to the expected view exported by the TypeScript reducer, re-delivered
## events are ignored, and a non-owner seat never folds another seat's card.

const View = preload("res://game/view.gd")
const ViewFold = preload("res://game/view_fold.gd")
const Packets = preload("res://net/packets.gd")
const Helpers = preload("res://tests/view_helpers.gd")

const FIXTURE_DIR := "res://tests/fixtures"
const FIXTURE_FILES := [
	"errors-and-close.json",
	"four-player-room.json",
	"reconnect-resume.json",
	"room-directory.json",
	"three-player-room.json",
	"two-player-room.json",
]

func _load_fixture(file_name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("%s/%s" % [FIXTURE_DIR, file_name])) as Dictionary

func _fold_stream(raw_packets: Array) -> Dictionary:
	var fold = ViewFold.new()
	var decoded: Array = []
	for raw in raw_packets:
		var packet = Packets.decode_server(JSON.stringify(raw))
		decoded.append(packet)
		match packet.type:
			"hello":
				fold.apply_hello(packet)
			"snapshot":
				fold.apply_snapshot(packet)
			"event":
				fold.apply_event(packet)
	return {"fold": fold, "packets": decoded}

func test_every_fixture_stream_folds_to_the_ts_expected_view() -> void:
	for file_name in FIXTURE_FILES:
		var fixture := _load_fixture(file_name)
		var clients: Dictionary = fixture["clients"]
		var expected_views: Dictionary = fixture["views"]
		for label in clients:
			assert_true(expected_views.has(label), "%s/%s missing expected view" % [file_name, label])
			var expected: Variant = expected_views[label]
			var stream := _fold_stream(clients[label])
			var fold = stream["fold"]
			if expected == null:
				assert_eq(fold.view, null, "%s/%s should have no view" % [file_name, label])
				continue
			assert_true(fold.view != null, "%s/%s missing folded view" % [file_name, label])
			if fold.view == null:
				continue
			assert_eq(
				Helpers.canonical(View.view_to_dict(fold.view)),
				Helpers.canonical(expected),
				"%s/%s fold parity with TS reducer" % [file_name, label],
			)

func test_redelivered_fixture_events_are_ignored() -> void:
	for file_name in FIXTURE_FILES:
		var fixture := _load_fixture(file_name)
		for label in fixture["clients"]:
			var stream := _fold_stream(fixture["clients"][label])
			var fold = stream["fold"]
			var before := Helpers.canonical(View.view_to_dict(fold.view)) if fold.view != null else "<null>"
			var last_event_id := -1
			for raw in fixture["clients"][label]:
				if raw["type"] == "event":
					last_event_id = int(raw["id"])
			if last_event_id >= 0:
				var stale = Packets.EventPacket.new(last_event_id, {"type": "cardDealt", "playerId": "p0", "card": null})
				assert_false(fold.apply_event(stale), "%s/%s accepted a stale event" % [file_name, label])
			var after := Helpers.canonical(View.view_to_dict(fold.view)) if fold.view != null else "<null>"
			assert_eq(after, before, "%s/%s view changed after stale event" % [file_name, label])

func test_non_owner_streams_never_carry_another_seats_private_card() -> void:
	for file_name in FIXTURE_FILES:
		var fixture := _load_fixture(file_name)
		for label in fixture["clients"]:
			var stream := _fold_stream(fixture["clients"][label])
			var fold = stream["fold"]
			if fold.self_id == "":
				continue
			for packet in stream["packets"]:
				if packet.type != "event":
					continue
				var event: Dictionary = packet.event
				var self_check: bool = event.get("playerId") == fold.self_id
				match event.get("type"):
					"cardDealt", "cardDrawn", "handPeeked":
						if event.get("card") != null:
							assert_true(self_check, "%s/%s saw another seat's %s card" % [file_name, label, event["type"]])
					"handTraded":
						if event.get("cards") != null:
							assert_true(self_check, "%s/%s saw another seat's trade cards" % [file_name, label])
			# The folded view's own hand only reflects this seat's hand count.
			if fold.view != null:
				var self_seat = null
				for player in fold.view.players:
					if player.id == fold.self_id:
						self_seat = player
				if self_seat != null:
					assert_eq(fold.view.hand.size(), self_seat.hand_count, "%s/%s own hand size matches handCount" % [file_name, label])

func test_kept_view_resume_folds_replay_to_match_a_fresh_snapshot() -> void:
	var fixture := _load_fixture("reconnect-resume.json")
	var clients: Dictionary = fixture["clients"]
	var expected_views: Dictionary = fixture["views"]

	var stored := _fold_stream(clients["alice-initial"])
	var fold = stored["fold"]
	assert_true(fold.view != null, "alice-initial should have a view")
	var old_position: int = fold.last_event_id
	assert_true(old_position >= 0)

	# Feed the keep-view resume stream: hello keeps the stored view, the
	# snapshot is ignored, and replayed events newer than old_position fold.
	var replayed_count := 0
	for raw in clients["alice-resumed"]:
		var packet = Packets.decode_server(JSON.stringify(raw))
		match packet.type:
			"hello":
				fold.apply_hello(packet)
			"snapshot":
				fold.apply_snapshot(packet)
			"event":
				if packet.id > old_position:
					assert_true(fold.apply_event(packet))
					replayed_count += 1
			_:
				pass
	assert_true(replayed_count > 0, "expected replayed events after the stale position")

	var expected: Variant = expected_views["alice-resumed"]
	assert_true(expected != null)
	assert_eq(
		Helpers.canonical_game_state(View.view_to_dict(fold.view)),
		Helpers.canonical_game_state(expected),
		"kept-view resume reaches the same game state as a fresh snapshot",
	)
	# The kept view retains log history while the snapshot-sourced one starts empty.
	assert_true(fold.view.log.size() > 0)
