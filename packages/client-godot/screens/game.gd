## Game table — "Candlelit Parlour" (DESIGN: Candlelit Parlour + Fanned
## Accusation). The fixed non-scrolling tabletop stage is driven by the live
## event stream through the TableDirector: seats are borderless clusters on the
## felt, turn is a pool of light, protection is a wax seal, targeting dims the
## table and lights legal seats, and Guard's rank choice is a fan of real card
## faces. The full story lives in an on-demand chronicle drawer; the ribbon at
## the foot of the table shows the current moment and the last few lines.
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
const Paint = preload("res://theme/table_paint.gd")
const TableLayer = preload("res://game/table_layer.gd")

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
var _hand_slots: Array = []
var _seat_nodes: Dictionary = {}
var _seat_labels: Dictionary = {}
var _seat_away_labels: Dictionary = {}
var _seat_centers: Dictionary = {}
var _seen_log_id := 0
var _story_room := ""
var _refreshing := false
var _needs_refresh := false
var _log_open := false
var _chat_open := false
var _error_text := ""
var _error_generation := 0

var _table_layer: Control
var _room_label: Label
var _round_label: Label
var _deck_label: Label
var _deck_count: Label
var _burned_card: TextureRect
var _face_up: HBoxContainer
var _table_ring: Control
var _own_dock: Control
var _own_name: Label
var _caption: Label
var _choice_hint: Label
var _prompt_note: Label
var _guard_fan: Control
var _hand_fan: Control
var _empty_hand: Label
var _log_strip: Button
var _story_old: Array = []
var _chat_pill: Button
var _leave_button: Button
var _reconnect_banner: Label
var _error_banner: Button
var _moment_layer: Control
var _log_overlay: Control
var _log_list: VBoxContainer
var _log_close: Button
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
	_table_layer = %TableLayer
	_room_label = %RoomLabel
	_round_label = %RoundLabel
	_deck_label = %DeckLabel
	_deck_count = %DeckCount
	_burned_card = %BurnedCard
	_face_up = %FaceUpRemoved
	_table_ring = %TableRing
	_own_dock = %OwnDock
	_own_name = %OwnName
	_caption = %Caption
	_choice_hint = %ChoiceHint
	_prompt_note = %PromptNote
	_guard_fan = %GuardFan
	_hand_fan = %HandFan
	_empty_hand = %EmptyHand
	_log_strip = %LogStrip
	_story_old = [%StoryOld1, %StoryOld2, %StoryOld3]
	_chat_pill = %ChatPill
	_leave_button = %LeaveButton
	_reconnect_banner = %ReconnectBanner
	_error_banner = %ErrorBanner
	_moment_layer = %MomentLayer
	_log_overlay = %LogOverlay
	_log_list = %LogList
	_log_close = %LogClose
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
	_own_dock.set_meta("player_id", "__self__")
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
	_guard_fan.rank_picked.connect(_on_guard_rank_picked)
	_guard_fan.cancel_requested.connect(_on_guard_cancel)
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


func _style_flat_button(button: Button, font_size: int, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = align
	button.add_theme_font_override("font", Paint.hud_font())
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Paint.PARCHMENT_DIM)
	button.add_theme_color_override("font_hover_color", Paint.GOLD_BRIGHT)
	button.add_theme_color_override("font_pressed_color", Paint.GOLD)
	button.add_theme_color_override("font_focus_color", Paint.GOLD_BRIGHT)
	for state_name in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state_name, StyleBoxEmpty.new())


func _style_surfaces() -> void:
	# Top-left meta rail: quiet brass inscriptions, not panels.
	for label in [_room_label, _round_label, _deck_label]:
		label.add_theme_font_override("font", Paint.hud_font())
		label.add_theme_font_size_override("font_size", 20)
		label.add_theme_color_override("font_color", Paint.GOLD_DIM)
	_deck_count.add_theme_font_override("font", Paint.display_font())
	_deck_count.add_theme_font_size_override("font_size", 38)
	_deck_count.add_theme_color_override("font_color", Paint.GOLD_BRIGHT)
	_deck_count.add_theme_color_override("font_outline_color", Color("#160709"))
	_deck_count.add_theme_constant_override("outline_size", 7)
	_own_name.add_theme_font_override("font", Paint.display_font())
	_own_name.add_theme_font_size_override("font_size", 26)
	_own_name.add_theme_color_override("font_color", Paint.GOLD_BRIGHT)
	_own_name.add_theme_color_override("font_outline_color", Color("#160709"))
	_own_name.add_theme_constant_override("outline_size", 6)
	_caption.add_theme_font_override("font", Paint.hud_font())
	_caption.add_theme_font_size_override("font_size", 30)
	_caption.add_theme_color_override("font_color", Paint.PARCHMENT)
	_caption.add_theme_color_override("font_outline_color", Color("#160709"))
	_caption.add_theme_constant_override("outline_size", 8)
	_choice_hint.add_theme_font_override("font", Paint.hud_font())
	_choice_hint.add_theme_font_size_override("font_size", 27)
	_choice_hint.add_theme_color_override("font_color", Paint.GOLD_BRIGHT)
	_choice_hint.add_theme_color_override("font_outline_color", Color("#160709"))
	_choice_hint.add_theme_constant_override("outline_size", 7)
	_prompt_note.add_theme_font_override("font", Paint.hud_font())
	_prompt_note.add_theme_font_size_override("font_size", 20)
	_prompt_note.add_theme_color_override("font_color", Paint.PARCHMENT_DIM)
	_prompt_note.add_theme_color_override("font_outline_color", Color("#160709"))
	_prompt_note.add_theme_constant_override("outline_size", 5)
	_empty_hand.add_theme_font_override("font", Paint.hud_font())
	_empty_hand.add_theme_font_size_override("font_size", 22)
	_empty_hand.add_theme_color_override("font_color", Paint.PARCHMENT_DIM)
	_reconnect_banner.add_theme_font_override("font", Paint.hud_font())
	_reconnect_banner.add_theme_font_size_override("font_size", 22)
	_reconnect_banner.add_theme_color_override("font_color", Paint.GOLD_BRIGHT)
	_reconnect_banner.add_theme_color_override("font_outline_color", Color("#160709"))
	_reconnect_banner.add_theme_constant_override("outline_size", 5)
	# Story ribbon: the newest line is the clickable target for the full chronicle.
	_style_flat_button(_log_strip, 21, HORIZONTAL_ALIGNMENT_LEFT)
	_log_strip.add_theme_color_override("font_color", Paint.PARCHMENT)
	_log_strip.add_theme_color_override("font_outline_color", Color("#160709"))
	_log_strip.add_theme_constant_override("outline_size", 5)
	_log_strip.tooltip_text = Messages.t(LOCALE, "game.openLog")
	for i in _story_old.size():
		var old: Label = _story_old[i]
		old.add_theme_font_override("font", Paint.hud_font())
		old.add_theme_font_size_override("font_size", 15)
		old.add_theme_color_override("font_color", Paint.PARCHMENT_DIM)
		old.add_theme_color_override("font_outline_color", Color("#160709"))
		old.add_theme_constant_override("outline_size", 4)
		old.modulate = Color(1, 1, 1, 0.78 - i * 0.18)
	# Top-right utility controls are quiet text, not buttons with chrome.
	_style_flat_button(_chat_pill, 20, HORIZONTAL_ALIGNMENT_CENTER)
	_style_flat_button(_leave_button, 20, HORIZONTAL_ALIGNMENT_CENTER)
	_leave_button.add_theme_color_override("font_color", Color("#d98a8a"))
	_style_flat_button(_error_banner, 22, HORIZONTAL_ALIGNMENT_CENTER)
	_error_banner.add_theme_color_override("font_color", Color("#ffd9d9"))
	# The Chronicle drawer is parchment with ink type.
	var log_panel: PanelContainer = get_node_or_null("Overlays/LogOverlay/Panel")
	if log_panel != null:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#efe0c0")
		sb.border_color = Color("#b08a3c")
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		sb.shadow_color = Color(0, 0, 0, 0.55)
		sb.shadow_size = 24
		sb.content_margin_left = 36
		sb.content_margin_right = 36
		sb.content_margin_top = 30
		sb.content_margin_bottom = 30
		log_panel.add_theme_stylebox_override("panel", sb)
	var log_title: Label = get_node_or_null("Overlays/LogOverlay/Panel/Box/Header/Title")
	if log_title != null:
		log_title.add_theme_font_override("font", Paint.display_font())
		log_title.add_theme_font_size_override("font_size", 36)
		log_title.add_theme_color_override("font_color", Color("#5a1a1e"))
	_style_flat_button(_log_close, 22, HORIZONTAL_ALIGNMENT_CENTER)
	_log_close.add_theme_color_override("font_color", Color("#5a1a1e"))
	_log_close.add_theme_color_override("font_hover_color", Color("#a11d1d"))
	# Utility dialogs (chat, round/match/leave): dark glass panels, screen-space.
	for panel_path in [
		"Overlays/ChatOverlay/Panel",
		"Overlays/RoundEndOverlay/Panel",
		"Overlays/MatchEndOverlay/Panel",
		"Overlays/LeaveOverlay/Panel",
	]:
		var panel_node = get_node_or_null(panel_path)
		if panel_node is PanelContainer:
			CourtStyle.apply_panel(panel_node, Color("#170a0d"), Palette.GOLD, 3, 20, 26, 26, 22)
	var chat_title: Label = get_node_or_null("Overlays/ChatOverlay/Panel/Box/Header/Title")
	if chat_title != null:
		chat_title.add_theme_font_override("font", Paint.display_font())
		chat_title.add_theme_font_size_override("font_size", 36)
		chat_title.add_theme_color_override("font_color", Paint.GOLD_BRIGHT)
	_log_close.text = Messages.t(LOCALE, "chat.close")
	_chat_close.text = Messages.t(LOCALE, "chat.close")
	_style_flat_button(_chat_close, 20, HORIZONTAL_ALIGNMENT_CENTER)
	_style_flat_button(_chat_pill, 20, HORIZONTAL_ALIGNMENT_CENTER)
	CourtStyle.style_button(_chat_send, "primary")
	CourtStyle.style_input(_chat_input)
	CourtStyle.style_button(_next_round_button, "primary")
	CourtStyle.style_button(_rematch_button, "primary")
	CourtStyle.style_button(_leave_cancel_button, "ghost")
	CourtStyle.style_button(_leave_confirm_button, "danger")
	_round_label_end.add_theme_font_override("font", Paint.hud_font())
	_round_label_end.add_theme_font_size_override("font_size", 32)
	_round_label_end.add_theme_color_override("font_color", Palette.PARCHMENT)
	_round_reason_label.add_theme_font_override("font", Paint.hud_font())
	_round_reason_label.add_theme_font_size_override("font_size", 24)
	_round_reason_label.add_theme_color_override("font_color", Paint.GOLD_BRIGHT)
	_match_label_end.add_theme_font_override("font", Paint.hud_font())
	_match_label_end.add_theme_font_size_override("font_size", 32)
	_match_label_end.add_theme_color_override("font_color", Palette.PARCHMENT)
	_leave_confirm_label.add_theme_font_override("font", Paint.hud_font())
	_leave_confirm_label.add_theme_font_size_override("font_size", 26)
	_leave_confirm_label.add_theme_color_override("font_color", Palette.PARCHMENT)


func _set_static_texts() -> void:
	_leave_button.text = Messages.t(LOCALE, "game.leaveGame")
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


func _seat_positions(ids: Array) -> Array:
	match ids.size():
		1:
			return [Vector2(1560, 330)]
		2:
			return [Vector2(340, 360), Vector2(1580, 360)]
		_:
			return [Vector2(280, 360), Vector2(960, 290), Vector2(1640, 360)]


func _moment_context(_moment) -> Dictionary:
	var seat_positions: Dictionary = {}
	var pile_positions: Dictionary = {}
	var seats: Dictionary = {}
	for id in _seat_nodes:
		var node: Control = _seat_nodes[id]
		if node != null:
			seats[id] = node
		var pos: Vector2 = _seat_centers.get(id, Vector2.ZERO)
		seat_positions[id] = pos
		pile_positions[id] = pos + Vector2(132, 0)
	var self_id := _self_id()
	if self_id != "":
		seats[self_id] = _own_dock
		seat_positions[self_id] = TableLayer.HAND_ANCHOR
		pile_positions[self_id] = TableLayer.OWN_DISCARD
	return {
		"seats": seats,
		"targets": {
			"seat_positions": seat_positions,
			"pile_positions": pile_positions,
			"deck_position": TableLayer.DECK_POS,
			"center": TableLayer.CENTER,
		},
		"view": display_view,
		"self_id": self_id,
		"roster": session.view.roster if session != null and session.view != null else {},
		"locale": LOCALE,
	}


func _refresh_top(view: View.ViewState) -> void:
	_room_label.text = Messages.t(LOCALE, "game.room", {"code": view.room_code})
	_round_label.text = Messages.t(LOCALE, "game.round", {"number": view.round_number})
	_deck_label.text = Messages.t(LOCALE, "game.deck", {"count": view.deck_count})


func _refresh_center(view: View.ViewState) -> void:
	_deck_count.text = str(view.deck_count)
	_deck_count.tooltip_text = Messages.t(LOCALE, "game.deck", {"count": view.deck_count})
	_burned_card.visible = view.burned_count > 0 and view.phase == "round"
	_burned_card.tooltip_text = Messages.t(LOCALE, "game.burned")
	for child in _face_up.get_children():
		_face_up.remove_child(child)
		child.queue_free()
	for card in view.face_up_removed:
		var thumb := _card_texture(card.rank)
		thumb.custom_minimum_size = Vector2(46, 64)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.tooltip_text = Messages.t(LOCALE, "game.faceUp")
		_face_up.add_child(thumb)


func _refresh_seats(view: View.ViewState) -> void:
	var away: Array = session.away if session != null else []
	var others: Array = []
	for player in view.players:
		if player.id != _self_id():
			others.append(player)
	var signature := "%s|%s" % [_self_id(), str(view.phase)]
	for player in view.players:
		signature += "|%s:%s:%s" % [player.id, player.name, str(player.robot)]
	if signature != _seats_signature:
		_seats_signature = signature
		for child in _table_ring.get_children():
			_table_ring.remove_child(child)
			child.queue_free()
		_seat_nodes.clear()
		_seat_labels.clear()
		_seat_away_labels.clear()
		_seat_centers.clear()
		var positions := _seat_positions(others)
		for i in others.size():
			var player: View.PlayerView = others[i]
			var pos: Vector2 = positions[i]
			_seat_centers[player.id] = pos
			var seat := Control.new()
			seat.name = "Seat_%s" % player.id
			seat.set_meta("player_id", player.id)
			seat.mouse_filter = Control.MOUSE_FILTER_STOP
			seat.position = pos - Vector2(150, 150)
			seat.size = Vector2(300, 300)
			seat.tooltip_text = player.name
			seat.gui_input.connect(_on_seat_gui_input.bind(player.id))
			_table_ring.add_child(seat)
			var name_label := Label.new()
			name_label.name = "Name"
			name_label.text = player.name
			name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			name_label.position = Vector2(0, 212)
			name_label.size = Vector2(300, 40)
			name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			name_label.add_theme_font_override("font", Paint.display_font())
			name_label.add_theme_font_size_override("font_size", 30)
			name_label.add_theme_color_override("font_outline_color", Color("#160709"))
			name_label.add_theme_constant_override("outline_size", 6)
			seat.add_child(name_label)
			var away_label := Label.new()
			away_label.name = "Away"
			away_label.text = Messages.t(LOCALE, "table.reconnecting")
			away_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			away_label.position = Vector2(0, 252)
			away_label.size = Vector2(300, 26)
			away_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			away_label.add_theme_font_override("font", Paint.hud_font())
			away_label.add_theme_font_size_override("font_size", 16)
			away_label.add_theme_color_override("font_color", Color("#d98a8a"))
			away_label.add_theme_color_override("font_outline_color", Color("#160709"))
			away_label.add_theme_constant_override("outline_size", 4)
			away_label.visible = false
			seat.add_child(away_label)
			_seat_nodes[player.id] = seat
			_seat_labels[player.id] = name_label
			_seat_away_labels[player.id] = away_label
	_update_seat_visuals(view, away)


func _update_seat_visuals(view: View.ViewState, away: Array) -> void:
	var pending: View.PendingChoice = interaction.my_pending()
	var choosing: bool = pending != null and not interaction.busy
	var selectable: Array = []
	if choosing:
		if interaction.guard_target != "":
			selectable = []
		else:
			for id in pending.targets:
				selectable.append(id)
	var target_id: String = interaction.guard_target
	var turn_id: String = view.current_turn if view.phase == "round" else ""
	var self_id := _self_id()
	for player in view.players:
		var is_self: bool = player.id == self_id
		var dimmed: bool = choosing and not selectable.has(player.id) and player.id != target_id
		var is_lit: bool = (player.id == turn_id) or selectable.has(player.id) or player.id == target_id
		if is_self:
			_own_dock.modulate = Color(1, 1, 1, 0.55 if dimmed else 1.0)
			_own_dock.set_meta("selectable", choosing and selectable.has(player.id))
			if _own_name != null:
				_own_name.add_theme_color_override("font_color", Paint.PARCHMENT_DIM if player.out else (Paint.GOLD_BRIGHT if is_lit else Paint.PARCHMENT))
			continue
		var seat: Control = _seat_nodes.get(player.id)
		if seat == null:
			continue
		seat.modulate = Color(1, 1, 1, 0.55 if dimmed else 1.0)
		seat.set_meta("selectable", choosing and selectable.has(player.id))
		seat.set_meta("protected", player.is_protected)
		seat.set_meta("out", player.out)
		var label: Label = _seat_labels.get(player.id)
		if label != null:
			var col := Paint.GOLD_BRIGHT if is_lit else Paint.PARCHMENT
			if player.out:
				col = Paint.PARCHMENT_DIM
			label.add_theme_color_override("font_color", col)
		var away_label: Label = _seat_away_labels.get(player.id)
		if away_label != null:
			var is_away: bool = away.has(player.id)
			away_label.text = Messages.t(LOCALE, "table.reconnecting") if is_away else ""
			away_label.visible = is_away
	# Painter data.
	var data := {
		"seats": [],
		"deck_count": view.deck_count,
		"phase": view.phase,
		"selection_mode": choosing,
		"target_id": target_id,
		"selectable": selectable,
		"turn_id": turn_id,
		"own_id": self_id,
	}
	for player in view.players:
		var is_self: bool = player.id == self_id
		var pos: Vector2 = TableLayer.OWN_POS if is_self else _seat_centers.get(player.id, Vector2(1560, 330))
		var discs: Array = []
		for card in player.discard_pile:
			discs.append(card.rank)
		var entry := {
			"id": player.id,
			"name": player.name,
			"letter": player.name.substr(0, 1).to_upper() if player.name != "" else "?",
			"robot": player.robot,
			"self": is_self,
			"tokens": player.tokens,
			"tokens_target": view.token_target,
			"protected": player.is_protected,
			"out": player.out,
			"discards": discs,
			"hand_count": player.hand_count,
			"pos": pos,
			"target": player.id == target_id or selectable.has(player.id),
		}
		if is_self:
			data["own"] = entry
		else:
			data["seats"].append(entry)
	_table_layer.set_table(data)


func _refresh_choice(view: View.ViewState) -> void:
	var pending: View.PendingChoice = view.pending_choice
	var hint := ""
	var note := ""
	if pending == null:
		_guard_fan.clear()
		if view.phase == "round" and view.current_turn == _self_id() and interaction.can_play():
			hint = Messages.t(LOCALE, "game.turnPrompt")
	else:
		if pending.player_id != _self_id():
			var chooser := Messages.t(LOCALE, "choice.someone")
			for player in view.players:
				if player.id == pending.player_id:
					chooser = player.name
					break
			hint = Messages.t(LOCALE, "choice.choosing", {"name": chooser})
			_guard_fan.clear()
		else:
			match pending.kind:
				"guard":
					if interaction.guard_target == "":
						hint = Messages.t(LOCALE, "choice.guardTarget")
						note = Messages.t(LOCALE, "choice.guardNote")
						_guard_fan.clear()
					else:
						var target_name := _player_name(interaction.guard_target, view)
						hint = Messages.t(LOCALE, "choice.guardRankName", {"name": target_name})
						note = Messages.t(LOCALE, "choice.guardRankNote")
						_guard_fan.present(pending.named_options, not interaction.busy)
				"priest":
					hint = Messages.t(LOCALE, "choice.priestPrompt")
					_guard_fan.clear()
				"baron":
					hint = Messages.t(LOCALE, "choice.baronPrompt")
					_guard_fan.clear()
				"prince":
					hint = Messages.t(LOCALE, "choice.princePrompt")
					_guard_fan.clear()
				"king":
					hint = Messages.t(LOCALE, "choice.kingPrompt")
					_guard_fan.clear()
	_choice_hint.text = hint
	_choice_hint.visible = hint != ""
	_prompt_note.text = note
	_prompt_note.visible = note != ""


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
		glow_box.set_border_width_all(3)
		glow_box.set_corner_radius_all(14)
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
		width = 1920.0
	var card_w := 220.0
	var spacing := 184.0
	if count > 2:
		spacing = minf(164.0, maxf(104.0, (width - card_w) / maxf(1.0, float(count - 1))))
	var total := card_w + spacing * (count - 1)
	var start_x := (width - total) / 2.0
	for i in count:
		var slot: Control = _hand_slots[i]
		var offset := (i - (count - 1) / 2.0)
		var x := start_x + spacing * i
		var y := 42.0 + absf(offset) * 8.0
		if interaction.selected_index == i:
			y -= 34.0
			slot.z_index = 30
		elif _hovered_index == i and interaction.can_play():
			y -= 16.0
			slot.z_index = 20
		else:
			slot.z_index = i
		slot.position = Vector2(x, y)
		slot.rotation = deg_to_rad(offset * 3.0)
		slot.pivot_offset = Vector2(card_w / 2.0, 158.0)


func _refresh_log_strip(view: View.ViewState) -> void:
	var entry: Variant = null
	var moment = director.current_moment()
	if moment != null and not moment.entries.is_empty():
		entry = moment.entries[moment.entries.size() - 1]
	else:
		entry = LogFormat.latest_log_entry(view.log, session.activity, session.log_arrivals)
	var text := ""
	if entry == null:
		text = Messages.t(LOCALE, "game.logEmpty")
	else:
		var log_entry: View.LogEntry = entry
		text = LogFormat.format_log_entry(view, log_entry, LOCALE, _self_id())
	_caption.text = text
	_caption.visible = text != "" and _choice_hint.text == ""
	_log_strip.text = "❖  %s" % text
	var merged := LogFormat.merge_log(view.log, session.activity, session.log_arrivals)
	for i in _story_old.size():
		var old: Label = _story_old[i]
		var idx := i + 1
		if idx < merged.size():
			var item: LogFormat.MergedEntry = merged[idx]
			old.text = LogFormat.format_log_entry(view, item.entry, LOCALE, _self_id())
		else:
			old.text = ""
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
		label.add_theme_font_override("font", Paint.hud_font())
		label.add_theme_font_size_override("font_size", 22)
		if i == 0:
			label.add_theme_color_override("font_color", Color("#a11d1d"))
		else:
			label.add_theme_color_override("font_color", Color("#2a1a12"))
		_log_list.add_child(label)
	if merged.is_empty():
		var empty := Label.new()
		empty.text = Messages.t(LOCALE, "game.logEmpty")
		empty.add_theme_color_override("font_color", Color("#2a1a12"))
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


func _on_guard_rank_picked(rank: int) -> void:
	_handle_intent(interaction.select_guard_rank(rank))
	_refresh()


func _on_guard_cancel() -> void:
	interaction.cancel()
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
