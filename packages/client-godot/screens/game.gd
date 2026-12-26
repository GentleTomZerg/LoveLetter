## Game table (tickets 09 + 10): the fixed non-scrolling tabletop stage,
## driven by the live event stream through the TableDirector. Incoming events
## fold through the session into the true view; fresh log entries group into
## moments and enqueue on the director; held draws keep the displayed board
## lagged until their moment releases; interaction stays locked while the
## story narrates. Overlays: log history, chat, round/match panels, error
## banner, and leave confirmation.
extends Control

const View = preload("res://game/view.gd")
const Interaction = preload("res://game/interaction.gd")
const Moments = preload("res://game/moments.gd")
const Director = preload("res://game/table_director.gd")
const LogFormat = preload("res://game/log_format.gd")
const Messages = preload("res://game/messages.gd")
const Cards = preload("res://game/cards.gd")
const Palette = preload("res://theme/palette.gd")
const CourtStyle = preload("res://theme/court_style.gd")
const SeatMedallion = preload("res://theme/seat_medallion.gd")
const TokenSeals = preload("res://theme/token_seals.gd")

const LOCALE := "en"
const CARD_BACK := "res://assets/cards/back-light.png"

var session = null
var interaction = Interaction.new()
var director = null
var story_state = Moments.initial_state()
var display_view: View.ViewState = null
var _initialized := false
var _seats_signature := ""
var _hand_signature := ""
var _choice_signature := ""
var _hand_slots: Array = []
var _opponent_panels: Dictionary = {}
var _seen_log_id := 0
var _story_room := ""
var _refreshing := false
var _needs_refresh := false
var _log_open := false
var _chat_open := false
var _error_text := ""
var _error_generation := 0

var _room_label: Label
var _round_label: Label
var _deck_label: Label
var _log_strip: Button
var _leave_button: Button
var _error_banner: Button
var _reconnect_banner: Label
var _meta_panel: PanelContainer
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
var _own_tokens: HBoxContainer
var _own_badges: HBoxContainer
var _own_cards: HBoxContainer
var _own_hand_info: HBoxContainer
var _turn_banner: Label
var _hand_fan: Control
var _empty_hand: Label
var _moment_layer: Control
var _log_overlay: Control
var _log_list: VBoxContainer
var _log_close: Button
var _chat_pill: Button
var _chat_overlay: Control
var _chat_log: VBoxContainer
var _chat_scroll: ScrollContainer
var _chat_input: LineEdit
var _chat_send: Button
var _chat_close: Button
var _round_overlay: Control
var _round_label_end: Label
var _round_reason_label: Label
var _next_round_button: Button
var _match_overlay: Control
var _match_label_end: Label
var _rematch_button: Button
var _leave_overlay: Control
var _leave_confirm_label: Label
var _leave_cancel_button: Button
var _leave_confirm_button: Button

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_room_label = %RoomLabel
	_round_label = %RoundLabel
	_deck_label = %DeckLabel
	_log_strip = %LogStrip
	_leave_button = %LeaveButton
	_error_banner = %ErrorBanner
	_reconnect_banner = %ReconnectBanner
	_meta_panel = %MetaPanel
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
	_moment_layer = %MomentLayer
	_log_overlay = %LogOverlay
	_log_list = %LogList
	_log_close = %LogClose
	_chat_pill = %ChatPill
	_chat_overlay = %ChatOverlay
	_chat_log = %ChatLog
	_chat_scroll = %ChatScroll
	_chat_input = %ChatInput
	_chat_send = %ChatSend
	_chat_close = %ChatClose
	_round_overlay = %RoundEndOverlay
	_round_label_end = %RoundEndLabel
	_round_reason_label = %RoundReasonLabel
	_next_round_button = %NextRoundButton
	_match_overlay = %MatchEndOverlay
	_match_label_end = %MatchEndLabel
	_rematch_button = %RematchButton
	_leave_overlay = %LeaveOverlay
	_leave_confirm_label = %LeaveConfirmLabel
	_leave_cancel_button = %LeaveCancelButton
	_leave_confirm_button = %LeaveConfirmButton
	director = Director.new()
	director.name = "TableDirector"
	add_child(director)
	director.stage = _moment_layer
	director.context_provider = Callable(self, "_moment_context")
	director.moment_started.connect(func(_m): _on_story_changed())
	director.moment_finished.connect(func(_m): _on_story_changed())
	director.drained.connect(_on_story_changed)
	_leave_button.pressed.connect(_on_leave_pressed)
	_own_dock.gui_input.connect(_on_seat_gui_input.bind("__self__"))
	_own_dock.mouse_filter = Control.MOUSE_FILTER_STOP
	_center_table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand_fan.resized.connect(_layout_hand)
	_log_strip.pressed.connect(_open_log)
	_log_close.pressed.connect(_close_log)
	_error_banner.pressed.connect(_dismiss_error)
	_chat_pill.pressed.connect(_open_chat)
	_chat_close.pressed.connect(_close_chat)
	_chat_send.pressed.connect(_send_chat)
	_chat_input.text_submitted.connect(_on_chat_submitted)
	_next_round_button.pressed.connect(_on_next_round)
	_rematch_button.pressed.connect(_on_rematch)
	_leave_cancel_button.pressed.connect(_close_leave)
	_leave_confirm_button.pressed.connect(_confirm_leave)
	_set_static_texts()
	_style_surfaces()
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

func _style_surfaces() -> void:
	CourtStyle.apply_panel(_own_dock, Color("#211016"), Palette.GOLD, 3, 20, 20, 20, 10)
	CourtStyle.apply_panel(_choice_slot, Color("#1b0d11"), Palette.GOLD, 2, 14, 12, 20, 10)
	CourtStyle.apply_panel(_center_table, Color(0.065, 0.022, 0.028, 0.38), Color(Palette.GOLD, 0.38), 1, 26, 16, 26, 14)
	CourtStyle.apply_panel(_meta_panel, Color("#1a0c10"), Color(Palette.GOLD, 0.72), 2, 12, 6, 18, 6)
	CourtStyle.style_button(_log_strip, "ghost")
	_log_strip.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_log_strip.clip_text = true
	_log_strip.add_theme_font_size_override("font_size", 24)
	CourtStyle.style_button(_leave_button, "danger")
	_leave_button.add_theme_font_size_override("font_size", 20)
	CourtStyle.style_button(_error_banner, "danger")
	_error_banner.add_theme_font_size_override("font_size", 22)
	_room_label.add_theme_color_override("font_color", CourtStyle.PARCHMENT_DIM)
	_room_label.add_theme_font_size_override("font_size", 21)
	_round_label.add_theme_color_override("font_color", Palette.GOLD)
	_round_label.add_theme_font_size_override("font_size", 22)
	_deck_label.add_theme_color_override("font_color", CourtStyle.GOLD_BRIGHT)
	_deck_label.add_theme_font_size_override("font_size", 22)
	_own_name.add_theme_color_override("font_color", CourtStyle.GOLD_BRIGHT)
	_own_name.add_theme_font_size_override("font_size", 30)
	_turn_banner.add_theme_color_override("font_color", CourtStyle.GOLD_BRIGHT)
	_turn_banner.add_theme_color_override("font_outline_color", Color("#160709"))
	_turn_banner.add_theme_constant_override("outline_size", 6)
	_turn_banner.add_theme_font_size_override("font_size", 24)
	_choice_hint.add_theme_color_override("font_color", Palette.PARCHMENT)
	_choice_hint.add_theme_font_size_override("font_size", 25)
	_empty_hand.add_theme_color_override("font_color", CourtStyle.PARCHMENT_DIM)
	_empty_hand.add_theme_font_size_override("font_size", 23)
	_reconnect_banner.add_theme_color_override("font_color", CourtStyle.GOLD_BRIGHT)
	_reconnect_banner.add_theme_color_override("font_outline_color", Color("#160709"))
	_reconnect_banner.add_theme_constant_override("outline_size", 5)
	_reconnect_banner.add_theme_font_size_override("font_size", 22)
	# Own seat medallion once, at the head of the dock.
	_own_name.add_theme_font_override("font", load("res://assets/fonts/CinzelDecorative-Bold.ttf"))
	var self_medallion = SeatMedallion.new()
	self_medallion.name = "OwnMedallion"
	self_medallion.setup(Messages.t(LOCALE, "common.you"), false, true)
	_own_header.add_child(self_medallion)
	_own_header.move_child(self_medallion, 0)
	# Chat pill sits as a dark glass tab.
	CourtStyle.style_button(_chat_pill, "ghost")
	_chat_pill.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_chat_pill.clip_text = true
	_chat_pill.add_theme_font_size_override("font_size", 20)
	# Overlay panels + dialogs.
	for panel_path in [
		"Overlays/LogOverlay/Panel",
		"Overlays/ChatOverlay/Panel",
		"Overlays/RoundEndOverlay/Panel",
		"Overlays/MatchEndOverlay/Panel",
		"Overlays/LeaveOverlay/Panel",
	]:
		var panel_node = get_node_or_null(panel_path)
		if panel_node is PanelContainer:
			CourtStyle.apply_panel(panel_node, Color("#170a0d"), Palette.GOLD, 3, 20, 26, 26, 22)
	for title_path in [
		"Overlays/LogOverlay/Panel/Box/Header/Title",
		"Overlays/ChatOverlay/Panel/Box/Header/Title",
	]:
		var title = get_node_or_null(title_path)
		if title is Label:
			title.add_theme_font_size_override("font_size", 42)
			title.add_theme_color_override("font_color", CourtStyle.GOLD_BRIGHT)
	for panel_title in []:
		pass
	_log_close.text = Messages.t(LOCALE, "chat.close")
	_chat_close.text = Messages.t(LOCALE, "chat.close")
	CourtStyle.style_button(_log_close, "ghost")
	CourtStyle.style_button(_chat_close, "ghost")
	CourtStyle.style_button(_chat_send, "primary")
	CourtStyle.style_input(_chat_input)
	CourtStyle.style_button(_next_round_button, "primary")
	CourtStyle.style_button(_rematch_button, "primary")
	CourtStyle.style_button(_leave_cancel_button, "ghost")
	CourtStyle.style_button(_leave_confirm_button, "danger")
	_round_label_end.add_theme_font_size_override("font_size", 32)
	_round_label_end.add_theme_color_override("font_color", Palette.PARCHMENT)
	_round_reason_label.add_theme_font_size_override("font_size", 24)
	_round_reason_label.add_theme_color_override("font_color", CourtStyle.GOLD_BRIGHT)
	_match_label_end.add_theme_font_size_override("font_size", 32)
	_match_label_end.add_theme_color_override("font_color", Palette.PARCHMENT)
	_leave_confirm_label.add_theme_font_size_override("font_size", 26)
	_leave_confirm_label.add_theme_color_override("font_color", Palette.PARCHMENT)
	# Style the chat send button text capitalization? keep messages verbatim.


func _set_static_texts() -> void:
	_leave_button.text = Messages.t(LOCALE, "game.leaveGame")
	_turn_banner.text = Messages.t(LOCALE, "game.turnBanner")
	_empty_hand.text = Messages.t(LOCALE, "game.emptyHand")
	_chat_pill.text = Messages.t(LOCALE, "chat.title")
	_chat_input.placeholder_text = Messages.t(LOCALE, "chat.placeholder")
	_chat_send.text = Messages.t(LOCALE, "chat.send")
	_chat_close.text = Messages.t(LOCALE, "chat.close")
	_log_close.text = Messages.t(LOCALE, "chat.close")
	_next_round_button.text = Messages.t(LOCALE, "game.startNextRound")
	_rematch_button.text = Messages.t(LOCALE, "game.rematch")
	_leave_confirm_label.text = Messages.t(LOCALE, "common.leaveConfirm")
	_leave_cancel_button.text = Messages.t(LOCALE, "chat.close")
	_leave_confirm_button.text = Messages.t(LOCALE, "game.leaveGame")

func _current_view():
	if session == null:
		return null
	return session.view

func _self_id() -> String:
	return session.self_id if session != null else ""

# ---------------------------------------------------------------------------
# Story pipeline + rendering
# ---------------------------------------------------------------------------

func _refresh() -> void:
	if session == null:
		return
	if _refreshing:
		_needs_refresh = true
		return
	_refreshing = true
	var view = _current_view()
	if view == null:
		_reset_story()
		_reset_screen()
		_refreshing = false
		if _needs_refresh:
			_needs_refresh = false
			_refresh()
		return
	director.reduced_motion = session.reduced_motion
	director.view = view
	director.self_id = _self_id()
	director.roster = view.roster
	director.locale = LOCALE
	_advance_story(view)
	display_view = _lagged_view(view)
	var locked: bool = director.is_busy() or session.status != "open" or session.reconnecting
	interaction.sync(display_view, _self_id(), locked)
	_refresh_top(display_view)
	_refresh_center(display_view)
	_refresh_seats(display_view)
	_refresh_choice(display_view)
	_refresh_hand(display_view)
	_refresh_log_strip(view)
	_refresh_chat()
	_refresh_overlays(view)
	_refresh_error()
	_refresh_reconnect()
	_refreshing = false
	if _needs_refresh:
		_needs_refresh = false
		_refresh()

func _advance_story(view: View.ViewState) -> void:
	if view.room_code != _story_room:
		_story_room = view.room_code
		_seen_log_id = Moments.max_log_id(view.log)
		story_state = Moments.initial_state()
		director.clear()
		return
	var max_id := Moments.max_log_id(view.log)
	if max_id <= _seen_log_id:
		return
	var fresh: Array = []
	for entry in view.log:
		if entry.id > _seen_log_id:
			fresh.append(entry)
	_seen_log_id = max_id
	if fresh.is_empty():
		return
	var position: int = director.story_position(view.log)
	var result: Moments.MomentsResult = Moments.moments_for(fresh, story_state, position)
	story_state = result.state
	director.enqueue_many(result.moments)

func _lagged_view(view: View.ViewState) -> View.ViewState:
	var held: Array = director.held_draws(story_state, view.log)
	return Moments.lag_view_of(view, held)

func _reset_story() -> void:
	_story_room = ""
	_seen_log_id = 0
	story_state = Moments.initial_state()
	display_view = null
	if director != null:
		director.clear()

func _reset_screen() -> void:
	_seats_signature = ""
	_hand_signature = ""
	_choice_signature = ""
	_close_log()
	_close_chat()
	_leave_overlay.visible = false
	_round_overlay.visible = false
	_match_overlay.visible = false
	_error_banner.visible = false

func _on_story_changed() -> void:
	if _refreshing:
		_needs_refresh = true
		return
	_refresh()

func _moment_context(_moment) -> Dictionary:
	var seats: Dictionary = {}
	var seat_positions: Dictionary = {}
	var pile_positions: Dictionary = {}
	for id in _opponent_panels:
		var panel: Control = _opponent_panels[id]
		if panel != null:
			seats[id] = panel
			seat_positions[id] = _center_of(panel)
			pile_positions[id] = _pile_center(id)
	var self_id := _self_id()
	if self_id != "":
		seats[self_id] = _own_dock
		seat_positions[self_id] = _center_of(_own_dock)
		pile_positions[self_id] = _pile_center(self_id)
	return {
		"seats": seats,
		"targets": {
			"seat_positions": seat_positions,
			"pile_positions": pile_positions,
			"deck_position": _center_of(_deck_stack),
			"center": _center_of(_center_table),
		},
		"view": display_view,
		"self_id": self_id,
		"roster": session.view.roster if session != null and session.view != null else {},
		"locale": LOCALE,
	}

func _center_of(control: Control) -> Vector2:
	if control == null:
		return Vector2.ZERO
	return control.get_global_rect().get_center()

func _pile_center(player_id: String) -> Vector2:
	if player_id == _self_id():
		if _own_cards != null and _own_cards.visible and _own_cards.get_global_rect().size.x > 0.0:
			return _center_of(_own_cards)
		return _center_of(_own_dock) + Vector2(0, 60)
	var panel: Control = _opponent_panels.get(player_id)
	if panel != null:
		var pile: Control = panel.find_child("Pile", true, false)
		if pile != null and pile.get_global_rect().size.x > 0.0:
			return _center_of(pile)
		return _center_of(panel) + Vector2(0, 40)
	return Vector2.ZERO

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
		thumb.custom_minimum_size = Vector2(106, 152)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.tooltip_text = Messages.t(LOCALE, "game.faceUp")
		_face_up.add_child(thumb)

func _refresh_seats(view: View.ViewState) -> void:
	var away: Array = session.away if session != null else []
	var signature := "%s|%s|%s|%s|%s|%s|%s|%s" % [
		_self_id(),
		view.current_turn,
		view.phase,
		interaction.guard_target,
		interaction.is_my_choice(),
		view.pending_choice != null,
		str(director.is_busy()),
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
	panel.offset_top = 8.0
	panel.offset_bottom = 130.0
	match position:
		"tl":
			panel.anchor_left = 0.018
			panel.anchor_right = 0.018
			panel.offset_left = 0.0
			panel.offset_right = 380.0
		"top":
			panel.anchor_left = 0.5
			panel.anchor_right = 0.5
			panel.offset_left = -190.0
			panel.offset_right = 190.0
		"tr":
			panel.anchor_left = 0.982
			panel.anchor_right = 0.982
			panel.offset_left = -380.0
			panel.offset_right = 0.0

func _make_seat(player: View.PlayerView, view: View.ViewState, away: Array, _is_self: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(360, 122)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.gui_input.connect(_on_seat_gui_input.bind(player.id))
	panel.set_meta("player_id", player.id)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	panel.add_child(root)
	# Top row: medallion + name/tokens + hand info.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	root.add_child(top)
	var medallion = SeatMedallion.new()
	medallion.setup(player.name, player.robot, false)
	top.add_child(medallion)
	var identity := VBoxContainer.new()
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	identity.add_theme_constant_override("separation", 2)
	top.add_child(identity)
	var name_label := Label.new()
	name_label.name = "Name"
	name_label.text = player.name
	name_label.clip_text = true
	name_label.add_theme_font_size_override("font_size", 21)
	name_label.add_theme_color_override("font_color", Palette.PARCHMENT)
	identity.add_child(name_label)
	var tokens_row := HBoxContainer.new()
	tokens_row.name = "Tokens"
	identity.add_child(tokens_row)
	CourtStyle.fill_token_row(tokens_row, player.tokens, view.token_target)
	var hand_info := HBoxContainer.new()
	hand_info.name = "HandInfo"
	hand_info.add_theme_constant_override("separation", 4)
	hand_info.tooltip_text = Messages.t(LOCALE, "table.handTitle", {"count": player.hand_count})
	top.add_child(hand_info)
	var backs := HBoxContainer.new()
	backs.add_theme_constant_override("separation", -10)
	hand_info.add_child(backs)
	for i in player.hand_count:
		var back := TextureRect.new()
		back.texture = load(CARD_BACK)
		back.custom_minimum_size = Vector2(24, 34)
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		backs.add_child(back)
	var count = Label.new()
	count.name = "HandCount"
	count.text = str(player.hand_count)
	count.add_theme_font_size_override("font_size", 21)
	count.add_theme_color_override("font_color", CourtStyle.GOLD_BRIGHT)
	hand_info.add_child(count)
	# Bottom row: status badges + readable discard pile.
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	root.add_child(bottom)
	var badges := HBoxContainer.new()
	badges.name = "Badges"
	badges.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	badges.add_theme_constant_override("separation", 5)
	bottom.add_child(badges)
	if player.robot:
		badges.add_child(_badge(Messages.t(LOCALE, "table.robot"), Color("#3b3442")))
	if view.current_turn == player.id and view.phase == "round":
		badges.add_child(_badge(Messages.t(LOCALE, "table.turn"), Color("#6f5514")))
	if player.is_protected:
		badges.add_child(_badge(Messages.t(LOCALE, "table.protected"), Color("#1f4a3a")))
	if player.out:
		badges.add_child(_badge(Messages.t(LOCALE, "table.out"), Color("#3a1a1d")))
	if away.has(player.id):
		badges.add_child(_badge(Messages.t(LOCALE, "table.reconnecting"), Palette.OXBLOOD))
	var pile := HBoxContainer.new()
	pile.name = "Pile"
	pile.add_theme_constant_override("separation", -12)
	pile.tooltip_text = Messages.t(LOCALE, "table.discards", {"count": player.discard_pile.size()})
	bottom.add_child(pile)
	if player.discard_pile.is_empty():
		var dash := Label.new()
		dash.text = "—"
		dash.add_theme_color_override("font_color", Color(Palette.PARCHMENT, 0.35))
		dash.add_theme_font_size_override("font_size", 16)
		pile.add_child(dash)
	for card in player.discard_pile:
		var thumb := _card_texture(card.rank)
		thumb.custom_minimum_size = Vector2(30, 43)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.tooltip_text = Cards.card_name(card.rank, LOCALE)
		pile.add_child(thumb)
	return panel

func _refresh_own_seat(view: View.ViewState, away: Array) -> void:
	var me: View.PlayerView = null
	for player in view.players:
		if player.id == _self_id():
			me = player
			break
	_own_name.text = Messages.t(LOCALE, "common.you")
	CourtStyle.fill_token_row(_own_tokens, me.tokens if me != null else 0, view.token_target)
	for child in _own_badges.get_children():
		_own_badges.remove_child(child)
		child.queue_free()
	for child in _own_cards.get_children():
		_own_cards.remove_child(child)
		child.queue_free()
	for child in _own_hand_info.get_children():
		_own_hand_info.remove_child(child)
		child.queue_free()
	if me == null:
		_own_cards.visible = false
		return
	if view.current_turn == me.id and view.phase == "round":
		_own_badges.add_child(_badge(Messages.t(LOCALE, "table.turn"), Color("#6f5514")))
	if me.is_protected:
		_own_badges.add_child(_badge(Messages.t(LOCALE, "table.protected"), Color("#1f4a3a")))
	if me.out:
		_own_badges.add_child(_badge(Messages.t(LOCALE, "table.out"), Color("#3a1a1d")))
	if away.has(me.id):
		_own_badges.add_child(_badge(Messages.t(LOCALE, "table.reconnecting"), Palette.OXBLOOD))
	for card in me.discard_pile:
		var thumb := _card_texture(card.rank)
		thumb.custom_minimum_size = Vector2(38, 55)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.tooltip_text = Cards.card_name(card.rank, LOCALE)
		_own_cards.add_child(thumb)
	_own_cards.visible = not me.discard_pile.is_empty()
	var backs := HBoxContainer.new()
	backs.add_theme_constant_override("separation", -10)
	_own_hand_info.add_child(backs)
	for i in me.hand_count:
		var back := TextureRect.new()
		back.texture = load(CARD_BACK)
		back.custom_minimum_size = Vector2(30, 43)
		back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		backs.add_child(back)
	var count := Label.new()
	count.text = str(me.hand_count)
	count.add_theme_font_size_override("font_size", 20)
	count.add_theme_color_override("font_color", CourtStyle.GOLD_BRIGHT)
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
	_turn_banner.visible = (
		view.phase == "round"
		and view.current_turn == _self_id()
		and view.pending_choice == null
		and not interaction.busy
	)

func _apply_seat_style(panel: PanelContainer, player: View.PlayerView, selectable: bool, chosen: bool, is_turn: bool) -> void:
	var bg := Color("#1b0b0f")
	if player.id == _self_id():
		bg = Color("#2a1015")
	if player.out:
		bg = bg.darkened(0.32)
	var border := Palette.GOLD
	if chosen:
		border = Palette.WAX_SEAL
	elif selectable:
		border = CourtStyle.GOLD_BRIGHT
	elif is_turn:
		border = Palette.PARCHMENT
	var width := 6 if chosen or selectable else (4 if is_turn else 2)
	CourtStyle.apply_panel(panel, bg, border, width, 16, 14 if chosen or selectable else 10, 12, 9)

func _badge(text: String, background: Color = Palette.WAX_SEAL) -> PanelContainer:
	return CourtStyle.badge(text, background, 13)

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
	var signature := "%s|%s|%s" % [interaction.guard_target, str(pending.named_options), str(interaction.busy)]
	if signature != _choice_signature:
		_choice_signature = signature
		for child in _guard_chips.get_children():
			_guard_chips.remove_child(child)
			child.queue_free()
		for rank in pending.named_options:
			var chip := Button.new()
			chip.text = Cards.card_name(rank, LOCALE)
			chip.set_meta("rank", rank)
			CourtStyle.style_button(chip, "primary")
			chip.add_theme_font_size_override("font_size", 22)
			chip.disabled = not interaction.is_guard_rank_selectable(rank)
			chip.pressed.connect(_on_guard_rank_pressed.bind(rank))
			_guard_chips.add_child(chip)
	_guard_chips.visible = true
	for chip in _guard_chips.get_children():
		var rank_value: int = int(chip.get_meta("rank", 0))
		chip.disabled = not interaction.is_guard_rank_selectable(rank_value)

func _refresh_hand(view: View.ViewState) -> void:
	var hand_key := View.hand_signature(view.hand)
	hand_key += "|%s|%s|%s|%s" % [str(interaction.selected_index), str(interaction.can_play()), str(interaction.busy), interaction.guard_target]
	if hand_key == _hand_signature:
		_layout_hand()
		return
	_hand_signature = hand_key
	for child in _hand_fan.get_children():
		_hand_fan.remove_child(child)
		child.queue_free()
	_hand_slots.clear()
	_hovered_index = -1
	_empty_hand.visible = view.hand.size() == 0
	for i in view.hand.size():
		var card: View.Card = view.hand[i]
		var slot := _make_hand_card(card, i, interaction.selected_index == i)
		_hand_fan.add_child(slot)
		_hand_slots.append(slot)
	_layout_hand()

func _make_hand_card(card: View.Card, index: int, selected: bool) -> Control:
	var card_w := 220.0
	var card_h := 316.0
	var slot := Control.new()
	slot.name = "Card%d" % index
	slot.custom_minimum_size = Vector2(card_w, card_h)
	slot.size = Vector2(card_w, card_h)
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shadow := ColorRect.new()
	shadow.name = "Shadow"
	shadow.color = Color(0, 0, 0, 0.45)
	shadow.position = Vector2(10, 13)
	shadow.size = Vector2(card_w, card_h)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(shadow)
	if selected:
		var glow := Panel.new()
		glow.name = "Glow"
		glow.position = Vector2(-8, -8)
		glow.size = Vector2(card_w + 16, card_h + 16)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var glow_box := StyleBoxFlat.new()
		glow_box.bg_color = Color(0, 0, 0, 0)
		glow_box.border_color = CourtStyle.GOLD_BRIGHT
		glow_box.border_width_left = 3
		glow_box.border_width_top = 3
		glow_box.border_width_right = 3
		glow_box.border_width_bottom = 3
		glow_box.corner_radius_top_left = 14
		glow_box.corner_radius_top_right = 14
		glow_box.corner_radius_bottom_left = 14
		glow_box.corner_radius_bottom_right = 14
		glow_box.shadow_color = Color(Palette.GOLD, 0.55)
		glow_box.shadow_size = 16
		glow.add_theme_stylebox_override("panel", glow_box)
		slot.add_child(glow)
	var button := TextureButton.new()
	button.name = "Button"
	button.texture_normal = _card_texture(card.rank).texture
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	button.position = Vector2.ZERO
	button.size = Vector2(card_w, card_h)
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.disabled = not interaction.can_play()
	button.tooltip_text = Cards.card_name(card.rank, LOCALE)
	button.gui_input.connect(_on_card_gui_input.bind(index))
	button.mouse_entered.connect(_on_card_hover.bind(index, true))
	button.mouse_exited.connect(_on_card_hover.bind(index, false))
	slot.add_child(button)
	var caption := Label.new()
	caption.name = "Caption"
	caption.text = Cards.card_name(card.rank, LOCALE)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(0, card_h - 36)
	caption.size = Vector2(card_w, 28)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size", 20)
	caption.add_theme_color_override("font_color", Palette.PARCHMENT)
	caption.add_theme_color_override("font_outline_color", Color("#140608"))
	caption.add_theme_constant_override("outline_size", 6)
	caption.visible = false
	slot.add_child(caption)
	if selected:
		slot.modulate = Color(1.06, 1.06, 1.06)
		var chip := Button.new()
		chip.name = "PlayChip"
		chip.text = Messages.t(LOCALE, "game.playChip")
		chip.position = Vector2(card_w - 82, 8)
		chip.size = Vector2(72, 40)
		CourtStyle.style_button(chip, "primary")
		chip.add_theme_font_size_override("font_size", 22)
		chip.pressed.connect(_on_play_chip_pressed)
		slot.add_child(chip)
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
		width = 1500.0
	var card_w := 220.0
	var spacing := minf(164.0, maxf(104.0, (width - card_w) / maxf(1.0, float(count - 1))))
	var total := card_w + spacing * (count - 1)
	var start_x := (width - total) / 2.0
	var center_y := _hand_fan.size.y / 2.0 if _hand_fan.size.y > 0.0 else 172.0
	for i in count:
		var slot: Control = _hand_slots[i]
		var offset := (i - (count - 1) / 2.0)
		var x := start_x + spacing * i
		var y := center_y - 158.0 + absf(offset) * 8.0
		if interaction.selected_index == i:
			y -= 34.0
			slot.z_index = 30
		elif _hovered_index == i and interaction.can_play():
			y -= 18.0
			slot.z_index = 20
		else:
			slot.z_index = i
		slot.position = Vector2(x, y)
		slot.rotation = deg_to_rad(offset * 4.0)
		slot.pivot_offset = Vector2(card_w / 2.0, 158.0)

func _refresh_log_strip(view: View.ViewState) -> void:
	var entry: Variant = null
	var moment = director.current_moment()
	if moment != null and not moment.entries.is_empty():
		entry = moment.entries[moment.entries.size() - 1]
	else:
		entry = LogFormat.latest_log_entry(view.log, session.activity, session.log_arrivals)
	if entry == null:
		_log_strip.text = "❖  %s" % Messages.t(LOCALE, "game.logEmpty")
	else:
		var log_entry: View.LogEntry = entry
		_log_strip.text = "❖  %s" % LogFormat.format_log_entry(view, log_entry, LOCALE, _self_id())
	if _log_open:
		_refresh_log_overlay(view)

func _refresh_log_overlay(view: View.ViewState) -> void:
	if view == null:
		return
	for child in _log_list.get_children():
		_log_list.remove_child(child)
		child.queue_free()
	var merged := LogFormat.merge_log(view.log, session.activity, session.log_arrivals)
	for i in merged.size():
		var item: LogFormat.MergedEntry = merged[i]
		var label := Label.new()
		label.text = LogFormat.format_log_entry(view, item.entry, LOCALE, _self_id())
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 21)
		if i == 0:
			label.modulate = Palette.GOLD
		else:
			label.modulate = Color(0.92, 0.86, 0.76, 0.92)
		_log_list.add_child(label)
	if merged.is_empty():
		var empty := Label.new()
		empty.text = Messages.t(LOCALE, "game.logEmpty")
		empty.modulate = Color(1, 1, 1, 0.6)
		_log_list.add_child(empty)

func _open_log() -> void:
	_log_open = true
	_log_overlay.visible = true
	if session != null:
		_refresh_log_overlay(session.view)

func _close_log() -> void:
	_log_open = false
	if _log_overlay != null:
		_log_overlay.visible = false

# ---------------------------------------------------------------------------
# Chat
# ---------------------------------------------------------------------------

func _refresh_chat() -> void:
	if session == null:
		return
	var chat: Array = session.chat
	if chat.is_empty():
		_chat_pill.text = Messages.t(LOCALE, "chat.title")
	else:
		var newest = chat[chat.size() - 1]
		var who: String = Messages.t(LOCALE, "common.you") if newest.from == _self_id() else newest.name
		_chat_pill.text = "%s: %s" % [who, newest.text]
	if _chat_open:
		_render_chat()

func _render_chat() -> void:
	for child in _chat_log.get_children():
		_chat_log.remove_child(child)
		child.queue_free()
	if session.chat.is_empty():
		var empty := Label.new()
		empty.text = Messages.t(LOCALE, "chat.empty")
		empty.modulate = Color(1, 1, 1, 0.6)
		_chat_log.add_child(empty)
		return
	for raw in session.chat:
		var message = raw
		var who: String = Messages.t(LOCALE, "common.you") if message.from == _self_id() else message.name
		var label := Label.new()
		label.text = "%s: %s" % [who, message.text]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_size_override("font_size", 21)
		if message.from == _self_id():
			label.modulate = Palette.GOLD
		else:
			label.modulate = Color(0.92, 0.86, 0.76, 0.94)
		_chat_log.add_child(label)
	if is_inside_tree():
		call_deferred("_scroll_chat_bottom")

func _scroll_chat_bottom() -> void:
	if _chat_scroll != null:
		_chat_scroll.scroll_vertical = int(_chat_scroll.get_v_scroll_bar().max_value)

func _open_chat() -> void:
	_chat_open = true
	_chat_overlay.visible = true
	_render_chat()
	if is_inside_tree():
		_chat_input.grab_focus()

func _close_chat() -> void:
	_chat_open = false
	if _chat_overlay != null:
		_chat_overlay.visible = false

func _on_chat_submitted(_text: String) -> void:
	_send_chat()

func _send_chat() -> void:
	if session == null or _chat_input == null:
		return
	var text := _chat_input.text.strip_edges()
	if text == "":
		return
	session.send_chat(text)
	_chat_input.text = ""
	_close_chat()

# ---------------------------------------------------------------------------
# End panels, errors, leave confirm
# ---------------------------------------------------------------------------

func _player_name(id: String, view: View.ViewState) -> String:
	if id == _self_id():
		return Messages.t(LOCALE, "common.you")
	return str(view.roster.get(id, id))

func _refresh_overlays(view: View.ViewState) -> void:
	var busy: bool = director.is_busy()
	var show_round: bool = view.phase == "roundEnded" and not busy
	_round_overlay.visible = show_round
	if show_round:
		var names: Array = []
		for winner_id in view.round_winner_ids:
			names.append(_player_name(winner_id, view))
		var joined := Messages.join_localized_list(names, LOCALE)
		_round_label_end.text = "%s %s" % [joined, Messages.t(LOCALE, "game.roundWonTail")]
		var reason := ""
		for i in range(view.log.size() - 1, -1, -1):
			var entry: View.LogEntry = view.log[i]
			if entry.kind == "round":
				reason = str(entry.params.get("reason", ""))
				break
		if reason == "last-standing":
			_round_reason_label.text = Messages.t(LOCALE, "game.roundReason.lastStanding")
		elif reason == "highest-hand":
			_round_reason_label.text = Messages.t(LOCALE, "game.roundReason.highestHand")
		else:
			_round_reason_label.text = ""
		_next_round_button.disabled = session.status != "open"
	var show_match: bool = view.phase == "matchEnded" and view.match_winner_id != null and not busy
	_match_overlay.visible = show_match
	if show_match:
		var winner_name := _player_name(str(view.match_winner_id), view)
		_match_label_end.text = "%s\n%s" % [
			Messages.t(LOCALE, "game.matchWon", {"name": winner_name}),
			Messages.t(LOCALE, "game.matchRematch", {"count": view.token_target}),
		]
		_rematch_button.disabled = session.status != "open"

func _refresh_reconnect() -> void:
	var show: bool = session.reconnecting or (session.status != "open" and session.view != null)
	_reconnect_banner.visible = show
	_reconnect_banner.text = Messages.t(LOCALE, "lobby.reconnecting")

func _refresh_error() -> void:
	var text: String = Messages.error_text(LOCALE, session.error, session.connection_error)
	_error_banner.text = text
	_error_banner.visible = text != ""
	if text != _error_text:
		_error_text = text
		_error_generation += 1
		if text != "" and is_inside_tree():
			var gen := _error_generation
			get_tree().create_timer(4.0).timeout.connect(_auto_dismiss_error.bind(gen))

func _auto_dismiss_error(generation: int) -> void:
	if generation == _error_generation and session != null:
		session.clear_error()

func _dismiss_error() -> void:
	if session != null:
		session.clear_error()

func _on_leave_pressed() -> void:
	_leave_overlay.visible = true

func _close_leave() -> void:
	_leave_overlay.visible = false

func _confirm_leave() -> void:
	_leave_overlay.visible = false
	if session != null:
		session.leave()

func _on_next_round() -> void:
	if session != null:
		session.next_round()

func _on_rematch() -> void:
	if session != null:
		session.rematch()

# ---------------------------------------------------------------------------
# Input handlers
# ---------------------------------------------------------------------------

var _press_index: int = -1
var _press_position: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _hovered_index: int = -1

func _on_card_hover(index: int, entered: bool) -> void:
	_hovered_index = index if entered else -1
	_layout_hand()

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
			if _leave_overlay.visible:
				_close_leave()
			elif _log_open:
				_close_log()
			elif _chat_open:
				_close_chat()
			else:
				interaction.cancel()
				_refresh()
			if is_inside_tree():
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			if _leave_overlay.visible or _chat_open:
				return
			_handle_intent(interaction.confirm())
			_refresh()
			if is_inside_tree():
				get_viewport().set_input_as_handled()
