extends "res://tests/test_case.gd"

## Ticket 13 (ADR-0016): the card-moment animation grammar — Action C hub
## sentence facts (pure), Guard A outcome/captions, Baron B public-only
## verdict captions, Elimination B overlay, Draw A rank resolution and the
## Godot-only message extras.

const View = preload("res://game/view.gd")
const Moments = preload("res://game/moments.gd")
const Durations = preload("res://game/moment_durations.gd")
const Messages = preload("res://game/messages.gd")
const Helpers = preload("res://tests/view_helpers.gd")

func _entry(id: int, kind: String, params: Dictionary = {}) -> View.LogEntry:
	return View.LogEntry.new(id, kind, params)

func _moment(kind: String, entries: Array) -> Moments.Moment:
	return Moments.Moment.new(kind, entries)

func _view() -> View.ViewState:
	var d := Helpers.base_view_dict("A", "B")
	d["capacity"] = 3
	d["players"].append({
		"id": "C", "name": "Carol", "robot": false, "tokens": 0,
		"out": false, "protected": false, "discardPile": [], "handCount": 1,
	})
	d["roster"]["C"] = "Carol"
	return View.view_from_dict(d)

func _ctx(moment: Moments.Moment, self_id: String = "C", locale: String = "en", targets_over: Dictionary = {}) -> Dictionary:
	var targets := {
		"seat_positions": {"A": Vector2(340, 250), "B": Vector2(1580, 250), "C": Vector2(960, 190)},
		"pile_positions": {"A": Vector2(472, 250), "B": Vector2(1712, 250), "C": Vector2(1092, 190)},
		"deck_position": Vector2(960, 486),
		"center": Vector2(960, 486),
		"own_position": Vector2(140, 958),
		"hand_positions": {"A": Vector2(864, 884), "B": Vector2(1448, 222), "C": Vector2(1124, 888)},
	}
	for key in targets_over:
		targets[key] = targets_over[key]
	return {
		"moment": moment,
		"entry_ids": moment.entry_ids,
		"entries": moment.entries,
		"view": _view(),
		"seats": {},
		"targets": targets,
		"reduced_motion": true,
		"self_id": self_id,
		"roster": {"A": "Alice", "B": "Bob", "C": "Carol"},
		"locale": locale,
	}

## Instantiate a piece scene and play a moment in reduced-motion (instant)
## mode so pure helpers can be exercised headless.
func _played(piece: String, entries: Array, self_id: String = "C", locale: String = "en") -> Node:
	var moment := _moment(piece, entries)
	var scene_path: String = Durations.scene_path_for_piece(piece)
	var node = load(scene_path).instantiate()
	node.play(_ctx(moment, self_id, locale))
	return node

func _play_entries(actor: String = "A") -> Array:
	return [
		_entry(1, "play", {"playerId": actor, "rank": 1}),
		_entry(2, "choice", {"playerId": actor}),
		_entry(3, "guard", {"playerId": actor, "targetId": "B", "rank": 4}),
	]

## --- Action C: hub sentence parts for every card action --------------------

func test_hub_sentence_parts_for_every_card_action() -> void:
	# Guard (targeting): actor -> target with the played card.
	var guard_entries := _play_entries("A") + [
		_entry(4, "reveal", {"playerId": "B", "rank": 4}),
		_entry(5, "eliminate", {"playerId": "B", "reason": "guard"}),
	]
	var guard = _played("guard", guard_entries, "C")
	var parts: Dictionary = guard.action_sentence_parts()
	assert_eq(parts["left"], "Alice")
	assert_eq(parts["right"], "Bob")
	assert_eq(parts["arrow"], true)
	assert_eq(parts["card_name"], "Guard")
	assert_true(guard.action_info().has_action)
	assert_eq(guard.action_info().right_kind, "target")
	guard.free()
	# Viewer is the actor: "You" instead of the name; zh uses 你.
	var guard_self = _played("guard", guard_entries, "A")
	assert_eq(guard_self.action_sentence_parts()["left"], "You")
	assert_eq(guard_self.action_sentence_parts()["right"], "Bob")
	guard_self.free()
	var guard_zh = _played("guard", guard_entries, "A", "zh")
	assert_eq(guard_zh.action_sentence_parts()["left"], "你", "zh self actor")
	assert_eq(guard_zh.action_sentence_parts()["card_name"], "守卫")
	guard_zh.free()

	# Peek: target is the peeked player.
	var peek = _played("peek", [
		_entry(1, "play", {"playerId": "A", "rank": 2}),
		_entry(2, "peek", {"playerId": "A", "targetId": "B"}),
		_entry(3, "peek", {"playerId": "A", "targetId": "B", "rank": 4}),
	], "C")
	assert_eq(peek.action_sentence_parts()["right"], "Bob")
	assert_eq(peek.action_sentence_parts()["card_name"], "Priest")
	peek.free()

	# Baron: announces actor -> target.
	var baron = _played("baron", [
		_entry(1, "play", {"playerId": "A", "rank": 3}),
		_entry(2, "baron", {"playerId": "A", "targetId": "B"}),
		_entry(3, "reveal", {"playerId": "B", "rank": 4}),
		_entry(4, "eliminate", {"playerId": "B", "reason": "baron"}),
	], "C")
	assert_eq(baron.action_sentence_parts()["right"], "Bob")
	assert_eq(baron.action_sentence_parts()["card_name"], "Baron")
	baron.free()

	# Prince: target is the prince'd player.
	var prince = _played("prince", [
		_entry(1, "play", {"playerId": "A", "rank": 5}),
		_entry(2, "prince", {"playerId": "A", "targetId": "B"}),
		_entry(3, "discard", {"playerId": "B", "rank": 4, "reason": "prince"}),
	], "C")
	assert_eq(prince.action_sentence_parts()["right"], "Bob")
	assert_eq(prince.action_sentence_parts()["card_name"], "Prince")
	prince.free()

	# King: target is the traded player.
	var king = _played("king", [
		_entry(1, "play", {"playerId": "A", "rank": 6}),
		_entry(2, "king", {"playerId": "A", "targetId": "B"}),
	], "C")
	assert_eq(king.action_sentence_parts()["right"], "Bob")
	assert_eq(king.action_sentence_parts()["card_name"], "King")
	king.free()

	# Handmaid: self card -> "herself" / 自己, no arrow.
	var handmaid = _played("play", [_entry(1, "play", {"playerId": "A", "rank": 4})], "C")
	assert_eq(handmaid.action_sentence_parts()["right"], "herself")
	assert_eq(handmaid.action_sentence_parts()["arrow"], false)
	handmaid.free()
	var handmaid_zh = _played("play", [_entry(1, "play", {"playerId": "A", "rank": 4})], "C", "zh")
	assert_eq(handmaid_zh.action_sentence_parts()["right"], "自己")
	handmaid_zh.free()

	# Princess: "out" / 出局.
	var princess = _played("play", [_entry(1, "play", {"playerId": "A", "rank": 8})], "C")
	assert_eq(princess.action_sentence_parts()["right"], "out")
	princess.free()
	var princess_zh = _played("play", [_entry(1, "play", {"playerId": "A", "rank": 8})], "C", "zh")
	assert_eq(princess_zh.action_sentence_parts()["right"], "出局")
	princess_zh.free()

	# Forced Countess discard: "forced" / 被迫弃牌.
	var countess = _played("discard", [_entry(1, "discard", {"playerId": "A", "rank": 7, "reason": "countess"})], "C")
	assert_eq(countess.action_sentence_parts()["right"], "forced")
	assert_eq(countess.action_sentence_parts()["card_name"], "Countess")
	countess.free()
	var countess_zh = _played("discard", [_entry(1, "discard", {"playerId": "A", "rank": 7, "reason": "countess"})], "C", "zh")
	assert_eq(countess_zh.action_sentence_parts()["right"], "被迫弃牌")
	countess_zh.free()

	# Fizzled targeting play: "no target".
	var fizzle = _played("play", [
		_entry(1, "play", {"playerId": "A", "rank": 1}),
		_entry(2, "fizzle", {"playerId": "A", "rank": 1}),
	], "C")
	assert_eq(fizzle.action_sentence_parts()["right"], "no target")
	assert_eq(fizzle.action_sentence_parts()["arrow"], false)
	fizzle.free()

	# A legal Countess is a self play — "herself" like the other self cards.
	var plain_countess = _played("play", [_entry(1, "play", {"playerId": "A", "rank": 7})], "C")
	assert_eq(plain_countess.action_sentence_parts()["right"], "herself")
	plain_countess.free()

	# Non-action pieces have no sentence.
	var draw = _played("draw", [_entry(1, "draw", {"playerId": "A", "shrunk": true})], "A")
	assert_false(draw.action_info().has_action)
	draw.free()

## --- Guard A ---------------------------------------------------------------

func test_guard_outcome_and_captions_for_actor_target_and_bystander() -> void:
	var hit_entries := _play_entries("A") + [
		_entry(4, "reveal", {"playerId": "B", "rank": 4}),
		_entry(5, "eliminate", {"playerId": "B", "reason": "guard"}),
	]
	var bystander = _played("guard", hit_entries, "C")
	var out: Dictionary = bystander.guard_outcome()
	assert_eq(out["hit"], true)
	assert_eq(out["actor_id"], "A")
	assert_eq(out["target_id"], "B")
	assert_eq(out["named_rank"], 4)
	assert_eq(out["actual_rank"], 4)
	assert_eq(bystander.guard_accuse_caption(), "Alice accuses Bob of the Handmaid?")
	assert_eq(bystander.guard_verdict_caption(), "Hit! Bob had the Handmaid")
	bystander.free()
	var actor = _played("guard", hit_entries, "A")
	assert_eq(actor.guard_accuse_caption(), "You accuse Bob of the Handmaid?")
	assert_eq(actor.guard_verdict_caption(), "Hit! Bob had the Handmaid")
	actor.free()
	var target = _played("guard", hit_entries, "B")
	assert_contains(target.guard_accuse_caption(), "accuses You")
	target.free()
	var zh = _played("guard", hit_entries, "C", "zh")
	assert_eq(zh.guard_verdict_caption(), "命中！Bob 持有侍女")
	zh.free()

	# Miss: nothing is revealed — the named card is the one that missed.
	var miss_entries := [
		_entry(1, "play", {"playerId": "A", "rank": 1}),
		_entry(2, "choice", {"playerId": "A"}),
		_entry(3, "guard", {"playerId": "A", "targetId": "B", "rank": 6}),
		_entry(4, "miss", {"playerId": "A", "targetId": "B", "rank": 6, "played": 1}),
	]
	var miss = _played("guard", miss_entries, "C")
	var miss_out: Dictionary = miss.guard_outcome()
	assert_eq(miss_out["hit"], false)
	assert_eq(miss_out["named_rank"], 6)
	assert_eq(miss_out["actual_rank"], 0)
	assert_eq(miss.guard_verdict_caption(), "No — Bob didn't have the King")
	miss.free()

## --- Baron B ---------------------------------------------------------------

func test_baron_outcome_privacy_and_verdict_captions() -> void:
	var target_loses := [
		_entry(1, "play", {"playerId": "A", "rank": 3}),
		_entry(2, "baron", {"playerId": "A", "targetId": "B"}),
		_entry(3, "reveal", {"playerId": "B", "rank": 4}),
		_entry(4, "eliminate", {"playerId": "B", "reason": "baron"}),
	]
	var bystander = _played("baron", target_loses, "C")
	var out: Dictionary = bystander.baron_outcome()
	assert_eq(out["kind"], "win")
	assert_eq(out["loser_id"], "B")
	assert_eq(out["winner_id"], "A")
	assert_eq(out["revealed_rank"], 4, "only the loser's card is public")
	assert_eq(bystander.baron_verdict_caption(), "Bob's Handmaid loses to Alice — Bob is out.")
	bystander.free()
	var actor = _played("baron", target_loses, "A")
	assert_eq(actor.baron_verdict_caption(), "Bob's Handmaid loses to you — Bob is out.")
	actor.free()
	var victim = _played("baron", target_loses, "B")
	assert_eq(victim.baron_verdict_caption(), "Your Handmaid loses to Alice — you are out.")
	victim.free()

	var backfire := [
		_entry(1, "play", {"playerId": "A", "rank": 3}),
		_entry(2, "baron", {"playerId": "A", "targetId": "B"}),
		_entry(3, "reveal", {"playerId": "A", "rank": 6}),
		_entry(4, "eliminate", {"playerId": "A", "reason": "baron"}),
	]
	var back_out_actor = _played("baron", backfire, "A")
	var back_out: Dictionary = back_out_actor.baron_outcome()
	assert_eq(back_out["kind"], "backfire")
	assert_eq(back_out["loser_id"], "A")
	assert_eq(back_out["winner_id"], "B")
	assert_eq(back_out["revealed_rank"], 6)
	assert_eq(back_out_actor.baron_verdict_caption(), "Your King loses to Bob — you are out.")
	back_out_actor.free()
	var back_actor_side = _played("baron", backfire, "B")
	assert_eq(back_actor_side.baron_verdict_caption(), "Alice's King loses to you — Alice is out.")
	back_actor_side.free()
	var back_bystander = _played("baron", backfire, "C")
	assert_eq(back_bystander.baron_verdict_caption(), "Alice's King loses to Bob — Alice is out.")
	back_bystander.free()

	var tie := [
		_entry(1, "play", {"playerId": "A", "rank": 3}),
		_entry(2, "baron", {"playerId": "A", "targetId": "B"}),
		_entry(3, "tie", {"playerId": "A", "targetId": "B", "rank": 3}),
	]
	var tied = _played("baron", tie, "C")
	var tie_out: Dictionary = tied.baron_outcome()
	assert_eq(tie_out["kind"], "tie")
	assert_eq(tie_out["winner_id"], "")
	assert_eq(tie_out["revealed_rank"], 0, "a tie reveals nothing")
	assert_eq(tied.baron_verdict_caption(), "Tie — neither card is revealed.")
	tied.free()
	var tied_zh = _played("baron", tie, "C", "zh")
	assert_eq(tied_zh.baron_verdict_caption(), "平局——双方手牌均不公开。")
	tied_zh.free()

## --- Elimination B ---------------------------------------------------------

func test_elimination_caption_and_candle_dies_overlay() -> void:
	var entries := [_entry(1, "eliminate", {"playerId": "B", "reason": "guard"})]
	var bystander = _played("eliminate", entries, "C")
	assert_eq(bystander.eliminate_caption(), "Bob is out")
	var overlay = bystander._ensure_out_overlay("B")
	assert_true(overlay != null, "candle-dies overlay created")
	assert_eq(overlay.position, Vector2(1580, 250), "overlays the eliminated opponent seat")
	assert_eq(overlay.radius, 46.0)
	assert_eq(overlay.letter, "B")
	assert_eq(overlay.name_size, 30)
	assert_eq(overlay.seal_text, "OUT")
	assert_eq(overlay.seal_offset, Vector2(0, 164))
	bystander.free()

	var self_el = _played("eliminate", entries, "B")
	assert_eq(self_el.eliminate_caption(), "You are out of the round.")
	var own_overlay = self_el._ensure_out_overlay("B")
	assert_eq(own_overlay.position, Vector2(140, 958), "overlays the own dock medallion")
	assert_eq(own_overlay.radius, 34.0)
	assert_eq(own_overlay.name_offset, Vector2(0, 58), "own name sits above the dock tokens")
	assert_eq(own_overlay.seal_offset, Vector2(0, -96), "own seal sits above the medallion")
	self_el.free()

	var zh = _played("eliminate", entries, "B", "zh")
	assert_eq(zh.eliminate_caption(), "你出局了。")
	assert_eq(zh._ensure_out_overlay("B").seal_text, "出局")
	zh.free()

	var fold = _played("eliminate", [_entry(1, "eliminate", {"playerId": "B", "reason": "fold"})], "C")
	assert_contains(fold.eliminate_caption(), "folded")
	fold.free()

## --- Draw A / Prince / messages -------------------------------------------

func test_draw_rank_resolves_wire_name_in_both_locales() -> void:
	var en = _played("draw", [_entry(1, "draw", {"playerId": "A", "shrunk": true, "name": "Countess"})], "C", "en")
	assert_eq(en.draw_rank(), 7)
	en.free()
	var zh = _played("draw", [_entry(1, "draw", {"playerId": "A", "shrunk": true, "name": "Countess"})], "C", "zh")
	assert_eq(zh.draw_rank(), 7, "wire draw names are English even in zh")
	zh.free()
	var missing = _played("draw", [_entry(1, "draw", {"playerId": "B", "shrunk": true})], "A", "en")
	assert_eq(missing.draw_rank(), 0, "other viewers never learn the drawn rank")
	missing.free()

func test_prince_princess_elimination_entry_is_recognised() -> void:
	var entries := [
		_entry(1, "play", {"playerId": "A", "rank": 5}),
		_entry(2, "prince", {"playerId": "A", "targetId": "B"}),
		_entry(3, "discard", {"playerId": "B", "rank": 8, "reason": "prince"}),
		_entry(4, "eliminate", {"playerId": "B", "reason": "princess"}),
	]
	var node = _played("prince", entries, "C")
	assert_eq(node.eliminate_caption(), "Bob is out")
	assert_eq(node.action_sentence_parts()["right"], "Bob", "Action C still announces the Prince")
	node.free()

func test_godot_extra_messages_cover_both_locales() -> void:
	assert_eq(Messages.EN_EXTRA.size(), Messages.ZH_EXTRA.size(), "zh covers every en extra")
	for key in Messages.EN_EXTRA:
		assert_true(Messages.ZH_EXTRA.has(key), "zh extra missing key %s" % key)
		assert_true(str(Messages.EN_EXTRA[key]) != "", "empty en extra %s" % key)
		assert_true(str(Messages.ZH_EXTRA[key]) != "", "empty zh extra %s" % key)
		if str(key).begins_with("anim."):
			assert_eq(
				_placeholders(str(Messages.EN_EXTRA[key])),
				_placeholders(str(Messages.ZH_EXTRA[key])),
				"placeholder mismatch for %s" % key,
			)
	assert_eq(Messages.t("en", "anim.action.herself"), "herself")
	assert_eq(Messages.t("zh", "anim.action.forced"), "被迫弃牌")
	assert_eq(
		Messages.t("en", "anim.baron.loses.self", {"target": "Bob", "card": "Handmaid"}),
		"Bob's Handmaid loses to you — Bob is out.",
	)
	assert_eq(
		Messages.t("zh", "anim.baron.backfire.self", {"card": "国王", "target": "Bob"}),
		"你的国王不敌 Bob——你出局。",
	)
	assert_eq(Messages.t("en", "anim.baron.tied"), "Tie — neither card is revealed.")
	assert_eq(Messages.t("zh", "anim.eliminate.out.self"), "你出局了。")

func _placeholders(template: String) -> Array:
	var out: Array = []
	var i := 0
	while i < template.length():
		if template[i] == "{":
			var end := template.find("}", i)
			if end > i:
				out.append(template.substr(i, end - i + 1))
				i = end + 1
				continue
		i += 1
	out.sort()
	return out
