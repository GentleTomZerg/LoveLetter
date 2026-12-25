## Game table (ticket 09): the fixed non-scrolling tabletop stage — opponents'
## seats around the top/sides, center table (deck stack + count, burned card,
## 2p face-up removals), own-seat dock with a fanned hand, tap-the-seat choice
## prompts, and Guard rank chips. Pure interaction state lives in
## `game/interaction.gd`; this screen renders it and sends at most one intent.
##
## Ticket 10 wires the live narration director, lagged view, chat/log, and
## round/match end panels on top of this screen.
extends Control

const View = preload("res://game/view.gd")
const Interaction = preload("res://game/interaction.gd")
const Messages = preload("res://game/messages.gd")
const Cards = preload("res://game/cards.gd")
const Palette = preload("res://theme/palette.gd")

const LOCALE := "en"
const CARD_BACK := "res://assets/cards/back-light.png"

var session = null
var interaction = Interaction.new()
var _initialized := false
var _seats_signature := ""
var _hand_signature := ""
var _choice_signature := ""
var _hand_slots: Array = []
var _opponent_panels: Dictionary = {}

var _room_label: Label
var _round_label: Label
var _deck_label: Label
var _leave_button: Button
var _table_ring: Control
var _center_table: PanelContainer
var _deck_stack: TextureRect
var _deck_count: Label
var _burned_card: TextureRect
var _face_up: HBoxContainer
var _choice_slot: PanelContainer
var _choice_hint: Label
var _guard_chips: HBoxContainer
var _own_dock: PanelContainer
var _own_header: HBoxContainer
var _own_name: Label
var _own_tokens: Label
var _own_badges: HBoxContainer
var _own_cards: HBoxContainer
var _own_hand_info: HBoxContainer
var _turn_banner: Label
var _hand_fan: Control
var _empty_hand: Label

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_room_label = %RoomLabel
	_round_label = %RoundLabel
	_deck_label = %DeckLabel
	_leave_button = %LeaveButton
	_table_ring = %TableRing
	_center_table = %CenterTable
	_deck_stack = %DeckStack
	_deck_count = %DeckCount
	_burned_card = %BurnedCard
	_face_up = %FaceUpRemoved
	_choice_slot = %ChoiceSlot
	_choice_hint = %ChoiceHint
	_guard_chips = %GuardChips
	_own_dock = %OwnDock
	_own_header = %OwnHeader
	_own_name = %OwnName
	_own_tokens = %OwnTokens
	_own_badges = %OwnBadges
	_own_cards = %OwnCards
	_own_hand_info = %OwnHandInfo
	_turn_banner = %TurnBanner
	_hand_fan = %HandFan
	_empty_hand = %EmptyHand
	_leave_button.pressed.connect(_on_leave_pressed)
	_own_dock.gui_input.connect(_on_seat_gui_input.bind("__self__"))
	_own_dock.mouse_filter = Control.MOUSE_FILTER_STOP
	_center_table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_fan.resized.connect(_layout_hand)
	_set_static_texts()
	if session != null:
		_refresh()

func bind(p_session) -> void:
	_ensure_initialized()
	if session != null and session.changed.is_connected(_refresh):
		session.changed.disconnect(_refresh)
	session = p_session
	if session == null:
		return
	session.changed.connect(_refresh)
	_refresh()

func _set_static_texts() -> void:
	_leave_button.text = Messages.t(LOCALE, "game.leaveGame")
	_turn_banner.text = Messages.t(LOCALE, "game.turnBanner")
	_empty_hand.text = Messages.t(LOCALE, "game.emptyHand")
	_deck_stack.tooltip_text = Messages.t(LOCALE, "game.deck", {"count": 0})
	_burned_card.tooltip_text = Messages.t(LOCALE, "game.burned")

func _current_view():
	if session == null:
		return null
	return session.view

func _self_id() -> String:
	return session.self_id if session != null else ""

# ---------------------------------------------------------------------------
# Rendering
# ---------------------------------------------------------------------------

func _refresh() -> void:
	if session == null:
		return
	var view = _current_view()
	if view == null:
		return
	interaction.sync(view, _self_id(), false)
	_refresh_top(view)
	_refresh_center(view)
	_refresh_seats(view)
	_refresh_choice(view)
	_refresh_hand(view)

func _refresh_top(view: View.ViewState) -> void:
	_room_label.text = Messages.t(LOCALE, "game.room", {"code": view.room_code})
	_round_label.text = Messages.t(LOCALE, "game.round", {"number": view.round_number})
	_deck_label.text = Messages.t(LOCALE, "game.deck", {"count": view.deck_count})

func _refresh_center(view: View.ViewState) -> void:
	_deck_count.text = str(view.deck_count)
	_deck_stack.tooltip_text = Messages.t(LOCALE, "game.deck", {"count": view.deck_count})
	_burned_card.visible = view.burned_count > 0 and view.phase == "round"
	_burned_card.tooltip_text = Messages.t(LOCALE, "game.burned")
	for child in _face_up.get_children():
		_face_up.remove_child(child)
		child.queue_free()
	for card in view.face_up_removed:
		var thumb := _card_texture(card.rank)
		thumb.custom_minimum_size = Vector2(90, 129)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.tooltip_text = Messages.t(LOCALE, "game.faceUp")
		_face_up.add_child(thumb)

func _refresh_seats(view: View.ViewState) -> void:
	var away: Array = session.away if session != null else []
	var signature := "%s|%s|%s|%s|%s|%s|%s" % [
		_self_id(),
		view.current_turn,
		view.phase,
		interaction.guard_target,
		interaction.is_my_choice(),
		view.pending_choice != null,
		",".join(PackedStringArray(away)),
	]
	for player in view.players:
		signature += "|%s:%s:%s:%s:%s:%s:%s" % [
			player.id, player.name, player.robot, player.tokens, player.out,
			player.is_protected, player.hand_count,
		]
		for card in player.discard_pile:
			signature += ",%d" % card.rank
	if signature == _seats_signature:
		_update_seat_visuals(view)
		return
	_seats_signature = signature
	for child in _table_ring.get_children():
		if child.name.begins_with("Seat_"):
			_table_ring.remove_child(child)
			child.queue_free()
	_opponent_panels.clear()
	var others: Array = []
	for player in view.players:
		if player.id != _self_id():
			others.append(player)
	var positions := _ring_positions(others.size())
	for i in others.size():
		var player: View.PlayerView = others[i]
		var panel := _make_seat(player, view, away, false)
		panel.name = "Seat_%s" % player.id
		_table_ring.add_child(panel)
		_position_seat(panel, positions[i])
		_opponent_panels[player.id] = panel
	_update_seat_visuals(view)
	_refresh_own_seat(view, away)

func _ring_positions(count: int) -> Array:
	match count:
		1:
			return ["top"]
		2:
			return ["tl", "tr"]
		3:
			return ["tl", "top", "tr"]
		_:
			return ["tl", "top", "tr"]

func _position_seat(panel: Control, position: String) -> void:
	panel.anchor_top = 0.0
	panel.anchor_bottom = 0.0
	panel.offset_top = 20.0
	panel.offset_bottom = 250.0
	match position:
		"tl":
			panel.anchor_left = 0.02
			panel.anchor_right = 0.02
			panel.offset_left = 0.0
			panel.offset_right = 460.0
		"top":
			panel.anchor_left = 0.5
			panel.anchor_right = 0.5
			panel.offset_left = -230.0
			panel.offset_right = 230.0
		"tr":
			panel.anchor_left = 0.98
			panel.anchor_right = 0.98
			panel.offset_left = -460.0
			panel.offset_right = 0.0

func _make_seat(player: View.PlayerView, view: View.ViewState, away: Array, is_self: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 220)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.gui_input.connect(_on_seat_gui_input.bind(player.id))
	panel.set_meta("player_id", player.id)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vbox.add_child(head)
	var name_label := Label.new()
	name_label.name = "Name"
	name_label.text = player.name
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	head.add_child(name_label)
	var tokens := Label.new()
	tokens.name = "Tokens"
	tokens.text = "♥ %d / %d" % [player.tokens, view.token_target]
	tokens.tooltip_text = Messages.t(LOCALE, "table.tokensTitle")
	head.add_child(tokens)
	var badges := HBoxContainer.new()
	badges.name = "Badges"
	badges.add_theme_constant_override("separation", 6)
	vbox.add_child(badges)
	if player.robot:
		badges.add_child(_badge(Messages.t(LOCALE, "table.robot")))
	if view.current_turn == player.id and view.phase == "round":
		badges.add_child(_badge(Messages.t(LOCALE, "table.turn")))
	if player.is_protected:
		badges.add_child(_badge(Messages.t(LOCALE, "table.protected")))
	if player.out:
		badges.add_child(_badge(Messages.t(LOCALE, "table.out")))
	if away.has(player.id):
		badges.add_child(_badge(Messages.t(LOCALE, "table.reconnecting")))
	var cards := HBoxContainer.new()
	cards.name = "Cards"
	cards.add_theme_constant_override("separation", 8)
	vbox.add_child(cards)
	var pile := HBoxContainer.new()
	pile.name = "Pile"
	pile.add_theme_constant_override("separation", 3)
	pile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pile.tooltip_text = Messages.t(LOCALE, "table.discards", {"count": player.discard_pile.size()})
	cards.add_child(pile)
	for card in player.discard_pile:
		var thumb := _card_texture(card.rank)
		thumb.custom_minimum_size = Vector2(44, 63)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pile.add_child(thumb)
	var hand_info := HBoxContainer.new()
	hand_info.name = "HandInfo"
	hand_info.add_theme_constant_override("separation", 4)
	hand_info.tooltip_text = Messages.t(LOCALE, "table.handTitle", {"count": player.hand_count})
	cards.add_child(hand_info)
	var backs := HBoxContainer.new()
	backs.add_theme_constant_override("separation", -8)
	hand_info.add_child(backs)
	for i in player.hand_count:
		var back := TextureRect.new()
		back.texture = load(CARD_BACK)
		back.custom_minimum_size = Vector2(32, 46)
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		backs.add_child(back)
	var count := Label.new()
	count.name = "HandCount"
	count.text = str(player.hand_count)
	hand_info.add_child(count)
	return panel

func _refresh_own_seat(view: View.ViewState, away: Array) -> void:
	var me: View.PlayerView = null
	for player in view.players:
		if player.id == _self_id():
			me = player
			break
	_own_name.text = Messages.t(LOCALE, "common.you")
	for child in _own_badges.get_children():
		_own_badges.remove_child(child)
		child.queue_free()
	if me == null:
		_own_tokens.text = "♥ 0 / %d" % view.token_target
		_own_cards.visible = false
		return
	_own_tokens.text = "♥ %d / %d" % [me.tokens, view.token_target]
	_own_tokens.tooltip_text = Messages.t(LOCALE, "table.tokensTitle")
	if view.current_turn == me.id and view.phase == "round":
		_own_badges.add_child(_badge(Messages.t(LOCALE, "table.turn")))
	if me.is_protected:
		_own_badges.add_child(_badge(Messages.t(LOCALE, "table.protected")))
	if me.out:
		_own_badges.add_child(_badge(Messages.t(LOCALE, "table.out")))
	if away.has(me.id):
		_own_badges.add_child(_badge(Messages.t(LOCALE, "table.reconnecting")))
	for child in _own_cards.get_children():
		_own_cards.remove_child(child)
		child.queue_free()
	for card in me.discard_pile:
		var thumb := _card_texture(card.rank)
		thumb.custom_minimum_size = Vector2(48, 69)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_own_cards.add_child(thumb)
	_own_cards.visible = not me.discard_pile.is_empty()
	for child in _own_hand_info.get_children():
		_own_hand_info.remove_child(child)
		child.queue_free()
	var backs := HBoxContainer.new()
	backs.add_theme_constant_override("separation", -8)
	_own_hand_info.add_child(backs)
	for i in me.hand_count:
		var back := TextureRect.new()
		back.texture = load(CARD_BACK)
		back.custom_minimum_size = Vector2(34, 49)
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		backs.add_child(back)
	var count := Label.new()
	count.text = str(me.hand_count)
	count.tooltip_text = Messages.t(LOCALE, "table.handTitle", {"count": me.hand_count})
	_own_hand_info.add_child(count)

func _update_seat_visuals(view: View.ViewState) -> void:
	var pending: View.PendingChoice = interaction.my_pending()
	var choosing: bool = pending != null and not interaction.busy
	for player in view.players:
		var panel: PanelContainer = null
		if player.id == _self_id():
			panel = _own_dock
		else:
			panel = _opponent_panels.get(player.id)
		if panel == null:
			continue
		var selectable: bool = choosing and pending.targets.has(player.id)
		var dimmed: bool = choosing and not pending.targets.has(player.id)
		var chosen: bool = interaction.guard_target == player.id
		var is_turn: bool = view.current_turn == player.id and view.phase == "round"
		_apply_seat_style(panel, player, selectable, chosen, is_turn)
		panel.modulate = Color(1, 1, 1, 0.5 if dimmed else 1.0)
	# Own turn banner
	_turn_banner.visible = (
		view.phase == "round"
		and view.current_turn == _self_id()
		and view.pending_choice == null
		and not interaction.busy
	)

func _apply_seat_style(panel: PanelContainer, player: View.PlayerView, selectable: bool, chosen: bool, is_turn: bool) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.OXBLOOD if player.id == _self_id() else Palette.WALNUT
	if player.out:
		box.bg_color = box.bg_color.darkened(0.35)
	box.border_color = Palette.GOLD
	if chosen:
		box.border_color = Palette.WAX_SEAL
	elif selectable:
		box.border_color = Palette.GOLD.lightened(0.35)
	elif is_turn:
		box.border_color = Palette.PARCHMENT
	var width := 6 if chosen or selectable else (4 if is_turn else 2)
	box.border_width_left = width
	box.border_width_top = width
	box.border_width_right = width
	box.border_width_bottom = width
	box.corner_radius_top_left = 10
	box.corner_radius_top_right = 10
	box.corner_radius_bottom_left = 10
	box.corner_radius_bottom_right = 10
	box.content_margin_left = 12
	box.content_margin_top = 10
	box.content_margin_right = 12
	box.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", box)

func _badge(text: String) -> PanelContainer:
	var badge := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.WAX_SEAL
	box.border_color = Palette.GOLD
	box.border_width_left = 1
	box.border_width_top = 1
	box.border_width_right = 1
	box.border_width_bottom = 1
	box.corner_radius_top_left = 6
	box.corner_radius_top_right = 6
	box.corner_radius_bottom_left = 6
	box.corner_radius_bottom_right = 6
	box.content_margin_left = 6
	box.content_margin_right = 6
	badge.add_theme_stylebox_override("panel", box)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	badge.add_child(label)
	return badge

func _refresh_choice(view: View.ViewState) -> void:
	var pending: View.PendingChoice = view.pending_choice
	_choice_slot.visible = pending != null
	if pending == null:
		_choice_hint.text = ""
		_clear_guard_chips()
		return
	if pending.player_id != _self_id():
		var chooser := Messages.t(LOCALE, "choice.someone")
		for player in view.players:
			if player.id == pending.player_id:
				chooser = player.name
				break
		_choice_hint.text = Messages.t(LOCALE, "choice.choosing", {"name": chooser})
		_clear_guard_chips()
		return
	match pending.kind:
		"guard":
			if interaction.guard_target == "":
				_choice_hint.text = Messages.t(LOCALE, "choice.guard")
				_clear_guard_chips()
			else:
				_choice_hint.text = Messages.t(LOCALE, "choice.guardRank")
				_show_guard_chips(pending)
		"priest":
			_choice_hint.text = Messages.t(LOCALE, "choice.priest")
			_clear_guard_chips()
		"baron":
			_choice_hint.text = Messages.t(LOCALE, "choice.baron")
			_clear_guard_chips()
		"prince":
			_choice_hint.text = Messages.t(LOCALE, "choice.prince")
			_clear_guard_chips()
		"king":
			_choice_hint.text = Messages.t(LOCALE, "choice.king")
			_clear_guard_chips()

func _clear_guard_chips() -> void:
	_choice_signature = ""
	for child in _guard_chips.get_children():
		_guard_chips.remove_child(child)
		child.queue_free()
	_guard_chips.visible = false

func _show_guard_chips(pending: View.PendingChoice) -> void:
	var signature := "%s|%s" % [interaction.guard_target, str(pending.named_options)]
	if signature != _choice_signature:
		_choice_signature = signature
		for child in _guard_chips.get_children():
			_guard_chips.remove_child(child)
			child.queue_free()
		for rank in pending.named_options:
			var chip := Button.new()
			chip.text = Cards.card_name(rank, LOCALE)
			chip.disabled = not interaction.is_guard_rank_selectable(rank)
			chip.pressed.connect(_on_guard_rank_pressed.bind(rank))
			_guard_chips.add_child(chip)
	_guard_chips.visible = true
	for chip in _guard_chips.get_children():
		var rank_value := int(chip.get_meta("rank", 0))
		if rank_value != 0:
			chip.disabled = not interaction.is_guard_rank_selectable(rank_value)
	# Tag chips with their rank so refreshes update disabled state.
	var index := 0
	for chip in _guard_chips.get_children():
		chip.set_meta("rank", pending.named_options[index])
		chip.disabled = not interaction.is_guard_rank_selectable(pending.named_options[index])
		index += 1

func _refresh_hand(view: View.ViewState) -> void:
	var hand_key := ""
	for card in view.hand:
		hand_key += "%d:%s," % [card.rank, card.name]
	hand_key += "|%s|%s|%s|%s" % [str(interaction.selected_index), str(interaction.can_play()), str(interaction.busy), interaction.guard_target]
	if hand_key == _hand_signature:
		_layout_hand()
		return
	_hand_signature = hand_key
	for child in _hand_fan.get_children():
		_hand_fan.remove_child(child)
		child.queue_free()
	_hand_slots.clear()
	_empty_hand.visible = view.hand.size() == 0
	for i in view.hand.size():
		var card: View.Card = view.hand[i]
		var slot := _make_hand_card(card, i, interaction.selected_index == i)
		_hand_fan.add_child(slot)
		_hand_slots.append(slot)
	_layout_hand()

func _make_hand_card(card: View.Card, index: int, selected: bool) -> Control:
	var slot := Control.new()
	slot.name = "Card%d" % index
	slot.custom_minimum_size = Vector2(170, 244)
	slot.size = Vector2(170, 244)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var button := TextureButton.new()
	button.name = "Button"
	button.texture_normal = _card_texture(card.rank).texture
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.position = Vector2.ZERO
	button.size = Vector2(170, 244)
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.disabled = not interaction.can_play()
	button.tooltip_text = Cards.card_name(card.rank, LOCALE)
	button.gui_input.connect(_on_card_gui_input.bind(index))
	slot.add_child(button)
	var caption := Label.new()
	caption.name = "Caption"
	caption.text = Cards.card_name(card.rank, LOCALE)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(0, 208)
	caption.size = Vector2(170, 30)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(caption)
	if selected:
		var chip := Button.new()
		chip.name = "PlayChip"
		chip.text = Messages.t(LOCALE, "game.playChip")
		chip.position = Vector2(112, 6)
		chip.size = Vector2(56, 34)
		chip.pressed.connect(_on_play_chip_pressed)
		slot.add_child(chip)
		slot.position.y -= 24
		slot.scale = Vector2(1.06, 1.06)
	return slot

func _card_texture(rank: int) -> TextureRect:
	var rect := TextureRect.new()
	var path := "res://assets/cards/%d.png" % rank
	if rank >= 1 and rank <= 8 and ResourceLoader.exists(path):
		rect.texture = load(path)
	else:
		rect.texture = load(CARD_BACK)
	return rect

func _layout_hand() -> void:
	var count := _hand_slots.size()
	if count == 0:
		return
	var width := _hand_fan.size.x
	if width <= 0.0:
		width = 1200.0
	var card_w := 170.0
	var spacing := minf(140.0, maxf(60.0, (width - card_w) / maxf(1.0, float(count - 1))))
	var total := card_w + spacing * (count - 1)
	var start_x := (width - total) / 2.0
	var center_y := _hand_fan.size.y / 2.0 if _hand_fan.size.y > 0.0 else 130.0
	for i in count:
		var slot: Control = _hand_slots[i]
		var offset := (i - (count - 1) / 2.0)
		var x := start_x + spacing * i
		var y := center_y - 122.0 + absf(offset) * 6.0
		if interaction.selected_index == i:
			y -= 24.0
		slot.position = Vector2(x, y)
		slot.rotation = deg_to_rad(offset * 3.0)
		slot.pivot_offset = Vector2(card_w / 2.0, 122.0)

# ---------------------------------------------------------------------------
# Input handlers
# ---------------------------------------------------------------------------

var _press_index: int = -1
var _press_position: Vector2 = Vector2.ZERO
var _dragging: bool = false

func _on_card_gui_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			interaction.cancel()
			_refresh()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		var global_pos := _event_global(mb)
		if mb.pressed:
			if not interaction.can_play():
				return
			_press_index = index
			_press_position = global_pos
			_dragging = false
		else:
			if _press_index != index:
				return
			if _dragging:
				var over_table := _table_ring.get_global_rect().has_point(global_pos)
				_handle_intent(interaction.drag_end(over_table))
			else:
				_handle_intent(interaction.click_card(index))
			_press_index = -1
			_dragging = false
			_refresh()
	elif event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		var motion_pos := _event_global(motion)
		if _press_index == index and not _dragging:
			if motion_pos.distance_to(_press_position) > 12.0:
				_dragging = true
				interaction.drag_start_card(index, _press_position)
		if _dragging and interaction.drag_active:
			interaction.drag_move(motion_pos)
			_drag_visual(index, motion_pos)

func _event_global(event: InputEventMouse) -> Vector2:
	if is_inside_tree():
		return get_global_mouse_position()
	return event.global_position

func _drag_visual(index: int, global_pos: Vector2) -> void:
	if index < 0 or index >= _hand_slots.size():
		return
	var slot: Control = _hand_slots[index]
	slot.global_position = global_pos - slot.size / 2.0
	slot.z_index = 10

func _on_play_chip_pressed() -> void:
	_handle_intent(interaction.confirm())
	_refresh()

func _on_guard_rank_pressed(rank: int) -> void:
	_handle_intent(interaction.select_guard_rank(rank))
	_refresh()

func _on_seat_gui_input(event: InputEvent, player_id: String) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb: InputEventMouseButton = event
	if mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	var target := _self_id() if player_id == "__self__" else player_id
	_handle_intent(interaction.select_target(target))
	_refresh()

func _handle_intent(intent: Variant) -> void:
	if intent == null or session == null:
		return
	if typeof(intent) != TYPE_DICTIONARY:
		return
	var action: Dictionary = intent
	match str(action.get("type", "")):
		"playCard":
			session.play_card(int(intent["which"]))
		"choice":
			var choice: Dictionary = intent["choice"]
			session.send_choice(choice)

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			interaction.cancel()
			_refresh()
			if is_inside_tree():
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			_handle_intent(interaction.confirm())
			_refresh()
			if is_inside_tree():
				get_viewport().set_input_as_handled()

func _on_leave_pressed() -> void:
	if session != null:
		session.leave()
