## Base contract for reusable moment scenes (tickets 06 + 13, ADR-0014 /
## ADR-0016).
##
## Every moment `.tscn` extends this Control and owns one authored card moment.
## The director calls `play(context)` and waits for `finished`;
## `finish_now()` is the shared instant-completion path used by click/Space
## skip and reduced motion.
##
## Grammar (ADR-0016):
##  - **Action C — hub sentence** is the prelude of every card action
##    (`play`, `discard`, `peek`, `guard`, `baron`, `prince`, `king`): the
##    played card flies from the actor's hand to the hub and an inscription
##    reads `<Actor> [card] → <Target>` (or `HERSELF` / `FORCED` / `OUT` /
##    `no target`) while the effect resolves; the card then settles in its
##    owner's discard pile.
##  - **Guard A**: the named card appears at the accused seat, the accused
##    card back flies to meet it and flips only on a hit; a miss dims/tilts
##    the claim.
##  - **Baron B**: the winner's seat glows, the loser's revealed card flips
##    beside the loser's seat and the verdict caption sits at the point of
##    impact. Only the public revealed loser card is ever shown (never the
##    winner's hidden hand); a tie reveals nothing.
##  - **Elimination B — candle dies**: warm glow fades, medallion dims, hand
##    fan vanishes, smoke rises, OUT wax seal lands, name greys.
##  - **Draw A — hold & land**: the drawn card flies deck→hand slot, flips
##    face-up at the slot (own stream only knows the rank) and becomes the
##    hand card when the director releases the held draw at `finished`.
##
## Context shape (set by TableDirector + the Game screen):
##   moment, entry_ids, entries, view, seats, targets
##   targets: seat_positions, pile_positions, deck_position, center,
##            own_position, hand_positions
##   reduced_motion, self_id, roster, locale, speed_scale
extends Control

signal finished

const Moments = preload("res://game/moments.gd")
const Durations = preload("res://game/moment_durations.gd")
const View = preload("res://game/view.gd")
const LogFormat = preload("res://game/log_format.gd")
const Cards = preload("res://game/cards.gd")
const Messages = preload("res://game/messages.gd")
const Paint = preload("res://theme/table_paint.gd")

## Which piece this scene authors (set per `.tscn`).
@export var piece: String = "play"

const SENTENCE_CENTER := Vector2(960.0, 505.0)
const SENTENCE_CARD_SIZE := Vector2(132.0, 186.0)
const SPRITE_Z := 5
const CAPTION_Z := 30

const RIGHT_NONE := ""
const RIGHT_TARGET := "target"
const RIGHT_HERSELF := "herself"
const RIGHT_FORCED := "forced"
const RIGHT_OUT := "out"
const RIGHT_NO_TARGET := "no_target"


## One card action's actor/target/card facts, derived strictly from the
## moment's structured log entries.
class ActionInfo:
	var has_action: bool = false
	var actor_id: String = ""
	var target_id: String = ""
	var card_rank: int = 0
	## One of RIGHT_NONE / RIGHT_TARGET / RIGHT_HERSELF / RIGHT_FORCED / RIGHT_OUT / RIGHT_NO_TARGET.
	var right_kind: String = RIGHT_NONE
	var caption_entry: View.LogEntry = null


## The candle-dies seat overlay (Elimination B). Drawn at local origin =
## seat centre and animated by tweens on its fields.
class OutOverlay extends Control:
	const Paint = preload("res://theme/table_paint.gd")
	var radius: float = 46.0
	var letter: String = "?"
	var robot: bool = false
	var is_self: bool = false
	var name_text: String = ""
	var name_offset := Vector2(0, 80)
	var name_size: int = 30
	var tokens: int = 0
	var tokens_target: int = 7
	var token_offset := Vector2(0, 112)
	var token_radius: float = 7.0
	var token_gap: float = 4.0
	var hand_count: int = 0
	var seal_text: String = "OUT"
	var seal_font: int = 16
	var seal_offset := Vector2(0, 164)
	var show_tokens := true
	var glow := 1.0
	var dim := 0.0
	var hand_alpha := 1.0
	var hand_drop := 0.0
	var name_dim := 0.0
	var smoke := 0.0
	var seal := 0.0
	var seal_scale := 1.7

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 4
		set_process(true)

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if glow > 0.01:
			Paint.glow(self, Vector2(0, 18), radius * 5.2, radius * 4.6, Paint.GOLD_BRIGHT, glow * 0.85)
		if hand_count > 0 and hand_alpha > 0.01:
			var card_alpha := clampf(hand_alpha, 0.0, 1.0) * clampf(1.0 - hand_drop * 1.05, 0.0, 1.0)
			if card_alpha > 0.01:
				for i in hand_count:
					var spread := float(i) - float(hand_count - 1) * 0.5
					var cx := spread * 14.0 - 132.0 + hand_drop * spread * 52.0
					var cy := -28.0 + absf(spread) * 4.0 + hand_drop * (36.0 + i * 18.0)
					draw_rect(Rect2(cx - 29.0 + 5.0, cy - 42.0 + 8.0, 58.0, 84.0), Color(0, 0, 0, 0.36 * card_alpha))
					draw_texture_rect(Paint.back_tex(), Rect2(cx - 29.0, cy - 42.0, 58.0, 84.0), false, Color(1, 1, 1, card_alpha))
		Paint.medallion(self, Vector2.ZERO, radius, letter, robot, is_self)
		if dim > 0.01:
			var d := clampf(dim, 0.0, 1.0)
			draw_circle(Vector2.ZERO, radius + 3.0, Color(0.02, 0.012, 0.016, 0.80 * d))
			Paint.glow(self, Vector2.ZERO, radius * 2.1, radius * 2.1, Color("#120608"), 0.85 * d)
		if show_tokens:
			Paint.token_row(self, token_offset, tokens, tokens_target, token_radius, token_gap)
		var name_col := Paint.PARCHMENT.lerp(Paint.PARCHMENT_DIM, clampf(name_dim, 0.0, 1.0))
		Paint.text_c(self, name_text, name_offset, name_size, name_col, "display", 6)
		if smoke >= 0.0 and smoke <= 0.995:
			for k in 3:
				var base_x := -20.0 + k * 20.0
				var pts := PackedVector2Array()
				for s in 9:
					var fy := 70.0 - s * 18.0 - smoke * 140.0
					pts.append(Vector2(base_x + sin(smoke * 7.0 + s * 0.7 + k * 1.9) * 8.0, fy))
				draw_polyline(pts, Color(Paint.PARCHMENT_DIM, 0.42 * sin(smoke * PI)), 2.5, true)
		if seal > 0.5:
			Paint.wax_seal(self, seal_offset, 30.0 * seal_scale, "none")
			Paint.text_c(self, seal_text, seal_offset, int(float(seal_font) * seal_scale), Paint.PARCHMENT, "display", 3)


var moment: Moments.Moment = null
var context: Dictionary = {}
var _finished := false
var _duration_ms := 0
## Playback multiplier from `context["speed_scale"]` (>1 faster, <1 slower).
## Every tween is created through `_track`, which applies it via
## `Tween.set_speed_scale`, so authored seconds below stay in base time.
var _speed_scale := 1.0
var _tweens: Array = []
var _card: TextureRect = null
var _caption: Label = null
var _anim: AnimationPlayer = null
var _extras: Array = []
var _action: ActionInfo = null
var _action_card: TextureRect = null
var _sentence_alpha := 0.0
var _glow_ids: Array = []
var _glow_color: Color = Paint.GOLD_BRIGHT
var _glow_strength := 0.0
var _impact: Label = null
var _out: OutOverlay = null
var _hub_hide_cb: Callable = Callable()


func _ready() -> void:
	_ensure_nodes()
	set_process(true)


func _process(_delta: float) -> void:
	if not _finished:
		queue_redraw()


func _ensure_nodes() -> void:
	if _card == null:
		_card = get_node_or_null("%Card") as TextureRect
	if _caption == null:
		_caption = get_node_or_null("%Caption") as Label
	if _anim == null:
		_anim = get_node_or_null("AnimationPlayer") as AnimationPlayer
	if _caption != null:
		_caption.anchor_left = 0.0
		_caption.anchor_right = 1.0
		_caption.anchor_top = 0.0
		_caption.anchor_bottom = 0.0
		_caption.offset_left = 380.0
		_caption.offset_right = -380.0
		_caption.offset_top = 322.0
		_caption.offset_bottom = 418.0
		_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_caption.add_theme_font_override("font", Paint.hud_font())
		_caption.add_theme_font_size_override("font_size", 29)
		_caption.add_theme_color_override("font_color", Color("#f0e2c4"))
		_caption.add_theme_color_override("font_outline_color", Color("#160709"))
		_caption.add_theme_constant_override("outline_size", 8)
		_caption.z_index = CAPTION_Z


## Start narrating the moment. Reduced motion uses the same instant path as skip.
func play(p_context: Dictionary) -> void:
	_ensure_nodes()
	context = p_context
	_finished = false
	moment = context.get("moment")
	_speed_scale = clampf(float(context.get("speed_scale", 1.0)), 0.25, 4.0)
	if piece == "round_banner":
		# The server auto-advances robot rooms one advance slot after round end
		# (ADR-0011); never slow the banner past that window.
		_speed_scale = maxf(1.0, _speed_scale)
	_duration_ms = Durations.duration_for_piece(piece)
	_action = _build_action_info()
	var cb: Variant = context.get("set_hub_hidden")
	_hub_hide_cb = cb if cb is Callable else Callable()
	_apply_visuals()
	var reduced := bool(context.get("reduced_motion", false))
	if _anim != null and _anim.has_animation("intro") and not reduced:
		_anim.speed_scale = _speed_scale
		_anim.play("intro")
	if reduced:
		finish_now()
		return
	match piece:
		"draw":
			_start_draw()
		"play", "discard":
			_start_action_play()
		"peek":
			_start_peek()
		"guard":
			_start_guard()
		"baron":
			_start_baron()
		"prince":
			_start_prince()
		"king":
			_start_king()
		"eliminate":
			_start_eliminate()
		_:
			_start_motion()


## Finish immediately: stop motion, snap to the final visual, emit `finished`
## exactly once. Safe to call before/after play.
func finish_now() -> void:
	if _finished:
		return
	_kill_tweens()
	if _anim != null and _anim.is_playing():
		_anim.stop()
	for extra in _extras:
		if is_instance_valid(extra):
			extra.visible = false
	_sentence_alpha = 0.0
	_glow_strength = 0.0
	if _out != null and is_instance_valid(_out):
		_out.visible = false
	_snap_final()
	_finished = true
	_set_hub_hidden(false)
	queue_redraw()
	finished.emit()


func is_finished() -> bool:
	return _finished


## Authored (unscaled) duration; `_track` applies `_speed_scale` to motion.
func _duration_sec() -> float:
	return maxf(0.05, float(_duration_ms) / 1000.0)


## Effective playback multiplier for this moment (used by tests).
func motion_speed() -> float:
	return _speed_scale


# ---------------------------------------------------------------------------
# Visuals + caption
# ---------------------------------------------------------------------------

func _apply_visuals() -> void:
	var rank := _display_rank()
	if _card != null:
		if rank >= 1 and rank <= 8:
			var path := "res://assets/cards/%d.png" % rank
			if ResourceLoader.exists(path):
				_card.texture = load(path)
		_card.modulate = Color(1, 1, 1, 1)
		_card.scale = Vector2.ONE
		_card.rotation = 0.0
		_card.visible = true
	if _caption != null:
		_caption.text = _caption_text()
		_caption.modulate = Color(1, 1, 1, 1)
		_caption.visible = _caption.text != ""
		_caption.add_theme_color_override("font_color", Color("#f0e2c4"))
		_caption.add_theme_color_override("font_outline_color", Color("#160709"))
		_caption.add_theme_constant_override("outline_size", 8)


## The card rank to show: a revealed/peeked/discarded card when present, else
## the played card from the moment's entries.
func _display_rank() -> int:
	if moment == null:
		return 0
	var fallback := 0
	var locale := _locale()
	for entry in moment.entries:
		var params: Dictionary = entry.params
		var raw: Variant = params.get("rank")
		var value := 0
		if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
			value = int(raw)
		else:
			var raw_name: Variant = params.get("name")
			if typeof(raw_name) == TYPE_STRING and str(raw_name) != "":
				value = _rank_from_name(str(raw_name))
		if value >= 1 and value <= 8:
			if fallback == 0:
				fallback = value
			if entry.kind == "reveal" or entry.kind == "peek" or entry.kind == "discard" or entry.kind == "draw":
				return value
	return fallback


## Localized caption from the moment's last log line (structured, ADR-0003).
func _caption_text() -> String:
	if context.has("caption"):
		return str(context["caption"])
	if moment == null or moment.entries.is_empty():
		return ""
	return LogFormat.format_log_entry(_view(), moment.entries[moment.entries.size() - 1], _locale(), _self_id())


func _set_caption(text: String) -> void:
	if _caption == null:
		return
	_caption.text = text
	_caption.visible = text != ""
	_caption.modulate = Color(1, 1, 1, 1)


func _hide_card() -> void:
	if _card != null:
		_card.visible = false


func _set_impact(text: String, center: Vector2, width: float = 620.0) -> void:
	if _impact == null or not is_instance_valid(_impact):
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_override("font", Paint.hud_font())
		l.add_theme_font_size_override("font_size", 25)
		l.add_theme_color_override("font_color", Paint.GOLD_BRIGHT)
		l.add_theme_color_override("font_outline_color", Color("#160709"))
		l.add_theme_constant_override("outline_size", 7)
		l.z_index = CAPTION_Z
		add_child(l)
		_extras.append(l)
		_impact = l
	_impact.text = text
	_impact.position = Vector2(center.x - width * 0.5, center.y - 32.0)
	_impact.size = Vector2(width, 64.0)
	_impact.modulate = Color(1, 1, 1, 1)
	_impact.visible = true


# ---------------------------------------------------------------------------
# Context readers + pure helpers (testable headless)
# ---------------------------------------------------------------------------

func _entry_of(kind: String) -> View.LogEntry:
	if moment == null:
		return null
	var found: View.LogEntry = null
	for entry in moment.entries:
		if entry.kind == kind:
			found = entry
	return found


func _last_entry() -> View.LogEntry:
	if moment == null or moment.entries.is_empty():
		return null
	return moment.entries[moment.entries.size() - 1]


func _param_int(entry: View.LogEntry, key: String) -> int:
	if entry == null:
		return 0
	var raw: Variant = entry.params.get(key)
	if typeof(raw) == TYPE_INT or typeof(raw) == TYPE_FLOAT:
		return int(raw)
	return 0


func _param_str(entry: View.LogEntry, key: String) -> String:
	if entry == null:
		return ""
	var raw: Variant = entry.params.get(key)
	if typeof(raw) == TYPE_STRING:
		return str(raw)
	return ""


func _targets() -> Dictionary:
	var raw: Variant = context.get("targets")
	return raw if typeof(raw) == TYPE_DICTIONARY else {}


func _view() -> Variant:
	return context.get("view")


func _self_id() -> String:
	return str(context.get("self_id", ""))


func _locale() -> String:
	return str(context.get("locale", "en"))


func _roster() -> Dictionary:
	var raw: Variant = context.get("roster")
	return raw if typeof(raw) == TYPE_DICTIONARY else {}


func _display_name(id: String) -> String:
	if id == "":
		return ""
	if id == _self_id() and _self_id() != "":
		return Messages.t(_locale(), "common.you")
	var roster := _roster()
	if roster.has(id) and str(roster[id]) != "":
		return str(roster[id])
	var v = _view()
	if v != null and v.roster.has(id) and str(v.roster[id]) != "":
		return str(v.roster[id])
	return id


func _card_name(rank: int) -> String:
	return Cards.card_name(rank, _locale())


func _rank_from_name(raw_name: String) -> int:
	if raw_name == "":
		return 0
	var rank := Cards.rank_by_name(raw_name, _locale())
	if rank == 0:
		rank = Cards.rank_by_name(raw_name, "en")
	return rank


func _center() -> Vector2:
	var c: Variant = _targets().get("center")
	if c != null:
		return c
	return Vector2(960.0, 486.0)


func _seat_point(id: String) -> Vector2:
	if id == "":
		return _center()
	if id == _self_id() and _self_id() != "":
		var t := _targets()
		if t.has("own_position"):
			return Vector2(t["own_position"])
		var sp: Dictionary = t.get("seat_positions", {})
		if sp.has(id):
			return Vector2(sp[id])
		return _center()
	var seats: Dictionary = _targets().get("seat_positions", {})
	if seats.has(id):
		return Vector2(seats[id])
	return _center()


func _hand_anchor(id: String) -> Vector2:
	if id == _self_id() and _self_id() != "":
		var sp: Dictionary = _targets().get("seat_positions", {})
		if sp.has(id):
			return Vector2(sp[id])
		return _seat_point(id)
	if id == "":
		return _center()
	return _seat_point(id) + Vector2(-132, -28)


func _pile_point(id: String) -> Vector2:
	var piles: Dictionary = _targets().get("pile_positions", {})
	if piles.has(id):
		return Vector2(piles[id])
	if id == _self_id() and _self_id() != "":
		return _seat_point(id)
	return _seat_point(id) + Vector2(132, 0)


## The public reveal spot beside a seat: below opponents, beside the own dock.
func _reveal_spot(id: String) -> Vector2:
	if id == _self_id() and _self_id() != "":
		return _seat_point(id) + Vector2(160, -158)
	if id == "":
		return _center() + Vector2(0, 226)
	return _seat_point(id) + Vector2(0, 226)


func _impact_center(loser_id: String) -> Vector2:
	var spot := _reveal_spot(loser_id)
	if loser_id == _self_id() and _self_id() != "":
		return spot + Vector2(30, -160)
	return spot + Vector2(0, 192)


func _actor_id() -> String:
	if moment == null:
		return ""
	for entry in moment.entries:
		var params: Dictionary = entry.params
		var player: Variant = params.get("playerId")
		if typeof(player) == TYPE_STRING and str(player) != "":
			return str(player)
	return ""


func _target_id() -> String:
	if moment == null:
		return ""
	for entry in moment.entries:
		var params: Dictionary = entry.params
		var target: Variant = params.get("targetId")
		if typeof(target) == TYPE_STRING and str(target) != "":
			return str(target)
	return ""


# ---------------------------------------------------------------------------
# Action C — hub sentence facts + captions
# ---------------------------------------------------------------------------

func _build_action_info() -> ActionInfo:
	var info := ActionInfo.new()
	if moment == null:
		return info
	if not Durations.CARD_PLAY_PIECES.has(piece):
		return info
	var source := _entry_of("play")
	if source == null and piece == "discard":
		source = _entry_of("discard")
	if source == null:
		return info
	info.has_action = true
	info.actor_id = _param_str(source, "playerId")
	info.card_rank = _param_int(source, "rank")
	info.caption_entry = source
	var marker := _entry_of("guard")
	if marker == null:
		marker = _entry_of("baron")
	if marker == null:
		marker = _entry_of("prince")
	if marker == null:
		marker = _entry_of("king")
	if marker == null:
		marker = _entry_of("peek")
	if marker != null:
		info.target_id = _param_str(marker, "targetId")
	if piece == "discard":
		info.right_kind = RIGHT_FORCED
	elif info.target_id != "":
		info.right_kind = RIGHT_TARGET
	elif _entry_of("fizzle") != null:
		info.right_kind = RIGHT_NO_TARGET
	elif info.card_rank == 4 or info.card_rank == 7:
		info.right_kind = RIGHT_HERSELF
	elif info.card_rank == 8:
		info.right_kind = RIGHT_OUT
	else:
		info.right_kind = RIGHT_NONE
	return info


func action_info() -> ActionInfo:
	if _action == null:
		_action = _build_action_info()
	return _action


## Render-ready sentence parts for the hub inscription (localized).
func action_sentence_parts() -> Dictionary:
	var info := action_info()
	if info == null or not info.has_action:
		return {"left": "", "right": "", "arrow": false, "card_name": ""}
	var right := ""
	var arrow := false
	var loc := _locale()
	match info.right_kind:
		RIGHT_TARGET:
			right = _display_name(info.target_id)
			arrow = true
		RIGHT_HERSELF:
			right = Messages.t(loc, "anim.action.herself")
		RIGHT_FORCED:
			right = Messages.t(loc, "anim.action.forced")
		RIGHT_OUT:
			right = Messages.t(loc, "anim.action.out")
		RIGHT_NO_TARGET:
			right = Messages.t(loc, "anim.action.no_target")
	return {
		"left": _display_name(info.actor_id),
		"right": right,
		"arrow": arrow,
		"card_name": _card_name(info.card_rank),
	}


func _action_caption(info: ActionInfo) -> String:
	if info == null or info.caption_entry == null:
		return ""
	return LogFormat.format_log_entry(_view(), info.caption_entry, _locale(), _self_id())


func guard_outcome() -> Dictionary:
	var guard := _entry_of("guard")
	var play := _entry_of("play")
	var actor := _param_str(play, "playerId")
	if actor == "":
		actor = _param_str(guard, "playerId")
	var target := _param_str(guard, "targetId")
	var named := _param_int(guard, "rank")
	var miss := _entry_of("miss")
	var reveal := _entry_of("reveal")
	if miss != null:
		if target == "":
			target = _param_str(miss, "targetId")
		if named == 0:
			named = _param_int(miss, "rank")
		return {"hit": false, "actor_id": actor, "target_id": target, "named_rank": named, "actual_rank": 0}
	if reveal != null:
		return {"hit": true, "actor_id": actor, "target_id": target, "named_rank": named, "actual_rank": _param_int(reveal, "rank")}
	return {"hit": false, "actor_id": actor, "target_id": target, "named_rank": named, "actual_rank": 0}


func guard_accuse_caption() -> String:
	var out := guard_outcome()
	var actor := str(out.actor_id)
	var target := str(out.target_id)
	var named := int(out.named_rank)
	var loc := _locale()
	if actor == _self_id() and _self_id() != "":
		return Messages.t(loc, "scene.guard.accuses.self", {"target": _display_name(target), "card": _card_name(named)})
	return Messages.t(loc, "scene.guard.accuses", {"actor": _display_name(actor), "target": _display_name(target), "card": _card_name(named)})


func guard_verdict_caption() -> String:
	var out := guard_outcome()
	var loc := _locale()
	if bool(out.hit):
		return Messages.t(loc, "scene.guard.hit", {"target": _display_name(str(out.target_id)), "card": _card_name(int(out.actual_rank))})
	return Messages.t(loc, "scene.guard.miss", {"target": _display_name(str(out.target_id)), "card": _card_name(int(out.named_rank))})


func baron_outcome() -> Dictionary:
	var baron := _entry_of("baron")
	var play := _entry_of("play")
	var actor := _param_str(play, "playerId")
	if actor == "":
		actor = _param_str(baron, "playerId")
	var target := _param_str(baron, "targetId")
	var tie := _entry_of("tie")
	if tie != null:
		if target == "":
			target = _param_str(tie, "targetId")
		return {"kind": "tie", "actor_id": actor, "target_id": target, "loser_id": "", "winner_id": "", "revealed_rank": 0}
	var reveal := _entry_of("reveal")
	var elim := _entry_of("eliminate")
	var loser := _param_str(elim, "playerId")
	if loser == "" and reveal != null:
		loser = _param_str(reveal, "playerId")
	var rank := _param_int(reveal, "rank")
	if loser == actor:
		return {"kind": "backfire", "actor_id": actor, "target_id": target, "loser_id": actor, "winner_id": target, "revealed_rank": rank}
	if loser == "":
		loser = target
	return {"kind": "win", "actor_id": actor, "target_id": target, "loser_id": loser, "winner_id": actor, "revealed_rank": rank}


## The point-of-impact verdict caption (Baron B). Uses only the publicly
## revealed loser card — never the winner's hidden hand.
func baron_verdict_caption(out: Dictionary = {}) -> String:
	if out.is_empty():
		out = baron_outcome()
	var loc := _locale()
	if str(out.kind) == "tie":
		return Messages.t(loc, "anim.baron.tied")
	var viewer := _self_id()
	var actor := str(out.actor_id)
	var target := str(out.target_id)
	var card := _card_name(int(out.revealed_rank))
	if str(out.kind) == "backfire":
		if viewer != "" and viewer == actor:
			return Messages.t(loc, "anim.baron.backfire.self", {"card": card, "target": _display_name(target)})
		if viewer != "" and viewer == target:
			return Messages.t(loc, "anim.baron.backfire.victim", {"actor": _display_name(actor), "card": card})
		return Messages.t(loc, "anim.baron.backfire.other", {"actor": _display_name(actor), "card": card, "target": _display_name(target)})
	# Target loses (actor wins).
	if viewer != "" and viewer == actor:
		return Messages.t(loc, "anim.baron.loses.self", {"target": _display_name(target), "card": card})
	if viewer != "" and viewer == target:
		return Messages.t(loc, "anim.baron.loses.victim", {"actor": _display_name(actor), "card": card})
	return Messages.t(loc, "anim.baron.loses.other", {"target": _display_name(target), "actor": _display_name(actor), "card": card})


func _eliminate_caption(entry: View.LogEntry) -> String:
	if entry == null:
		return ""
	var pid := _param_str(entry, "playerId")
	var reason := _param_str(entry, "reason")
	if reason == "fold":
		return LogFormat.format_log_entry(_view(), entry, _locale(), _self_id())
	if pid == _self_id() and _self_id() != "":
		return Messages.t(_locale(), "anim.eliminate.out.self")
	return LogFormat.format_log_entry(_view(), entry, _locale(), _self_id())


func eliminate_caption() -> String:
	var entry := _entry_of("eliminate")
	if entry == null:
		entry = _last_entry()
	return _eliminate_caption(entry)


func draw_rank() -> int:
	var entry := _entry_of("draw")
	if entry == null:
		return 0
	return _rank_from_name(_param_str(entry, "name"))


# ---------------------------------------------------------------------------
# Tween + sprite helpers
# ---------------------------------------------------------------------------

func _track(tw: Tween) -> Tween:
	if tw != null:
		tw.set_speed_scale(_speed_scale)
	_tweens.append(tw)
	return tw


func _kill_tweens() -> void:
	for tw in _tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_tweens.clear()


## Schedule a callback at an absolute time (seconds from play start).
func _later(at_time: float, fn: Callable) -> void:
	var tw := _track(create_tween())
	tw.tween_interval(maxf(0.001, at_time))
	tw.tween_callback(fn)


## Animate one property from an absolute delay (seconds from play start).
func _prop(obj: Object, prop: String, value: Variant, dur: float, delay: float = 0.0, trans: int = Tween.TRANS_SINE, ease: int = Tween.EASE_IN_OUT) -> void:
	if obj == null:
		return
	var tw := _track(create_tween())
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_property(obj, prop, value, maxf(0.01, dur)).set_trans(trans).set_ease(ease)


func _finish_at(total: float) -> void:
	var tw := _track(create_tween())
	tw.tween_interval(maxf(0.05, total))
	tw.tween_callback(finish_now)


func _spawn_card(rank: int, face_up: bool, card_size: Vector2, center: Vector2, rot: float = 0.0, scale: float = 1.0) -> TextureRect:
	var sp := TextureRect.new()
	sp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sp.size = card_size
	sp.pivot_offset = card_size * 0.5
	sp.texture = Paint.rank_tex(rank) if (face_up and rank >= 1 and rank <= 8) else Paint.back_tex()
	sp.position = center - card_size * 0.5
	sp.rotation = rot
	sp.scale = Vector2(scale, scale)
	sp.z_index = SPRITE_Z
	add_child(sp)
	_extras.append(sp)
	return sp


## Arc a card from `from` to `to` (card centres), scaling and rotating it.
func _fly(node: TextureRect, from: Vector2, to: Vector2, dur: float, lift: float, s0: float, s1: float, r0: float, r1: float, delay: float = 0.0) -> void:
	if node == null:
		return
	var tw := _track(create_tween())
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(node):
			return
		var p := from.lerp(to, t) + Vector2(0.0, -lift * sin(t * PI))
		node.position = p - node.size * 0.5
		node.scale = Vector2.ONE * lerpf(s0, s1, t)
		node.rotation = lerpf(r0, r1, t)
	, 0.0, 1.0, maxf(0.02, dur)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Flip a face-down card to its face-up rank at an absolute delay.
func _flip_to(node: TextureRect, rank: int, dur: float = 0.22, delay: float = 0.0) -> void:
	if node == null:
		return
	var tw := _track(create_tween())
	if delay > 0.0:
		tw.tween_interval(delay)
	var sx: float = node.scale.x
	tw.tween_property(node, "scale:x", sx * 0.04, dur * 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if is_instance_valid(node) and rank >= 1 and rank <= 8:
			node.texture = Paint.rank_tex(rank))
	tw.tween_property(node, "scale:x", sx, dur * 0.58).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _glow_seat(ids: Array, color: Color, strength: float, dur: float) -> void:
	_glow_ids.clear()
	for id in ids:
		if str(id) != "":
			_glow_ids.append(str(id))
	_glow_color = color
	if dur <= 0.0:
		_glow_strength = strength
		return
	var tw := _track(create_tween())
	tw.tween_property(self, "_glow_strength", strength, dur)


# ---------------------------------------------------------------------------
# Action C prelude + exit (every card action)
# ---------------------------------------------------------------------------

func _set_hub_hidden(hidden: bool) -> void:
	if _hub_hide_cb.is_valid():
		_hub_hide_cb.call(hidden)


func _start_action_prelude() -> void:
	_hide_card()
	_sentence_alpha = 0.0
	var info := action_info()
	if info == null or not info.has_action:
		return
	_set_hub_hidden(true)
	_set_caption(_action_caption(info))
	var from := _hand_anchor(info.actor_id)
	_action_card = _spawn_card(info.card_rank, true, SENTENCE_CARD_SIZE, from, 0.14, 0.55)
	_fly(_action_card, from, SENTENCE_CENTER, 0.42, 70.0, 0.55, 1.0, 0.14, 0.0)
	_prop(self, "_sentence_alpha", 1.0, 0.22)


func _schedule_action_exit(exit_at: float, total: float) -> void:
	# Keep the hub hidden until the sentence has fully faded out.
	_later(exit_at + 0.22, func() -> void: _set_hub_hidden(false))
	_prop(self, "_sentence_alpha", 0.0, 0.22, exit_at)
	var info := action_info()
	if _action_card != null and is_instance_valid(_action_card) and info != null and info.has_action:
		var dest := _pile_point(info.actor_id)
		_fly(_action_card, SENTENCE_CENTER, dest, 0.34, 22.0, 1.0, 0.34, 0.0, 0.10, exit_at)
		_prop(_action_card, "modulate:a", 0.0, 0.12, exit_at + 0.22)
	if _impact != null and is_instance_valid(_impact):
		_prop(_impact, "modulate:a", 0.0, 0.22, exit_at)
	_finish_at(total)


## Draw A — hold & land
func _start_draw() -> void:
	_hide_card()
	var entry := _entry_of("draw")
	if entry == null:
		entry = _last_entry()
	var pid := _param_str(entry, "playerId")
	var is_self := pid == _self_id() and _self_id() != ""
	var rank := draw_rank()
	_set_caption(_caption_text())
	var total := _duration_sec()
	var deck_pos: Vector2 = _targets().get("deck_position", _center())
	var target := _hand_anchor(pid)
	var hand_positions: Dictionary = _targets().get("hand_positions", {})
	if hand_positions.has(pid):
		target = Vector2(hand_positions[pid])
	var final_size := Vector2(220, 316) if is_self else Vector2(58, 84)
	var start_scale := 100.0 / final_size.x
	var sp := _spawn_card(1, false, final_size, deck_pos, 0.12 if is_self else -0.10, start_scale)
	_fly(sp, deck_pos, target, 0.44, 74.0, start_scale, 1.0, 0.12 if is_self else -0.10, 0.0 if is_self else 0.12)
	if is_self and rank >= 1 and rank <= 8:
		_flip_to(sp, rank, 0.24, 0.44)
	_finish_at(total)


## Play / forced-discard moments: hub sentence prelude + effect caption.
func _start_action_play() -> void:
	_start_action_prelude()
	var total := _duration_sec()
	_later(0.42, func() -> void:
		_play_effect_caption()
		if _entry_of("fizzle") != null and _action_card != null and is_instance_valid(_action_card):
			var tw := _track(create_tween())
			tw.tween_property(_action_card, "rotation", 0.12, 0.18)
			tw.tween_property(_action_card, "rotation", 0.0, 0.18)
	)
	_schedule_action_exit(maxf(0.5, total - 0.42), total)


func _play_effect_caption() -> void:
	var loc := _locale()
	var info := action_info()
	var actor := info.actor_id if info != null else ""
	var rank := info.card_rank if info != null else 0
	var is_actor_self := actor == _self_id() and _self_id() != ""
	if piece == "discard":
		if is_actor_self:
			_set_caption(Messages.t(loc, "anim.countess.forced.self", {"card": _card_name(rank)}))
		else:
			_set_caption(Messages.t(loc, "scene.countess.forced", {"actor": _display_name(actor), "card": _card_name(rank)}))
		return
	if _entry_of("fizzle") != null:
		if is_actor_self:
			_set_caption(Messages.t(loc, "scene.fizzle.self", {"card": _card_name(rank)}))
		else:
			_set_caption(Messages.t(loc, "scene.fizzle", {"actor": _display_name(actor), "card": _card_name(rank)}))
		return
	match rank:
		4:
			if is_actor_self:
				_set_caption(Messages.t(loc, "scene.handmaid.self"))
			else:
				_set_caption(Messages.t(loc, "scene.handmaid", {"actor": _display_name(actor)}))
		8:
			if is_actor_self:
				_set_caption(Messages.t(loc, "scene.princess.self"))
			else:
				_set_caption(Messages.t(loc, "scene.princess", {"actor": _display_name(actor)}))
		_:
			# A legal Countess (or stray non-targeting rank): keep the play line.
			pass


## Peek: the target's card floats to the reveal spot; face-up only on the
## actor's own stream (the rank is private), face-down with a glow otherwise.
func _start_peek() -> void:
	_start_action_prelude()
	var total := _duration_sec()
	var peek_entry := _entry_of("peek")
	var target := _param_str(peek_entry, "targetId")
	var rank := _param_int(peek_entry, "rank")
	var has_rank := rank >= 1 and rank <= 8
	var origin := _hand_anchor(target)
	var spot := _reveal_spot(target)
	var card := _spawn_card(0, false, Vector2(132, 186), origin, 0.12, 0.7)
	_fly(card, origin, spot, 0.32, 40.0, 0.7, 1.0, 0.12, 0.0, 0.42)
	if has_rank:
		_flip_to(card, rank, 0.22, 0.74)
	_later(0.42, func() -> void:
		var loc := _locale()
		var actor := ""
		var info := action_info()
		if info != null:
			actor = info.actor_id
		if has_rank:
			_flip_caption_peek_self(target, rank)
		else:
			_set_caption(Messages.t(loc, "scene.peek.other", {"actor": _display_name(actor), "target": _display_name(target)}))
	)
	_later(0.98, func() -> void: _prop(card, "position", card.position + Vector2(0, -6), 0.16))
	_later(1.10, func() -> void:
		_fly(card, spot, origin, 0.32, 38.0, 1.0, 0.7, 0.0, 0.12)
		_prop(card, "modulate:a", 0.0, 0.12, 0.20)
	)
	_schedule_action_exit(total - 0.42, total)


func _flip_caption_peek_self(target: String, rank: int) -> void:
	_set_caption(Messages.t(_locale(), "scene.peek.self", {"target": _display_name(target), "card": _card_name(rank)}))


## Guard A — claim at the accused seat.
func _start_guard() -> void:
	_start_action_prelude()
	var total := _duration_sec()
	var out := guard_outcome()
	var target := str(out.target_id)
	var named := int(out.named_rank)
	var actual := int(out.actual_rank)
	var hit := bool(out.hit)
	var target_pos := _seat_point(target)
	var claim_center := target_pos + Vector2(-80, 256)
	var tcard_center := target_pos + Vector2(80, 256)
	var claim := _spawn_card(named, true, Vector2(132, 186), claim_center, -0.04, 0.55)
	claim.modulate.a = 0.0
	_prop(claim, "modulate:a", 1.0, 0.20, 0.42)
	_prop(claim, "scale", Vector2.ONE, 0.26, 0.42, Tween.TRANS_BACK, Tween.EASE_OUT)
	_prop(claim, "rotation", -0.04, 0.26, 0.42)
	var origin := _hand_anchor(target)
	var tcard := _spawn_card(0, false, Vector2(132, 186), origin, 0.14, 0.72)
	_fly(tcard, origin, tcard_center, 0.34, 40.0, 0.72, 1.0, 0.14, 0.04, 0.44)
	_later(0.42, func() -> void:
		_glow_seat([target], Paint.GOLD_BRIGHT, 1.0, 0.22)
		_set_caption(guard_accuse_caption())
	)
	if hit:
		_flip_to(tcard, actual, 0.22, 0.80)
		_later(1.02, func() -> void:
			_set_caption(guard_verdict_caption())
			_glow_seat([target], Paint.GOLD_BRIGHT, 1.0, 0.0)
		)
		_later(1.42, func() -> void:
			var elim := _entry_of("eliminate")
			if elim != null:
				_set_caption(_eliminate_caption(elim))
		)
		if _entry_of("eliminate") != null:
			_schedule_out_overlay(target, 1.46, 0.58, 1.88)
		_later(1.44, func() -> void:
			_prop(claim, "modulate:a", 0.0, 0.22)
			_fly(tcard, tcard_center, _pile_point(target), 0.34, 22.0, 1.0, 0.55, 0.04, 0.08)
			_prop(tcard, "modulate:a", 0.0, 0.12, 0.24)
		)
	else:
		_later(0.80, func() -> void:
			_set_caption(guard_verdict_caption())
			_prop(claim, "rotation", 0.12, 0.22)
			_prop(claim, "modulate", Color(0.68, 0.64, 0.60, 1.0), 0.22)
			_fly(tcard, tcard_center, origin, 0.32, 38.0, 1.0, 0.72, 0.04, 0.14)
			_prop(tcard, "modulate:a", 0.0, 0.12, 0.26)
		)
		_later(1.30, func() -> void: _prop(claim, "modulate:a", 0.0, 0.22))
	_schedule_action_exit(total - 0.42, total)


## Baron B — verdict at the loser's seat (public reveal only).
func _start_baron() -> void:
	_start_action_prelude()
	var total := _duration_sec()
	var out := baron_outcome()
	if str(out.kind) == "tie":
		_later(0.42, func() -> void:
			_glow_seat([str(out.actor_id), str(out.target_id)], Paint.GOLD_BRIGHT, 0.6, 0.22)
			_set_caption(Messages.t(_locale(), "anim.baron.tied"))
		)
		_schedule_action_exit(total - 0.42, total)
		return
	var loser := str(out.loser_id)
	var winner := str(out.winner_id)
	var rank := int(out.revealed_rank)
	_later(0.42, func() -> void: _glow_seat([winner], Paint.GOLD_BRIGHT, 1.0, 0.24))
	var origin := _hand_anchor(loser)
	var spot := _reveal_spot(loser)
	var card := _spawn_card(0, false, Vector2(164, 236), origin, 0.10, 0.7)
	_fly(card, origin, spot, 0.34, 20.0, 0.7, 1.0, 0.10, 0.0, 0.42)
	_flip_to(card, rank, 0.22, 0.78)
	_later(0.80, func() -> void:
		_set_impact(baron_verdict_caption(out), _impact_center(loser))
	)
	_later(1.00, func() -> void:
		_prop(card, "modulate", Color(0.72, 0.68, 0.64, 1.0), 0.20)
	)
	_later(1.38, func() -> void:
		_fly(card, spot, _pile_point(loser), 0.32, 22.0, 1.0, 0.55, 0.0, 0.06)
		_prop(card, "modulate:a", 0.0, 0.12, 0.20)
	)
	if _entry_of("eliminate") != null:
		_schedule_out_overlay(loser, 1.46, 0.58, 1.84)
	_schedule_action_exit(total - 0.42, total)


## Prince: the target's discard reveals at their seat; a discarded Princess
## triggers the candle-dies out overlay inside this moment (grouping).
func _start_prince() -> void:
	_start_action_prelude()
	var total := _duration_sec()
	var prince_entry := _entry_of("prince")
	var target := _param_str(prince_entry, "targetId")
	var disc_entry := _entry_of("discard")
	if target == "":
		target = _param_str(disc_entry, "playerId")
	var disc_rank := _param_int(disc_entry, "rank")
	var elim := _entry_of("eliminate")
	var origin := _hand_anchor(target)
	var spot := _reveal_spot(target)
	var card := _spawn_card(0, false, Vector2(132, 186), origin, 0.12, 0.7)
	_fly(card, origin, spot, 0.30, 36.0, 0.7, 1.0, 0.12, 0.0, 0.42)
	if disc_rank >= 1 and disc_rank <= 8:
		_flip_to(card, disc_rank, 0.22, 0.72)
	_later(0.42, func() -> void:
		var loc := _locale()
		if target == _self_id() and _self_id() != "":
			_set_caption(Messages.t(loc, "scene.prince.self", {"card": _card_name(disc_rank)}))
		else:
			_set_caption(Messages.t(loc, "scene.prince", {"target": _display_name(target), "card": _card_name(disc_rank)}))
	)
	if elim != null:
		_schedule_out_overlay(target, 0.96, 0.62, 1.60)
		_later(0.98, func() -> void: _set_caption(_eliminate_caption(elim)))
	_later(1.14, func() -> void:
		_fly(card, spot, _pile_point(target), 0.30, 22.0, 1.0, 0.55, 0.0, 0.06)
		_prop(card, "modulate:a", 0.0, 0.12, 0.18)
	)
	_schedule_action_exit(total - 0.42, total)


## King: both hands cross the table face-down, never revealed.
func _start_king() -> void:
	_start_action_prelude()
	var total := _duration_sec()
	var king_entry := _entry_of("king")
	var actor := _param_str(king_entry, "playerId")
	if actor == "":
		var info := action_info()
		if info != null:
			actor = info.actor_id
	var target := _param_str(king_entry, "targetId")
	var a_anchor := _hand_anchor(actor)
	var t_anchor := _hand_anchor(target)
	var ca := _spawn_card(1, false, Vector2(118, 166), a_anchor, -0.12, 0.7)
	var cb := _spawn_card(1, false, Vector2(118, 166), t_anchor, 0.12, 0.7)
	_fly(ca, a_anchor, t_anchor, 0.52, 110.0, 0.7, 0.7, -0.12, 0.12, 0.42)
	_fly(cb, t_anchor, a_anchor, 0.52, 110.0, 0.7, 0.7, 0.12, -0.12, 0.42)
	_later(0.42, func() -> void: _set_caption(Messages.t(_locale(), "scene.king.swapped")))
	_later(0.96, func() -> void:
		_prop(ca, "modulate:a", 0.0, 0.18)
		_prop(cb, "modulate:a", 0.0, 0.18)
	)
	_schedule_action_exit(total - 0.42, total)


## Elimination B — candle dies (standalone eliminate moments and folds).
func _start_eliminate() -> void:
	_hide_card()
	var entry := _entry_of("eliminate")
	if entry == null:
		entry = _last_entry()
	var total := _duration_sec()
	if entry == null:
		_finish_at(total)
		return
	_set_caption(_eliminate_caption(entry))
	var pid := _param_str(entry, "playerId")
	_schedule_out_overlay(pid, 0.10, 1.10, 1.72)
	_finish_at(total)


func _ensure_out_overlay(id: String) -> OutOverlay:
	if _out != null and is_instance_valid(_out) and str(_out.get_meta("seat_id", "")) == id:
		return _out
	if _out != null and is_instance_valid(_out):
		_out.queue_free()
		_out = null
	var v = _view()
	var pdata: View.PlayerView = null
	if v != null:
		pdata = View.player_by_id(v, id)
	var display := ""
	var letter := "?"
	var robot := false
	var tokens := 0
	var tokens_target := 7
	var hand_count := 0
	if pdata != null:
		display = pdata.name
		robot = pdata.robot
		tokens = pdata.tokens
		hand_count = pdata.hand_count
	if display == "":
		var roster := _roster()
		display = str(roster.get(id, id))
	if v != null:
		tokens_target = int(v.token_target)
	if display != "":
		letter = display.substr(0, 1).to_upper()
	var is_self := id == _self_id() and _self_id() != ""
	var out := OutOverlay.new()
	out.position = _seat_point(id)
	out.radius = 34.0 if is_self else 46.0
	out.letter = letter
	out.robot = robot
	out.is_self = is_self
	out.name_text = display
	out.name_offset = Vector2(0, 58) if is_self else Vector2(0, 80)
	out.name_size = 26 if is_self else 30
	out.tokens = tokens
	out.tokens_target = tokens_target
	out.token_offset = Vector2(0, 86) if is_self else Vector2(0, 112)
	out.token_radius = 6.0 if is_self else 7.0
	out.token_gap = 3.0 if is_self else 4.0
	out.hand_count = 0 if is_self else hand_count
	out.seal_text = Messages.t(_locale(), "table.out").to_upper()
	out.seal_font = 14 if _locale().begins_with("zh") else 16
	out.seal_offset = Vector2(0, -96) if is_self else Vector2(0, 164)
	out.set_meta("seat_id", id)
	add_child(out)
	_extras.append(out)
	_out = out
	return out


func _schedule_out_overlay(id: String, start_at: float, span: float, fade_at: float) -> void:
	if id == "":
		return
	var out := _ensure_out_overlay(id)
	if out == null:
		return
	out.glow = 1.0
	out.smoke = 0.0
	out.seal = 0.0
	out.seal_scale = 1.7
	out.show_tokens = true
	out.modulate = Color(1, 1, 1, 1)
	var f: float = maxf(0.1, span) / 1.10
	_prop(out, "glow", 0.0, 0.70 * f, start_at + 0.08 * f)
	_prop(out, "dim", 0.88, 0.70 * f, start_at + 0.08 * f)
	_prop(out, "hand_alpha", 0.0, 0.55 * f, start_at + 0.12 * f)
	_prop(out, "hand_drop", 0.35, 0.55 * f, start_at + 0.12 * f)
	_prop(out, "name_dim", 1.0, 0.55 * f, start_at)
	_prop(out, "smoke", 1.0, 0.95 * f, start_at + 0.10 * f)
	_prop(out, "seal_scale", 1.0, 0.28 * f, start_at + 0.62 * f, Tween.TRANS_BACK, Tween.EASE_OUT)
	_later(start_at + 0.63 * f, func() -> void:
		if is_instance_valid(out):
			out.seal = 1.0
			out.show_tokens = false
	)
	_prop(out, "modulate:a", 0.0, 0.24, fade_at)


# ---------------------------------------------------------------------------
# Generic motion (reveal / banners / legacy helper pieces)
# ---------------------------------------------------------------------------

func _start_motion() -> void:
	var duration := _duration_sec()
	var start: Variant = _start_position()
	var end: Variant = _end_position()
	if _card != null:
		if start != null:
			_card.position = start
		if end != null:
			_card.position = start if start != null else _card.position
			_prop(_card, "position", end, duration, 0.0, Tween.TRANS_CUBIC, Tween.EASE_IN_OUT)
		_card.rotation = -0.12
		_prop(_card, "rotation", 0.0, duration, 0.0, Tween.TRANS_CUBIC, Tween.EASE_IN_OUT)
		if piece == "draw" or piece == "reveal":
			_card.scale = Vector2(0.86, 0.86)
			_prop(_card, "scale", Vector2.ONE, duration, 0.0, Tween.TRANS_CUBIC, Tween.EASE_IN_OUT)
	if _caption != null and _caption.visible:
		_caption.modulate = Color(1, 1, 1, 0)
		_prop(_caption, "modulate", Color(1, 1, 1, 1), minf(0.25, duration))
	_finish_at(duration)


func _snap_final() -> void:
	if _card != null:
		var end: Variant = _end_position()
		if end != null:
			_card.position = end
		_card.rotation = 0.0
		_card.scale = Vector2.ONE
		_card.modulate = Color(1, 1, 1, 1)
	if _caption != null:
		_caption.modulate = Color(1, 1, 1, 1)


func _start_position() -> Variant:
	var targets := _targets()
	var seats: Dictionary = targets.get("seat_positions", {})
	var actor := _actor_id()
	if piece == "draw":
		var deck: Variant = targets.get("deck_position")
		if deck != null:
			return _centered(deck)
	if seats.has(actor):
		return _centered(seats[actor])
	return null


func _end_position() -> Variant:
	var targets := _targets()
	var piles: Dictionary = targets.get("pile_positions", {})
	var seats: Dictionary = targets.get("seat_positions", {})
	var actor := _actor_id()
	var target := _target_id()
	var piece_kind := piece
	if piece_kind == "draw":
		var hand_positions: Variant = targets.get("hand_positions")
		if typeof(hand_positions) == TYPE_DICTIONARY and (hand_positions as Dictionary).has(actor):
			return _centered((hand_positions as Dictionary)[actor])
		if seats.has(actor):
			return _centered(seats[actor])
	if piece_kind == "reveal" or piece_kind == "peek" or piece_kind == "eliminate":
		if seats.has(target):
			return _centered(seats[target])
		if seats.has(actor):
			return _centered(seats[actor])
	if piles.has(actor):
		return _centered(piles[actor])
	if seats.has(actor):
		return _centered(seats[actor])
	var center: Variant = targets.get("center")
	if center != null:
		return _centered(center)
	return null


func _centered(point: Variant) -> Vector2:
	var p: Vector2 = point
	var card_size := _card.size if _card != null and _card.size != Vector2.ZERO else Vector2(180, 258)
	return p - card_size / 2.0


# ---------------------------------------------------------------------------
# Custom painting: hub sentence + seat glows
# ---------------------------------------------------------------------------

func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 2.4)
	if _sentence_alpha > 0.01:
		_draw_sentence(self)
	if _glow_strength > 0.01 and not _glow_ids.is_empty():
		for id in _glow_ids:
			var c := _seat_point(str(id))
			var is_self := str(id) == _self_id() and _self_id() != ""
			var rx := 200.0 if is_self else 256.0
			var ry := 170.0 if is_self else 220.0
			Paint.glow(self, c + Vector2(0, 18), rx, ry, _glow_color, _glow_strength * (0.8 + 0.2 * pulse))


func _draw_sentence(ci: CanvasItem) -> void:
	var parts := action_sentence_parts()
	var a := clampf(_sentence_alpha, 0.0, 1.0)
	Paint.glow(ci, Vector2(960.0, 505.0), 430.0, 130.0, Color(Paint.DEEP, a), 0.45)
	Paint.text_r(ci, str(parts.left), 864.0, 505.0, 38, Color(Paint.GOLD_BRIGHT, a), "display", 6)
	if bool(parts.arrow):
		var ax := 1040.0
		var ay := 505.0
		ci.draw_line(Vector2(ax, ay), Vector2(ax + 62.0, ay), Color(Paint.GOLD_BRIGHT, a), 3.0, true)
		ci.draw_line(Vector2(ax + 62.0, ay), Vector2(ax + 46.0, ay - 8.0), Color(Paint.GOLD_BRIGHT, a), 3.0, true)
		ci.draw_line(Vector2(ax + 62.0, ay), Vector2(ax + 46.0, ay + 8.0), Color(Paint.GOLD_BRIGHT, a), 3.0, true)
	if str(parts.right) != "":
		Paint.text_l(ci, str(parts.right), Vector2(1114.0, 505.0 + 38.0 * 0.34), 38, Color(Paint.PARCHMENT, a), "display", 6)
	if str(parts.card_name) != "":
		Paint.text_c(ci, str(parts.card_name), Vector2(960.0, 618.0), 18, Color(Paint.PARCHMENT_DIM, a), "hud", 4)
