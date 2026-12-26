## Game table — "Candlelit Parlour" with the Heart hub. Seats ring the top arc
## per player count; the shared kitty (deck, burned card, 2p face-up row,
## count, round) is fixed at the table centre; narration sits in the band
## above it; the story ribbon / unified Chronicle|Chat drawer lives on the
## right; round/match verdicts appear on the felt and leave confirm is a
## parchment letter. English / 简体中文.
extends Control

const View = preload("res://game/view.gd")
const Interaction = preload("res://game/interaction.gd")
const Moments = preload("res://game/moments.gd")
const Director = preload("res://game/table_director.gd")
const LogFormat = preload("res://game/log_format.gd")
const Messages = preload("res://game/messages.gd")
const Cards = preload("res://game/cards.gd")
const Palette = preload("res://theme/palette.gd")
const Paint = preload("res://theme/table_paint.gd")
const CourtStyle = preload("res://theme/court_style.gd")
const TableLayer = preload("res://game/table_layer.gd")
const SeatLayout = preload("res://theme/seat_layout.gd")
const DrawerScript = preload("res://theme/table_drawer.gd")

const CARD_BACK := "res://assets/cards/back-light.png"

var session = null
var audio = null
var interaction = Interaction.new()
var director = null
var story_state = Moments.initial_state()
var display_view: View.ViewState = null
var _initialized := false
var _seats_signature := ""
var _hand_signature := ""
var _hand_tw: Tween = null
var _moment_hub_hidden := false
var _hand_slots: Array = []
var _seat_nodes: Dictionary = {}
var _seat_labels: Dictionary = {}
var _seat_away_labels: Dictionary = {}
var _seat_centers: Dictionary = {}
var _seen_log_id := 0
var _story_room := ""
var _refreshing := false
var _needs_refresh := false
var _drawer_tab := ""
var _error_text := ""
var _error_generation := 0
var _last_locale := ""
var _story_empty := false
var _round_verdict_key := ""
var _match_verdict_key := ""

var _table_layer: Control
var _round_label: Label
var _deck_count: Label
var _burned_card: TextureRect
var _burned_caption: Label
var _face_up: HBoxContainer
var _face_up_caption: Label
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
var _chat_toggle: Control
var _leave_button: Control
var _reconnect_banner: Label
var _error_banner: Button
var _moment_layer: Control
var _drawer: Control
var _round_overlay: Control
var _round_label_end: Label
var _round_reason_label: Label
var _next_round_button: Control
var _match_overlay: Control
var _match_label_end: Label
var _match_rematch_label: Label
var _rematch_button: Control
var _leave_overlay: Control
var _leave_confirm_label: Label
var _leave_cancel_button: Control
var _leave_confirm_button: Control

func _ready() -> void:
	_ensure_initialized()

func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_table_layer = %TableLayer
	_round_label = %RoundLabel
	_deck_count = %DeckCount
	_burned_card = %BurnedCard
	_burned_caption = %BurnedCaption
	_face_up = %FaceUpRemoved
	_face_up_caption = %FaceUpCaption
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
	_chat_toggle = %ChatToggle
	_leave_button = %LeaveButton
	_reconnect_banner = %ReconnectBanner
	_error_banner = %ErrorBanner
	_moment_layer = %MomentLayer
	_drawer = %Drawer
	_round_overlay = %RoundEndOverlay
	_round_label_end = %RoundEndLabel
	_round_reason_label = %RoundReasonLabel
	_next_round_button = %NextRoundButton
	_match_overlay = %MatchEndOverlay
	_match_label_end = %MatchEndLabel
	_match_rematch_label = %MatchRematchLabel
	_rematch_button = %RematchButton
	_leave_overlay = %LeaveOverlay
	_leave_confirm_label = %LeaveConfirmLabel
	_leave_cancel_button = %LeaveCancelButton
	_leave_confirm_button = %LeaveConfirmButton
	_burned_card.pivot_offset = Vector2(29, 42)
	_burned_card.rotation = 0.08
	director = Director.new()
	director.name = "TableDirector"
	add_child(director)
	director.stage = _moment_layer
	director.context_provider = Callable(self, "_moment_context")
	director.moment_started.connect(_on_moment_started)
	director.moment_finished.connect(func(_m): _on_story_changed())
	director.drained.connect(_on_story_changed)
	_leave_button.pressed.connect(_on_leave_pressed)
	_chat_toggle.pressed.connect(_on_chat_toggle_pressed)
	_own_dock.gui_input.connect(_on_seat_gui_input.bind("__self__"))
	_own_dock.mouse_filter = Control.MOUSE_FILTER_STOP
	_own_dock.set_meta("player_id", "__self__")
	_hand_fan.resized.connect(_layout_hand)
	_log_strip.pressed.connect(_open_story_drawer)
	_error_banner.pressed.connect(_dismiss_error)
	_next_round_button.pressed.connect(_on_next_round)
	_rematch_button.pressed.connect(_on_rematch)
	_leave_cancel_button.pressed.connect(_close_leave)
	_leave_confirm_button.pressed.connect(_confirm_leave)
	_guard_fan.rank_picked.connect(_on_guard_rank_picked)
	_guard_fan.cancel_requested.connect(_on_guard_cancel)
	# Unified right-hand drawer
	_drawer.closed.connect(_close_drawer)
	_drawer.tab_selected.connect(_on_drawer_tab_selected)
	_drawer.chat_submitted.connect(_on_chat_submitted)
	_drawer.visible = false
	_drawer.set_tabs(["story", "chat"], "story")
	_style_surfaces()
	if session != null:
		_refresh()

func bind(p_session, p_audio = null) -> void:
	_ensure_initialized()
	if session != null and session.changed.is_connected(_refresh):
		session.changed.disconnect(_refresh)
	session = p_session
	audio = p_audio
	if session == null:
		return
	session.changed.connect(_refresh)
	_refresh()

func _style_surfaces() -> void:
	for label in [_round_label, _burned_caption, _face_up_caption, _reconnect_banner]:
		label.add_theme_font_override("font", Paint.hud_font())
	_round_label.add_theme_font_size_override("font_size", 19)
	_round_label.add_theme_color_override("font_color", Palette.GOLD)
	_round_label.add_theme_color_override("font_outline_color", Color("#160709"))
	_round_label.add_theme_constant_override("outline_size", 4)
	_burned_caption.add_theme_font_size_override("font_size", 15)
	_burned_caption.add_theme_color_override("font_color", Paint.PARCHMENT_DIM)
	_burned_caption.add_theme_color_override("font_outline_color", Color("#160709"))
	_burned_caption.add_theme_constant_override("outline_size", 4)
	_face_up_caption.add_theme_font_size_override("font_size", 15)
	_face_up_caption.add_theme_color_override("font_color", Paint.PARCHMENT_DIM)
	_face_up_caption.add_theme_color_override("font_outline_color", Color("#160709"))
	_face_up_caption.add_theme_constant_override("outline_size", 4)
	_deck_count.add_theme_font_override("font", Paint.display_font())
	_deck_count.add_theme_font_size_override("font_size", 46)
	_deck_count.add_theme_color_override("font_color", Paint.GOLD_BRIGHT)
	_deck_count.add_theme_color_override("font_outline_color", Color("#160709"))
	_deck_count.add_theme_constant_override("outline_size", 7)
	_own_name.add_theme_font_override("font", Paint.display_font())
	_own_name.add_theme_font_size_override("font_size", 26)
	_own_name.add_theme_color_override("font_color", Paint.GOLD_BRIGHT)
	_own_name.add_theme_color_override("font_outline_color", Color("#160709"))
	_own_name.add_theme_constant_override("outline_size", 6)
	_caption.add_theme_font_override("font", Paint.hud_font())
	_caption.add_theme_font_size_override("font_size", 29)
	_caption.add_theme_color_override("font_color", Paint.PARCHMENT)
	_caption.add_theme_color_override("font_outline_color", Color("#160709"))
	_caption.add_theme_constant_override("outline_size", 8)
	_choice_hint.add_theme_font_override("font", Paint.hud_font())
	_choice_hint.add_theme_font_size_override("font_size", 28)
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
	_reconnect_banner.add_theme_font_size_override("font_size", 20)
	_reconnect_banner.add_theme_color_override("font_color", Paint.GOLD_BRIGHT)
	_reconnect_banner.add_theme_color_override("font_outline_color", Color("#160709"))
	_reconnect_banner.add_theme_constant_override("outline_size", 5)
	# Story ribbon: the newest line is the clickable target for the drawer.
	_style_flat_button(_log_strip, 21, HORIZONTAL_ALIGNMENT_LEFT)
	_log_strip.add_theme_color_override("font_color", Paint.PARCHMENT)
	_log_strip.add_theme_color_override("font_outline_color", Color("#160709"))
	_log_strip.add_theme_constant_override("outline_size", 5)
	_log_strip.tooltip_text = Messages.t("en", "game.openLog")
	for i in _story_old.size():
		var old: Label = _story_old[i]
		old.add_theme_font_override("font", Paint.hud_font())
		old.add_theme_font_size_override("font_size", 16)
		old.add_theme_color_override("font_color", Paint.PARCHMENT_DIM)
		old.add_theme_color_override("font_outline_color", Color("#160709"))
		old.add_theme_constant_override("outline_size", 4)
		old.modulate = Color(1, 1, 1, 0.78 - i * 0.18)
	# Error banner
	_error_banner.flat = true
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		_error_banner.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_error_banner.add_theme_font_override("font", Paint.hud_font())
	_error_banner.add_theme_font_size_override("font_size", 21)
	_error_banner.add_theme_color_override("font_color", Color("#ffd9d9"))
	_error_banner.add_theme_color_override("font_hover_color", Color("#ffffff"))
	_error_banner.add_theme_color_override("font_pressed_color", Color("#ffffff"))
	_error_banner.add_theme_color_override("font_focus_color", Color("#ffffff"))
	_error_banner.add_theme_color_override("font_outline_color", Color("#160709"))
	_error_banner.add_theme_constant_override("outline_size", 5)
	# Verdict overlays
	_round_label_end.add_theme_font_override("font", Paint.display_font())
	_round_label_end.add_theme_font_size_override("font_size", 48)
	_round_label_end.add_theme_color_override("font_color", Paint.PARCHMENT)
	_round_label_end.add_theme_color_override("font_outline_color", Color("#160709"))
	_round_label_end.add_theme_constant_override("outline_size", 8)
	_round_reason_label.add_theme_font_override("font", Paint.hud_font())
	_round_reason_label.add_theme_font_size_override("font_size", 26)
	_round_reason_label.add_theme_color_override("font_color", Paint.GOLD_BRIGHT)
	_round_reason_label.add_theme_color_override("font_outline_color", Color("#160709"))
	_round_reason_label.add_theme_constant_override("outline_size", 6)
	_match_label_end.add_theme_font_override("font", Paint.display_font())
	_match_label_end.add_theme_font_size_override("font_size", 48)
	_match_label_end.add_theme_color_override("font_color", Paint.PARCHMENT)
	_match_label_end.add_theme_color_override("font_outline_color", Color("#160709"))
	_match_label_end.add_theme_constant_override("outline_size", 8)
	_match_rematch_label.add_theme_font_override("font", Paint.hud_font())
	_match_rematch_label.add_theme_font_size_override("font_size", 25)
	_match_rematch_label.add_theme_color_override("font_color", Paint.GOLD_BRIGHT)
	_match_rematch_label.add_theme_color_override("font_outline_color", Color("#160709"))
	_match_rematch_label.add_theme_constant_override("outline_size", 6)
	_leave_confirm_label.add_theme_font_override("font", Paint.hud_font())
	_leave_confirm_label.add_theme_font_size_override("font_size", 30)
	_leave_confirm_label.add_theme_color_override("font_color", Paint.INK)

func _style_flat_button(button: Button, font_size: int, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = align
	button.add_theme_font_override("font", Paint.hud_font())
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Paint.PARCHMENT_DIM)
	button.add_theme_color_override("font_hover_color", Paint.GOLD_BRIGHT)
	button.add_theme_color_override("font_pressed_color", Palette.GOLD)
	button.add_theme_color_override("font_focus_color", Paint.GOLD_BRIGHT)
	for state_name in ["normal", "hover", "pressed", "focus", "disabled"]:
		button.add_theme_stylebox_override(state_name, StyleBoxEmpty.new())

func _loc() -> String:
	return session.locale if session != null else "en"

func _refresh_texts(loc: String) -> void:
	_chat_toggle.configure(Messages.t(loc, "chat.title"), 21, "hud", Palette.GOLD, true)
	_leave_button.configure(Messages.t(loc, "game.leaveGame"), 21, "hud", Color("#d98a8a"), true, Color("#ffd9d9"))
	_empty_hand.text = Messages.t(loc, "game.emptyHand")
	_burned_caption.text = Messages.t(loc, "game.burnedShort")
	_face_up_caption.text = Messages.t(loc, "game.faceUp")
	_log_strip.tooltip_text = Messages.t(loc, "game.openLog")
	_next_round_button.configure(Messages.t(loc, "game.startNextRound"), 30, 24.0)
	_rematch_button.configure(Messages.t(loc, "game.rematch"), 30, 24.0)
	_leave_confirm_button.configure(Messages.t(loc, "game.leaveGame"), 30, 24.0)
	_leave_cancel_button.configure(Messages.t(loc, "chat.close"), 22, "hud", Paint.INK_SEPIA, false, Paint.INK_RED)
	_leave_cancel_button.underline_hover = false
	_leave_confirm_label.text = Messages.t(loc, "common.leaveConfirm")
	_restyle_seat_labels(loc)
	_layout_top_controls()
	_center_seal_button(_next_round_button, 960.0, 604.0)
	_center_seal_button(_rematch_button, 960.0, 604.0)
	_center_seal_button(_leave_confirm_button, 960.0, 660.0)
	_layout_leave_cancel()

func _layout_top_controls() -> void:
	var ls: Vector2 = _leave_button.get_minimum_size()
	var cs: Vector2 = _chat_toggle.get_minimum_size()
	_leave_button.size = ls
	_leave_button.position = Vector2(1876.0 - ls.x, 48.0 - ls.y * 0.5)
	_chat_toggle.size = cs
	_chat_toggle.position = Vector2(_leave_button.position.x - 26.0 - cs.x, 48.0 - cs.y * 0.5)

func _center_seal_button(btn: Control, cx: float, cy: float) -> void:
	var s: Vector2 = btn.get_minimum_size()
	btn.size = s
	btn.position = Vector2(cx - s.x * 0.5, cy - s.y * 0.5)

func _layout_leave_cancel() -> void:
	var s: Vector2 = _leave_cancel_button.get_minimum_size()
	_leave_cancel_button.size = s
	# top-right ink inscription on the parchment letter (x 590..1330, y 264..584)
	_leave_cancel_button.position = Vector2(1330.0 - 34.0 - s.x, 264.0 + 20.0)

func _restyle_seat_labels(loc: String) -> void:
	for id in _seat_away_labels.keys():
		var label: Label = _seat_away_labels[id]
		label.add_theme_font_override("font", Paint.hud_font())
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", Color("#d98a8a"))
		label.add_theme_color_override("font_outline_color", Color("#160709"))
		label.add_theme_constant_override("outline_size", 4)
	# Away text is refreshed per frame with the locale in _update_seat_visuals.

# ---------------------------------------------------------------------------
# Story pipeline + rendering
# ---------------------------------------------------------------------------

func _current_view():
	if session == null:
		return null
	return session.view

func _self_id() -> String:
	return session.self_id if session != null else ""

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
	var loc: String = session.locale
	if loc != _last_locale:
		_last_locale = loc
		_refresh_texts(loc)
	director.reduced_motion = session.reduced_motion
	director.speed_scale = session.narration_speed
	director.view = view
	director.self_id = _self_id()
	director.roster = view.roster
	director.locale = loc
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
	_refresh_chat_ui()
	_refresh_drawer_content(view)
	_refresh_overlays(view)
	_refresh_error()
	_refresh_reconnect()
	_apply_view_chrome()
	_refreshing = false
	if _needs_refresh:
		_needs_refresh = false
		_refresh()

func _advance_story(view: View.ViewState) -> void:
	if view.room_code != _story_room:
		_story_room = view.room_code
		_seen_log_id = Moments.max_log_id(view.log)
		story_state = Moments.initial_state()
		_round_verdict_key = ""
		_match_verdict_key = ""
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
	_round_verdict_key = ""
	_match_verdict_key = ""
	display_view = null
	if audio != null:
		audio.stop_cues()
	if director != null:
		director.clear()

func _reset_screen() -> void:
	_seats_signature = ""
	_hand_signature = ""
	_moment_hub_hidden = false
	_drawer_tab = ""
	_drawer.visible = false
	_leave_overlay.visible = false
	_round_overlay.visible = false
	_match_overlay.visible = false
	_error_banner.visible = false

func _on_story_changed() -> void:
	if _refreshing:
		_needs_refresh = true
		return
	_refresh()

## Sound follows each narrated card beat. Reduce motion drains a whole burst of
## moments in one frame, so action cues are suppressed there (verdict stings
## still play from the overlay path).
func _on_moment_started(moment) -> void:
	if audio != null and session != null and not session.reduced_motion:
		audio.play_moment(str(moment.kind))
	_on_story_changed()

func _seat_positions(others: Array) -> Array:
	var count := others.size() + 1
	var positions: Array = SeatLayout.SEAT_POS.get(count, SeatLayout.SEAT_POS[2])
	var out: Array = []
	for i in others.size():
		out.append(positions[i])
	return out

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
	# A snapshot of the displayed (lagged) view for this moment: a draw moment
	# still holds its draw, so the hand is the pre-draw hand and the landing
	# slot is the new card's slot.
	var shown: View.ViewState = display_view
	var current = _current_view()
	if current != null:
		shown = _lagged_view(current)
	var hand_positions: Dictionary = {}
	if shown != null:
		for player in shown.players:
			if player.id == self_id:
				continue
			var p: Vector2 = seat_positions.get(player.id, TableLayer.CENTER)
			hand_positions[player.id] = p + Vector2(-132, -28)
	if self_id != "" and shown != null:
		var count: int = shown.hand.size() + 1
		var landing: Dictionary = _hand_slot_math(shown.hand.size(), count)
		hand_positions[self_id] = landing["center"]
	elif self_id != "":
		hand_positions[self_id] = TableLayer.HAND_ANCHOR
	return {
		"seats": seats,
		"targets": {
			"seat_positions": seat_positions,
			"pile_positions": pile_positions,
			"deck_position": TableLayer.DECK_POS,
			"center": TableLayer.CENTER,
			"own_position": TableLayer.OWN_POS,
			"hand_positions": hand_positions,
		},
		"view": shown if shown != null else display_view,
		"self_id": self_id,
		"roster": session.view.roster if session != null and session.view != null else {},
		"locale": _loc(),
		"set_hub_hidden": Callable(self, "_set_hub_hidden"),
	}


## Action C (ADR-0016): a moment's hub sentence owns the hub while it plays —
## hide the deck stack, count, round, burned card and face-up removals.
func _set_hub_hidden(hidden: bool) -> void:
	if _moment_hub_hidden == hidden:
		return
	_moment_hub_hidden = hidden
	if _refreshing:
		_needs_refresh = true
	elif _table_layer != null:
		_refresh()

func _refresh_top(view: View.ViewState) -> void:
	var loc := _loc()
	_round_label.text = Messages.t(loc, "game.round", {"number": view.round_number})
	_deck_count.text = str(view.deck_count)
	_deck_count.tooltip_text = Messages.t(loc, "game.deck", {"count": view.deck_count})

func _refresh_center(view: View.ViewState) -> void:
	var loc := _loc()
	_deck_count.text = str(view.deck_count)
	_deck_count.tooltip_text = Messages.t(loc, "game.deck", {"count": view.deck_count})
	var burned_visible: bool = view.burned_count > 0 and view.phase == "round"
	_burned_card.visible = burned_visible
	_burned_card.tooltip_text = Messages.t(loc, "game.burned")
	_burned_caption.visible = burned_visible
	_burned_caption.text = Messages.t(loc, "game.burnedShort")
	for child in _face_up.get_children():
		_face_up.remove_child(child)
		child.queue_free()
	for card in view.face_up_removed:
		var thumb := _card_texture(card.rank)
		thumb.custom_minimum_size = Vector2(46, 64)
		thumb.size = Vector2(46, 64)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		thumb.tooltip_text = Messages.t(loc, "game.faceUp")
		_face_up.add_child(thumb)
	_face_up.visible = not view.face_up_removed.is_empty()
	_face_up_caption.visible = not view.face_up_removed.is_empty()
	_face_up_caption.text = Messages.t(loc, "game.faceUp")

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
			name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			name_label.position = Vector2(0, 208)
			name_label.size = Vector2(300, 44)
			name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			name_label.add_theme_font_override("font", Paint.display_font())
			name_label.add_theme_font_size_override("font_size", 30)
			name_label.add_theme_color_override("font_outline_color", Color("#160709"))
			name_label.add_theme_constant_override("outline_size", 6)
			seat.add_child(name_label)
			var away_label := Label.new()
			away_label.name = "Away"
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
	var loc := _loc()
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
				_own_name.text = player.name if player.name != "" else Messages.t(loc, "common.you")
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
			away_label.text = Messages.t(loc, "table.reconnecting") if is_away else ""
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
		var pos: Vector2 = TableLayer.OWN_POS if is_self else _seat_centers.get(player.id, Vector2(960, 190))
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
	var loc := _loc()
	var pending: View.PendingChoice = view.pending_choice
	var hint := ""
	var note := ""
	if pending == null:
		_guard_fan.clear()
		if view.phase == "round" and view.current_turn == _self_id() and interaction.can_play():
			hint = Messages.t(loc, "game.turnPrompt")
	else:
		if pending.player_id != _self_id():
			var chooser := Messages.t(loc, "choice.someone")
			for player in view.players:
				if player.id == pending.player_id:
					chooser = player.name
					break
			hint = Messages.t(loc, "choice.choosing", {"name": chooser})
			_guard_fan.clear()
		else:
			match pending.kind:
				"guard":
					if interaction.guard_target == "":
						hint = Messages.t(loc, "choice.guardTarget")
						note = Messages.t(loc, "choice.guardNote")
						_guard_fan.clear()
					else:
						var target_name := _player_name(interaction.guard_target, view)
						hint = Messages.t(loc, "choice.guardRankName", {"name": target_name})
						note = Messages.t(loc, "choice.guardRankNote")
						_guard_fan.present(pending.named_options, not interaction.busy)
				"priest":
					hint = Messages.t(loc, "choice.priestPrompt")
					_guard_fan.clear()
				"baron":
					hint = Messages.t(loc, "choice.baronPrompt")
					_guard_fan.clear()
				"prince":
					hint = Messages.t(loc, "choice.princePrompt")
					_guard_fan.clear()
				"king":
					hint = Messages.t(loc, "choice.kingPrompt")
					_guard_fan.clear()
	_choice_hint.text = hint
	_choice_hint.visible = hint != ""
	_prompt_note.text = note
	_prompt_note.visible = note != ""

func _refresh_hand(view: View.ViewState) -> void:
	var loc := _loc()
	var hand_key := View.hand_signature(view.hand)
	hand_key += "|%s|%s|%s|%s|%s" % [str(interaction.selected_index), str(interaction.can_play()), str(interaction.busy), interaction.guard_target, loc]
	if hand_key == _hand_signature:
		_layout_hand()
		return
	_hand_signature = hand_key
	var old_slots: Array = []
	for old in _hand_slots:
		if is_instance_valid(old):
			old_slots.append({"sig": str(old.get_meta("card_sig", "")), "pos": old.position, "rot": old.rotation})
	for child in _hand_fan.get_children():
		_hand_fan.remove_child(child)
		child.queue_free()
	_hand_slots.clear()
	_hovered_index = -1
	_empty_hand.visible = view.hand.size() == 0
	for i in view.hand.size():
		var card: View.Card = view.hand[i]
		var slot := _make_hand_card(card, i, interaction.selected_index == i)
		slot.set_meta("card_sig", "%d:%s" % [card.rank, card.name])
		_hand_fan.add_child(slot)
		_hand_slots.append(slot)
	_layout_hand()
	_animate_hand_shift(old_slots)


## Draw A aftermath: when the hand grows by the drawn card, the existing cards
## slide aside to make room for it (the new card lands at its slot).
func _animate_hand_shift(old_slots: Array) -> void:
	if old_slots.is_empty() or _hand_slots.size() != old_slots.size() + 1:
		return
	for i in old_slots.size():
		if str(old_slots[i]["sig"]) != str(_hand_slots[i].get_meta("card_sig", "")):
			return
	var targets: Array = []
	for slot in _hand_slots:
		var node: Control = slot
		targets.append({"pos": node.position, "rot": node.rotation})
	for i in old_slots.size():
		var node: Control = _hand_slots[i]
		node.position = old_slots[i]["pos"]
		node.rotation = float(old_slots[i]["rot"])
	_hand_tw = create_tween()
	_hand_tw.set_parallel(true)
	for i in old_slots.size():
		var node: Control = _hand_slots[i]
		_hand_tw.tween_property(node, "position", targets[i]["pos"], 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_hand_tw.tween_property(node, "rotation", float(targets[i]["rot"]), 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _make_hand_card(card: View.Card, index: int, selected: bool) -> Control:
	var loc := _loc()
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
		glow_box.border_color = Paint.GOLD_BRIGHT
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
	button.tooltip_text = Cards.card_name(card.rank, loc)
	button.gui_input.connect(_on_card_gui_input.bind(index))
	button.mouse_entered.connect(_on_card_hover.bind(index, true))
	button.mouse_exited.connect(_on_card_hover.bind(index, false))
	slot.add_child(button)
	var caption := Label.new()
	caption.name = "Caption"
	caption.text = Cards.card_name(card.rank, loc)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.position = Vector2(0, card_h - 36)
	caption.size = Vector2(card_w, 28)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_override("font", Paint.hud_font())
	caption.add_theme_font_size_override("font_size", 20)
	caption.add_theme_color_override("font_color", Palette.PARCHMENT)
	caption.add_theme_color_override("font_outline_color", Color("#140608"))
	caption.add_theme_constant_override("outline_size", 6)
	caption.visible = false
	slot.add_child(caption)
	if selected:
		slot.modulate = Color(1.06, 1.06, 1.06)
	return slot

func _card_texture(rank: int) -> TextureRect:
	var rect := TextureRect.new()
	var path := "res://assets/cards/%d.png" % rank
	if rank >= 1 and rank <= 8 and ResourceLoader.exists(path):
		rect.texture = load(path)
	else:
		rect.texture = load(CARD_BACK)
	return rect

## Hand slot geometry for `count` cards (offset relative to HandFan, global
## centre for moment targets). Mirrors the production fan layout.
func _hand_slot_math(index: int, count: int) -> Dictionary:
	var width := _hand_fan.size.x if _hand_fan != null else 1920.0
	if width <= 0.0:
		width = 1920.0
	var card_w := 220.0
	var spacing := 192.0
	if count > 2:
		spacing = minf(164.0, maxf(104.0, (width - card_w) / maxf(1.0, float(count - 1))))
	var total := card_w + spacing * (count - 1)
	var start_x := (width - total) / 2.0
	var offset := float(index) - float(count - 1) * 0.5
	var x := start_x + spacing * float(index)
	var y := 42.0 + absf(offset) * 8.0
	return {
		"offset": Vector2(x, y),
		"rot": deg_to_rad(offset * 3.0),
		"center": Vector2(x + card_w * 0.5, 680.0 + y + 158.0),
	}


func _layout_hand() -> void:
	if _hand_tw != null and _hand_tw.is_valid():
		_hand_tw.kill()
	_hand_tw = null
	var count := _hand_slots.size()
	if count == 0:
		return
	for i in count:
		var slot: Control = _hand_slots[i]
		var math := _hand_slot_math(i, count)
		var pos: Vector2 = math["offset"]
		if interaction.selected_index == i:
			pos.y -= 34.0
			slot.z_index = 30
		elif _hovered_index == i and interaction.can_play():
			pos.y -= 16.0
			slot.z_index = 20
		else:
			slot.z_index = i
		slot.position = pos
		slot.rotation = float(math["rot"])
		slot.pivot_offset = Vector2(110.0, 158.0)

func _refresh_log_strip(view: View.ViewState) -> void:
	var loc := _loc()
	var self_id := _self_id()
	var entry: Variant = null
	var moment = director.current_moment()
	var in_moment: bool = moment != null and not moment.entries.is_empty()
	if in_moment:
		entry = moment.entries[moment.entries.size() - 1]
	else:
		entry = LogFormat.latest_log_entry(view.log, session.activity, session.log_arrivals)
	var text := ""
	if entry == null:
		text = Messages.t(loc, "game.logEmpty")
	else:
		var log_entry: View.LogEntry = entry
		text = LogFormat.format_log_entry(view, log_entry, loc, self_id)
	# While a moment plays, the moment scene owns the narration band caption
	# (it changes captions mid-beat: accuse -> verdict -> out).
	_caption.text = "" if in_moment else text
	_caption.visible = not in_moment and _caption.text != "" and _choice_hint.text == ""
	_log_strip.text = text
	var merged := LogFormat.merge_log(view.log, session.activity, session.log_arrivals)
	_story_empty = merged.is_empty()
	for i in _story_old.size():
		var old: Label = _story_old[i]
		var idx := i + 1
		if idx < merged.size():
			var item: LogFormat.MergedEntry = merged[idx]
			old.text = LogFormat.format_log_entry(view, item.entry, loc, self_id)
		else:
			old.text = ""

func _drawer_story_lines(view: View.ViewState) -> Array:
	var loc := _loc()
	var self_id := _self_id()
	var out: Array = []
	var merged := LogFormat.merge_log(view.log, session.activity, session.log_arrivals)
	for item in merged:
		var m: LogFormat.MergedEntry = item
		out.append(LogFormat.format_log_entry(view, m.entry, loc, self_id))
	return out

func _refresh_drawer_content(view: View.ViewState) -> void:
	if _drawer == null:
		return
	var story: Array = []
	if view != null:
		story = _drawer_story_lines(view)
	_drawer.refresh(story, session.chat if session != null else [], _loc(), _self_id())

func _refresh_chat_ui() -> void:
	if session == null:
		return
	var chat_open: bool = _drawer != null and _drawer.visible and _drawer.active == "chat"
	_chat_toggle.dot = not session.chat.is_empty() and not chat_open

# ---------------------------------------------------------------------------
# Drawer
# ---------------------------------------------------------------------------

func _open_story_drawer() -> void:
	_open_drawer("story")

func _open_drawer(tab: String) -> void:
	if session == null or session.view == null:
		return
	_drawer_tab = tab
	_drawer.set_tabs(["story", "chat"], tab)
	_refresh_drawer_content(session.view)
	_apply_drawer_layout()
	_refresh_chat_ui()
	if tab == "chat":
		_drawer.focus_chat_input()

func _close_drawer() -> void:
	if _drawer == null:
		return
	_drawer_tab = ""
	_apply_drawer_layout()
	_refresh_chat_ui()

func _on_drawer_tab_selected(tab: String) -> void:
	_drawer_tab = tab
	_apply_drawer_layout()
	_refresh_chat_ui()
	if tab == "chat":
		_drawer.focus_chat_input()

func _on_chat_submitted(text: String) -> void:
	if session != null:
		session.send_chat(text)

func _on_chat_toggle_pressed() -> void:
	if _drawer.visible and _drawer.active == "chat":
		_close_drawer()
	else:
		_open_drawer("chat")

func _apply_drawer_layout() -> void:
	var open: bool = _drawer_tab != ""
	if open:
		_caption.position = Vector2(96, 322)
		_caption.size = Vector2(1150, 96)
		_choice_hint.position = Vector2(80, 322)
		_choice_hint.size = Vector2(1180, 48)
		_prompt_note.position = Vector2(100, 374)
		_prompt_note.size = Vector2(1140, 36)
	else:
		_caption.position = Vector2(380, 322)
		_caption.size = Vector2(1160, 96)
		_choice_hint.position = Vector2(280, 322)
		_choice_hint.size = Vector2(1360, 48)
		_prompt_note.position = Vector2(340, 374)
		_prompt_note.size = Vector2(1240, 36)
	_apply_view_chrome()

## Show/hide table chrome for the two overlays states: the right-hand drawer
## and the verdict overlays (verdicts leave a clean table: seats + hand only).
func _apply_view_chrome() -> void:
	var overlay_active: bool = _round_overlay.visible or _match_overlay.visible or _leave_overlay.visible
	var hub_hidden: bool = overlay_active or _moment_hub_hidden
	var drawer_open: bool = _drawer_tab != "" and not overlay_active
	_drawer.visible = drawer_open
	_table_layer.hide_hub = hub_hidden
	_deck_count.visible = not hub_hidden
	_round_label.visible = not hub_hidden
	_burned_card.visible = not hub_hidden and _burned_card.visible
	_burned_caption.visible = not hub_hidden and _burned_caption.visible
	_face_up.visible = not hub_hidden and _face_up.visible
	_face_up_caption.visible = not hub_hidden and _face_up_caption.visible
	for node in [_log_strip, _story_old[0], _story_old[1], _story_old[2]]:
		node.visible = not overlay_active and not drawer_open and not _story_empty
	_chat_toggle.visible = not overlay_active and not drawer_open
	_leave_button.visible = not overlay_active and not drawer_open
	_caption.visible = _caption.visible and not overlay_active
	_choice_hint.visible = _choice_hint.visible and not overlay_active
	_prompt_note.visible = _prompt_note.visible and not overlay_active

# ---------------------------------------------------------------------------
# Overlays / errors / reconnect
# ---------------------------------------------------------------------------

func _player_name(id: String, view: View.ViewState) -> String:
	if id == _self_id():
		return Messages.t(_loc(), "common.you")
	return str(view.roster.get(id, id))

func _refresh_overlays(view: View.ViewState) -> void:
	var loc := _loc()
	var busy: bool = director.is_busy()
	if view.phase == "round" or view.phase == "lobby":
		if _round_verdict_key != "" or _match_verdict_key != "":
			if audio != null:
				audio.stop_cues()
		_round_verdict_key = ""
		_match_verdict_key = ""
	var show_round: bool = view.phase == "roundEnded" and not busy and not _leave_overlay.visible
	_round_overlay.visible = show_round
	if show_round:
		var round_key := str(view.round_number)
		if round_key != _round_verdict_key:
			_round_verdict_key = round_key
			if audio != null:
				audio.stop_cues()
				audio.play_verdict("roundEnded", view.round_winner_ids.has(_self_id()))
		var names: Array = []
		for winner_id in view.round_winner_ids:
			names.append(_player_name(winner_id, view))
		var joined := Messages.join_localized_list(names, loc)
		_round_label_end.text = "%s %s" % [joined, Messages.t(loc, "game.roundWonTail")]
		var reason := ""
		for i in range(view.log.size() - 1, -1, -1):
			var entry: View.LogEntry = view.log[i]
			if entry.kind == "round":
				reason = str(entry.params.get("reason", ""))
				break
		if reason == "last-standing":
			_round_reason_label.text = Messages.t(loc, "game.roundReason.lastStanding")
		elif reason == "highest-hand":
			_round_reason_label.text = Messages.t(loc, "game.roundReason.highestHand")
		else:
			_round_reason_label.text = ""
		_round_reason_label.visible = _round_reason_label.text != ""
		_next_round_button.disabled = session.status != "open"
	var show_match: bool = view.phase == "matchEnded" and view.match_winner_id != null and not busy and not _leave_overlay.visible
	_match_overlay.visible = show_match
	if show_match:
		if _match_verdict_key == "":
			_match_verdict_key = "shown"
			if audio != null:
				audio.stop_cues()
				audio.play_verdict("matchEnded", str(view.match_winner_id) == _self_id())
		var winner_name := _player_name(str(view.match_winner_id), view)
		_match_label_end.text = Messages.t(loc, "game.matchWon", {"name": winner_name})
		_match_rematch_label.text = Messages.t(loc, "game.matchRematch", {"count": view.token_target})
		_rematch_button.disabled = session.status != "open"

func _refresh_reconnect() -> void:
	var show: bool = session.reconnecting or (session.status != "open" and session.view != null)
	_reconnect_banner.visible = show
	_reconnect_banner.text = Messages.t(_loc(), "lobby.reconnecting")

func _refresh_error() -> void:
	var text: String = Messages.error_text(_loc(), session.error, session.connection_error)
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
	_refresh()

func _close_leave() -> void:
	_leave_overlay.visible = false
	_refresh()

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

func _chat_typing() -> bool:
	return _drawer != null and _drawer.visible and _drawer.chat_input_focused()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if _leave_overlay.visible:
				_close_leave()
			elif _drawer.visible:
				_close_drawer()
			else:
				interaction.cancel()
				_refresh()
			if is_inside_tree():
				get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			if _leave_overlay.visible or _chat_typing():
				return
			_handle_intent(interaction.confirm())
			_refresh()
			if is_inside_tree():
				get_viewport().set_input_as_handled()
