extends "res://tests/test_case.gd"

## Ticket 04: the en message dictionary matches the TypeScript dictionary
## (exact strings), interpolation/fallbacks behave like the web client, and
## every protocol error/roomClosed code resolves to a message.

const Messages = preload("res://game/messages.gd")
const Fixtures = preload("res://tests/fixture_helpers.gd")

func test_en_messages_match_the_typescript_dictionary_fixture() -> void:
	var fixture := Fixtures.load_fixture("messages-en.json")
	assert_true(fixture.has("messages"), "messages-en.json is missing messages")
	var expected: Dictionary = fixture["messages"]
	assert_eq(JSON.stringify(Messages.EN), JSON.stringify(expected))
	assert_eq(Messages.MESSAGES["en"], Messages.EN)

func test_interpolation_replaces_known_tokens_and_preserves_others() -> void:
	assert_eq(Messages.interpolate("Hello {name}", {"name": "Alice"}), "Hello Alice")
	assert_eq(Messages.interpolate("Deck: {count}", {"count": 7}), "Deck: 7")
	assert_eq(Messages.interpolate("{a} and {b}", {"a": "x", "b": "y"}), "x and y")
	assert_eq(Messages.interpolate("Hi {name}, {missing}", {"name": "Alice"}), "Hi Alice, {missing}")
	assert_eq(Messages.interpolate("No tokens here", {"unused": "x"}), "No tokens here")
	assert_eq(Messages.interpolate("Empty params {name}", {}), "Empty params {name}")
	assert_eq(Messages.interpolate("Braces {} and {not word}", {"not": "x"}), "Braces {} and {not word}")

func test_t_falls_back_to_english_then_the_key() -> void:
	assert_eq(Messages.t("en", "common.you"), "You")
	assert_eq(Messages.t("en", "lobby.room", {"code": "ABCD"}), "Room ABCD")
	assert_eq(Messages.t("zz", "common.you"), "You")
	assert_eq(Messages.t("en", "no.such.key"), "no.such.key")
	assert_eq(Messages.t("zz", "no.such.key"), "no.such.key")

func test_join_localized_list_matches_the_english_convention() -> void:
	assert_eq(Messages.join_localized_list([]), "")
	assert_eq(Messages.join_localized_list(["Alice"]), "Alice")
	assert_eq(Messages.join_localized_list(["Alice", "Bob"]), "Alice and Bob")
	assert_eq(Messages.join_localized_list(["Alice", "Bob", "Carol"]), "Alice, Bob and Carol")

func test_every_error_code_in_the_dictionary_has_a_message() -> void:
	var fallback := Messages.t("en", "error.unknown")
	var checked := 0
	for key in Messages.EN:
		if not key.begins_with("error."):
			continue
		if key == "error.unknown":
			continue
		if key.begins_with("error.roomClosed."):
			var room_code: String = str(key).substr("error.roomClosed.".length())
			var line := Messages.t_code("en", room_code, {"name": "Alice"})
			assert_ne(line, fallback, "roomClosed code %s fell back" % room_code)
			assert_eq(line, Messages.interpolate(Messages.EN[key], {"name": "Alice"}))
			checked += 1
		else:
			var code: String = str(key).substr("error.".length())
			var line := Messages.t_code("en", code, {"type": "bogus"})
			assert_ne(line, fallback, "error code %s fell back" % code)
			assert_eq(line, Messages.interpolate(Messages.EN[key], {"type": "bogus"}))
			checked += 1
	assert_true(checked > 30, "expected the full error-code table, checked %d" % checked)

func test_room_closed_codes_and_unknown_codes_resolve() -> void:
	assert_eq(Messages.t_code("en", "player_left", {"name": "Alice"}), "Alice left the game — match over")
	assert_eq(Messages.t_code("en", "no_show", {"name": "Bob"}), "Bob didn't return — the match is over")
	# A caller that already prefixed the code also resolves.
	assert_eq(Messages.t_code("en", "roomClosed.player_left", {"name": "Alice"}), "Alice left the game — match over")
	assert_eq(Messages.t_code("en", "no_such_code_xyz"), "Something went wrong.")

func test_every_error_and_room_closed_code_in_the_fixtures_resolves() -> void:
	var fixture := Fixtures.load_fixture("errors-and-close.json")
	var fallback := Messages.t("en", "error.unknown")
	var seen: Dictionary = {}
	for label in fixture["clients"]:
		for raw in fixture["clients"][label]:
			if raw["type"] != "error" and raw["type"] != "roomClosed":
				continue
			var code: String = raw["code"]
			var params: Dictionary = raw.get("params", {})
			var line := Messages.t_code("en", code, params)
			assert_ne(line, fallback, "%s code %s fell back" % [raw["type"], code])
			assert_false(line.contains("{"), "%s code %s left a placeholder: %s" % [raw["type"], code, line])
			seen[code] = true
	assert_true(seen.has("room_not_found"))
	assert_true(seen.has("player_left"))
