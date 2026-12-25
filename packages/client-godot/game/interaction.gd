## Pure interaction state for the Game table (ticket 09, DESIGN G12).
##
## Owns the local pending choice — selected hand card, drag gesture, Guard's
## two-step target/rank choice — and turns input into at most one server
## intent (`playCard` or `choice`). No nodes or scenes: `screens/game.gd`
## renders it and sends whatever intent it returns; `tests/test_interaction.gd`
## drives it headlessly.
##
## Selection resets whenever the world changes under it (turn passes, pending
## choice opens, phase moves, or the hand reshapes) so a stale index can never
## highlight or play the wrong card.
extends RefCounted

const View = preload("res://game/view.gd")

var view: View.ViewState = null
var self_id: String = ""
var busy: bool = false

var selected_index: int = -1
var drag_active: bool = false
var drag_index: int = -1
var drag_start: Vector2 = Vector2.ZERO
var drag_position: Vector2 = Vector2.ZERO
var guard_target: String = ""

var _world_signature: String = ""

## Mirror the current view/seat/busy flag; reset local pending choices when the
## world changes under them.
func sync(p_view: View.ViewState, p_self_id: String, p_busy: bool = false) -> void:
	view = p_view
	self_id = p_self_id
	busy = p_busy
	var signature := _signature()
	if signature != _world_signature:
		_world_signature = signature
		selected_index = -1
		drag_active = false
		drag_index = -1
		guard_target = ""

func _signature() -> String:
	if view == null:
		return ""
	var hand_key := ""
	for card in view.hand:
		hand_key += "%d:%s," % [card.rank, card.name]
	var pending := ""
	if view.pending_choice != null:
		pending = "%s:%s:%s:%s" % [
			view.pending_choice.kind,
			view.pending_choice.player_id,
			",".join(PackedStringArray(view.pending_choice.targets)),
			",".join(PackedStringArray(_int_strings(view.pending_choice.named_options))),
		]
	return "%s|%s|%s|%s|%s" % [hand_key, view.current_turn, view.phase, pending, view.pending_choice == null]

func _int_strings(values: Array[int]) -> Array[String]:
	var out: Array[String] = []
	for value in values:
		out.append(str(value))
	return out

# ---------------------------------------------------------------------------
# Hand play: click-select + confirm, and drag-to-table
# ---------------------------------------------------------------------------

func can_play() -> bool:
	if view == null or busy:
		return false
	if view.phase != "round" or view.current_turn != self_id:
		return false
	if view.pending_choice != null:
		return false
	return view.hand.size() > 0

func is_playable() -> bool:
	return can_play()

## Click a hand card: first click selects/lifts it, a second click on the same
## selected card commits the play. Returns a playCard intent on commit, else null.
func click_card(index: int) -> Variant:
	if not can_play() or index < 0 or index >= view.hand.size():
		return null
	if selected_index == index:
		return _commit_play(index)
	selected_index = index
	return null

## Confirm the selected card (on-card Play chip or Enter). Returns exactly one
## playCard intent, or null when there is nothing playable selected.
func confirm() -> Variant:
	if not can_play():
		selected_index = -1
		return null
	if selected_index < 0 or selected_index >= view.hand.size():
		return null
	return _commit_play(selected_index)

## Cancel the pending selection / drag / Guard target (right-click or Escape).
func cancel() -> void:
	selected_index = -1
	drag_active = false
	drag_index = -1
	guard_target = ""

func _commit_play(index: int) -> Dictionary:
	selected_index = -1
	drag_active = false
	drag_index = -1
	return {"type": "playCard", "which": index}

func drag_start_card(index: int, position: Vector2) -> bool:
	if not can_play() or index < 0 or index >= view.hand.size():
		return false
	selected_index = index
	drag_index = index
	drag_active = true
	drag_start = position
	drag_position = position
	return true

func drag_move(position: Vector2) -> void:
	if drag_active:
		drag_position = position

## Release a drag: over the table commits one playCard; anywhere else cancels
## with no intent.
func drag_end(over_table: bool) -> Variant:
	if not drag_active:
		return null
	var index := drag_index
	drag_active = false
	drag_index = -1
	if over_table and can_play() and index >= 0 and index < view.hand.size():
		return _commit_play(index)
	selected_index = -1
	return null

# ---------------------------------------------------------------------------
# PendingChoice: tap-the-seat target + Guard rank chips
# ---------------------------------------------------------------------------

func my_pending() -> View.PendingChoice:
	if view == null or view.pending_choice == null:
		return null
	if view.pending_choice.player_id != self_id:
		return null
	return view.pending_choice

func is_my_choice() -> bool:
	return my_pending() != null

func is_target_selectable(player_id: String) -> bool:
	var pending := my_pending()
	if pending == null or busy:
		return false
	return pending.targets.has(player_id)

## Tap a lit seat: Guard records the target and waits for the rank chip; other
## kinds send the choice immediately. Non-targets / busy / others' choices are
## ignored (null) — illegal targets are never sent.
func select_target(player_id: String) -> Variant:
	var pending := my_pending()
	if pending == null or busy:
		return null
	if not pending.targets.has(player_id):
		return null
	if pending.kind == "guard":
		guard_target = player_id
		return null
	guard_target = ""
	return {
		"type": "choice",
		"choice": {"kind": pending.kind, "targetPlayerId": player_id},
	}

func guard_chips_visible() -> bool:
	var pending := my_pending()
	return pending != null and pending.kind == "guard" and guard_target != "" and not busy

func is_guard_rank_selectable(rank: int) -> bool:
	var pending := my_pending()
	if pending == null or pending.kind != "guard" or busy or guard_target == "":
		return false
	return pending.named_options.has(rank)

## Pick the Guard's named rank: sends one guard choice with the chosen target.
func select_guard_rank(rank: int) -> Variant:
	var pending := my_pending()
	if pending == null or busy or pending.kind != "guard":
		return null
	if guard_target == "" or not pending.named_options.has(rank):
		return null
	var target := guard_target
	guard_target = ""
	return {
		"type": "choice",
		"choice": {"kind": "guard", "targetPlayerId": target, "namedRank": rank},
	}
