extends "res://tests/test_case.gd"

## Ticket 04: the en message dictionary matches the TypeScript dictionary
## (exact strings), interpolation/fallbacks behave like the web client, and
## every protocol error/roomClosed code resolves to a message.

const Messages = preload("res://game/messages.gd")
const Cards = preload("res://game/cards.gd")
const View = preload("res://game/view.gd")
const LogFormat = preload("res://game/log_format.gd")
const Fixtures = preload("res://tests/fixture_helpers.gd")

## Every wire error code the server or engine can send (app.ts + engine.ts).
const PROTOCOL_ERROR_CODES := [
	# server app.ts
	"invalid_json", "unknown_packet", "already_in_room", "room_not_found",
	"not_in_room", "invalid_packet", "cannot_leave_room", "invalid_resume_packet",
	"no_seat_found", "empty_chat",
	# core engine.ts
	"room_missing", "room_already_exists", "invalid_room_code", "invalid_capacity",
	"invalid_player_name", "room_already_started", "room_full", "not_in_round",
	"pending_choice_open", "not_your_turn", "out_of_round", "invalid_hand_index",
	"no_card_at_index", "countess_forced", "no_pending_choice", "not_your_choice",
	"choice_mismatch", "illegal_target", "illegal_named_card", "no_round_to_start",
	"match_not_over", "no_round_in_progress", "fold_turn_owner_only",
	"player_not_in_round", "fold_last_player", "player_not_in_room",
	"room_needs_two",
]
const ROOM_CLOSED_CODES := ["player_left", "no_show"]

func test_en_messages_match_the_typescript_dictionary_fixture() -> void:
	var fixture := Fixtures.load_fixture("messages-en.json")
	assert_true(fixture.has("messages"), "messages-en.json is missing messages")
	var expected: Dictionary = fixture["messages"]
	assert_eq(JSON.stringify(Messages.EN), JSON.stringify(expected))
	assert_eq(Messages.MESSAGES["en"], Messages.EN)

func test_zh_messages_match_the_typescript_dictionary_fixture() -> void:
	var fixture := Fixtures.load_fixture("messages-zh.json")
	assert_true(fixture.has("messages"), "messages-zh.json is missing messages")
	var expected: Dictionary = fixture["messages"]
	assert_eq(JSON.stringify(Messages.ZH), JSON.stringify(expected))
	assert_eq(Messages.MESSAGES["zh"], Messages.ZH)
	assert_eq(Messages.EN.size(), Messages.ZH.size(), "zh covers every en key")

func test_zh_godot_extras_and_t_fallbacks_resolve() -> void:
	assert_eq(Messages.t("zh", "home.serverUrl"), "服务器地址")
	assert_eq(Messages.t("zh", "home.settings"), "设置")
	assert_eq(Messages.t("zh", "app.retry"), "重新连接")
	assert_eq(Messages.t("zh", "home.tagline"), "适合 2–4 人的风险、推理与运气游戏。")
	assert_eq(Messages.t("zh", "lobby.room", {"code": "ABCD"}), "房间 ABCD")
	assert_eq(Messages.t("zh", "error.room_full"), "房间已满。")
	assert_eq(Messages.t_code("zh", "room_full"), "房间已满。")
	assert_eq(Messages.t_code("zh", "player_left", {"name": "小明"}), "小明 离开了游戏——比赛结束")
	# zh falls back to en for keys missing in both tables, and Godot-only keys
	# never leak into the TS parity table.
	assert_eq(Messages.t("zh", "no.such.key"), "no.such.key")
	assert_eq(Messages.t("zz", "home.settings"), "Settings")
	assert_false(Messages.ZH.has("home.settings"), "Godot-only strings stay out of the TS parity table")
	assert_eq(Messages.join_localized_list(["甲", "乙", "丙"], "zh"), "甲、乙 和 丙")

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

func test_every_protocol_error_code_is_covered_by_the_message_table() -> void:
	var fallback := Messages.t("en", "error.unknown")
	for code in PROTOCOL_ERROR_CODES:
		var key := "error.%s" % code
		assert_true(Messages.EN.has(key), "missing message key for protocol error code %s" % code)
		var line := Messages.t_code("en", code, {"type": "bogus"})
		assert_ne(line, fallback, "protocol error code %s fell back" % code)
		assert_eq(line, Messages.interpolate(str(Messages.EN[key]), {"type": "bogus"}))
	for code in ROOM_CLOSED_CODES:
		var key := "error.roomClosed.%s" % code
		assert_true(Messages.EN.has(key), "missing message key for roomClosed code %s" % code)
		var line := Messages.t_code("en", code, {"name": "Alice"})
		assert_ne(line, fallback, "roomClosed code %s fell back" % code)
		assert_eq(line, Messages.interpolate(str(Messages.EN[key]), {"name": "Alice"}))

func test_room_closed_codes_and_unknown_codes_resolve() -> void:
	assert_eq(Messages.t_code("en", "player_left", {"name": "Alice"}), "Alice left the game — match over")
	assert_eq(Messages.t_code("en", "no_show", {"name": "Bob"}), "Bob didn't return — the match is over")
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

func test_godot_only_ui_strings_resolve_without_touching_ts_parity() -> void:
	assert_eq(Messages.t("en", "home.serverUrl"), "Server URL")
	assert_eq(Messages.t("en", "home.reducedMotion"), "Reduce motion")
	assert_eq(Messages.t("zz", "home.reducedMotion"), "Reduce motion")
	assert_eq(Messages.t("en", "app.retry"), "Reconnect")
	assert_eq(Messages.t("en", "home.music"), "Music")
	assert_eq(Messages.t("en", "home.soundEffects"), "Sound effects")
	assert_eq(Messages.t("zh", "home.music"), "音乐")
	assert_eq(Messages.t("zh", "home.soundEffects"), "音效")
	assert_eq(Messages.t("en", "home.narrationSpeed"), "Narration speed")
	assert_eq(Messages.t("en", "home.speedSlow"), "Slow")
	assert_eq(Messages.t("zh", "home.narrationSpeed"), "叙事速度")
	assert_eq(Messages.t("zh", "home.speedFast"), "快速")
	assert_false(Messages.EN.has("home.narrationSpeed"), "Godot-only strings stay out of the TS parity table")

func test_card_names_match_the_core_fixture() -> void:
	var fixture := Fixtures.load_fixture("messages-en.json")
	assert_true(fixture.has("cards"), "messages-en.json is missing cards")
	var expected: Dictionary = fixture["cards"]["en"]
	assert_eq(expected.size(), 8)
	for rank in range(1, 9):
		var card_name := Cards.card_name(rank, "en")
		assert_eq(card_name, expected[str(rank)])
		assert_eq(Cards.rank_by_name(card_name, "en"), rank)
	assert_eq(Cards.card_name(1, "zz"), "Guard") # unknown locale falls back to en
	assert_eq(Cards.card_name(99), "99")
	assert_eq(Cards.rank_by_name("Wizard"), 0)

func test_zh_card_names_match_the_fixture() -> void:
	var fixture := Fixtures.load_fixture("messages-zh.json")
	assert_true(fixture.has("cards"), "messages-zh.json is missing cards")
	var expected: Dictionary = fixture["cards"]["zh"]
	assert_eq(expected.size(), 8)
	for rank in range(1, 9):
		var card_name := Cards.card_name(rank, "zh")
		assert_eq(card_name, expected[str(rank)])
		assert_eq(Cards.rank_by_name(card_name, "zh"), rank)
	assert_eq(Cards.card_name(1, "zh"), "守卫")
	assert_eq(Cards.card_name(7, "zh"), "伯爵夫人")

func test_log_format_uses_the_zh_dictionary_and_card_names() -> void:
	var view := View.ViewState.new()
	view.roster = {"p0": "小明", "p1": "小雯"}
	var entry := View.LogEntry.new(1, "play", {"playerId": "p1", "rank": 4})
	var line := LogFormat.format_log_entry(view, entry, "zh", "p0")
	assert_eq(line, "小雯 打出了 侍女")
	var draw_entry := View.LogEntry.new(2, "draw", {"playerId": "p0", "name": "Guard"})
	assert_eq(LogFormat.format_log_entry(view, draw_entry, "zh", "p0"), "你抽到了守卫")
	var en_line := LogFormat.format_log_entry(view, entry, "en", "p0")
	assert_eq(en_line, "小雯 played Handmaid")
