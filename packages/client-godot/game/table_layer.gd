## "Candlelit Parlour" table: paints the felt, seats, medallions, wax seals,
## light-only turn cue, dim-table targeting and the deck. Seats are borderless
## clusters — no panels, no frames, no badge chips. Driven by a plain data
## dictionary that screens/game.gd refreshes from the lagged view.
extends Control

const Paint = preload("res://theme/table_paint.gd")
const SeatLayout = preload("res://theme/seat_layout.gd")

const OWN_POS := SeatLayout.SELF_POS
const OWN_DISCARD := SeatLayout.SELF_DISCARD
const DECK_POS := SeatLayout.DECK_POS
const BURNED_POS := SeatLayout.BURNED_POS
const CENTER := SeatLayout.CENTER
const HAND_ANCHOR := SeatLayout.HAND_ANCHOR
const SEAT_R := SeatLayout.SEAT_R

var data: Dictionary = {}
## True while a verdict overlay is showing: the hub is hidden so the verdict
## sits on a clean table (seats + hand only).
var hide_hub: bool = false

var _seal_scale: Dictionary = {}
var _seal_from: Dictionary = {}
var _seal_to: Dictionary = {}
var _seal_t: Dictionary = {}
var _protected: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	set_process(true)


func set_table(next: Dictionary) -> void:
	data = next
	for s in _all_seats():
		var id: String = str(s.get("id", ""))
		var now: bool = bool(s.get("protected", false))
		var was: bool = bool(_protected.get(id, false))
		if now != was:
			_seal_from[id] = 1.0 if was else 0.0
			_seal_to[id] = 1.0 if now else 0.0
			_seal_t[id] = 0.0
			if not _seal_scale.has(id):
				_seal_scale[id] = _seal_from[id]
		_protected[id] = now
		if not _seal_scale.has(id):
			_seal_scale[id] = 1.0 if now else 0.0
	queue_redraw()


func _all_seats() -> Array:
	var out: Array = []
	for s in data.get("seats", []):
		out.append(s)
	if data.has("own"):
		out.append(data["own"])
	return out


func _process(delta: float) -> void:
	var animating := false
	for id in _seal_t.keys():
		if float(_seal_t[id]) < 1.0:
			_seal_t[id] = minf(1.0, float(_seal_t[id]) + delta / 0.42)
			var e: float = float(_seal_t[id])
			var sf: float = float(_seal_from[id])
			var st: float = float(_seal_to[id])
			_seal_scale[id] = lerpf(sf, st, 1.0 - pow(1.0 - e, 3.0)) * (1.0 + 0.25 * sin(e * PI) * (1.0 - e) if st > 0.5 else 1.0)
			animating = true
	if visible:
		queue_redraw()
	var _animating := animating


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	var pulse := 0.5 + 0.5 * sin(t * 2.2)
	var phase: String = str(data.get("phase", ""))
	var selection: bool = bool(data.get("selection_mode", false))
	var target_id: String = str(data.get("target_id", ""))
	var selectable: Array = data.get("selectable", [])
	var turn_id: String = str(data.get("turn_id", ""))
	var own_turn: bool = turn_id != "" and str(data.get("own_id", "")) == turn_id
	# Draw seats, deck and own tableau.
	for s in data.get("seats", []):
		_draw_seat(self, s, pulse)
	if data.has("own"):
		_draw_own(self, data["own"], pulse)
	_draw_deck(self)
	# Light-only turn cue: a warm pool under whoever is acting.
	if selection:
		draw_rect(Rect2(0, 0, 1920, 1080), Color(0.02, 0.012, 0.016, 0.30))
		for s in data.get("seats", []):
			var id: String = str(s.get("id", ""))
			if id == target_id or selectable.has(id):
				var pos: Vector2 = s.get("pos", Vector2.ZERO)
				var strength := 0.46 + (0.18 if id == target_id else 0.0) + 0.08 * pulse
				Paint.glow(self, pos + Vector2(0, 18), 256, 220, Paint.GOLD_BRIGHT, strength)
				_draw_seat(self, s, pulse)
		if data.has("own") and (str(data["own"].get("id", "")) == target_id or selectable.has(str(data["own"].get("id", "")))):
			var ownp: Vector2 = OWN_POS
			Paint.glow(self, ownp + Vector2(0, 10), 200, 180, Paint.GOLD_BRIGHT, 0.44 + 0.08 * pulse)
			_draw_own(self, data["own"], pulse)
	elif phase == "round":
		for s in data.get("seats", []):
			if str(s.get("id", "")) == turn_id:
				draw_rect(Rect2(0, 0, 1920, 1080), Color(0.02, 0.012, 0.016, 0.20))
				var pos2: Vector2 = s.get("pos", Vector2.ZERO)
				Paint.glow(self, pos2 + Vector2(0, 18), 256, 220, Paint.GOLD_BRIGHT, 0.36 + 0.12 * pulse)
				_draw_seat(self, s, pulse)
		if own_turn:
			Paint.glow(self, Vector2(960, 1000), 440, 130, Paint.GOLD_BRIGHT, 0.32 + 0.10 * pulse)


func _draw_deck(ci: CanvasItem) -> void:
	if hide_hub:
		return
	# Heart hub: the deck stack sits at the table centre. The count, round,
	# burned card and face-up row are scene nodes (DeckCount, RoundLabel,
	# BurnedCard, FaceUpRemoved) so the numbers are never drawn twice.
	var t := Time.get_ticks_msec() / 1000.0
	Paint.glow(ci, DECK_POS, 180, 140, Paint.GOLD_BRIGHT, 0.10 + 0.03 * (0.5 + 0.5 * sin(t * 2.2)))
	Paint.card_back(ci, DECK_POS + Vector2(-6, 6), 100, 144, -0.05)
	Paint.card_back(ci, DECK_POS, 100, 144, 0.0)


func _draw_seat(ci: CanvasItem, s: Dictionary, pulse: float) -> void:
	var pos: Vector2 = s.get("pos", Vector2.ZERO)
	var id: String = str(s.get("id", ""))
	var protected_now: bool = bool(s.get("protected", false))
	var out: bool = bool(s.get("out", false))
	# Discard pile to the right of the medallion.
	Paint.discard_fan(ci, pos + Vector2(132, 0), s.get("discards", []), 82, 114)
	if out:
		Paint.medallion(ci, pos, SEAT_R, str(s.get("letter", "?")), bool(s.get("robot", false)), false)
		Paint.glow(ci, pos, 96, 96, Color("#120608"), 0.85)
		return
	Paint.back_fan(ci, pos + Vector2(-132, -28), int(s.get("hand_count", 0)), 58, 84, 0.14, 10)
	Paint.medallion(ci, pos, SEAT_R, str(s.get("letter", "?")), bool(s.get("robot", false)), false)
	if protected_now:
		var sc: float = float(_seal_scale.get(id, 1.0))
		if sc > 0.02:
			Paint.veil_arc(ci, pos, SEAT_R, 0.85 * sc)
			Paint.wax_seal(ci, pos + Vector2(48, 29), 23.0, "shield", sc)
	Paint.token_row(ci, pos + Vector2(0, 112), int(s.get("tokens", 0)), int(s.get("tokens_target", 7)))
	# Highlight ring is light, not a shape: a soft aura behind the medallion.
	if bool(s.get("target", false)):
		Paint.glow(ci, pos, 96, 96, Paint.GOLD_BRIGHT, 0.5 + 0.2 * pulse)


func _draw_own(ci: CanvasItem, s: Dictionary, _pulse: float) -> void:
	var me_protected: bool = bool(s.get("protected", false))
	var out: bool = bool(s.get("out", false))
	if out:
		Paint.medallion(ci, OWN_POS, 34.0, str(s.get("letter", "?")), bool(s.get("robot", false)), true)
		Paint.glow(ci, OWN_POS, 74, 74, Color("#120608"), 0.85)
		Paint.text_left(ci, "OUT", OWN_POS + Vector2(48, 8), 18, Paint.PARCHMENT_DIM, "hud", true)
	else:
		Paint.medallion(ci, OWN_POS, 34.0, str(s.get("letter", "?")), bool(s.get("robot", false)), true)
		Paint.discard_fan(ci, OWN_DISCARD, s.get("discards", []), 70, 98)
		Paint.token_row(ci, OWN_POS + Vector2(0, 86), int(s.get("tokens", 0)), int(s.get("tokens_target", 7)), 6.0, 3.0)
	if me_protected:
		var sc: float = float(_seal_scale.get(str(s.get("id", "")), 1.0))
		if sc > 0.02:
			Paint.veil_arc(ci, OWN_POS, 34.0, 0.8 * sc)
			Paint.wax_seal(ci, OWN_POS + Vector2(40, 24), 20.0, "shield", sc)
