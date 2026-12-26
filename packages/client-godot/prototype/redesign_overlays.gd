## THROWAWAY PROTOTYPE — end-of-round / end-of-match / leave-confirm verdicts.
## Variant 0 "Sealed verdict": a parchment letter on the dimmed felt.
## Variant 1 "Verdict on felt": calligraphic verdict directly on the table.
extends Control

const Paint = preload("res://prototype/redesign_paint.gd")
const Strings = preload("res://prototype/redesign_strings.gd")
const TableScript = preload("res://prototype/redesign_table.gd")

var app = null
var _hits: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _hovering(rect: Rect2) -> bool:
	return app != null and rect.has_point(app.hover)

func _content(loc: String) -> Dictionary:
	var p := Strings.names(loc)
	var kind: String = str(app.overlay_kind)
	if kind == "round":
		return {
			"main": Strings.t(loc, "roundWon", {"names": p.priya}),
			"sub": Strings.t(loc, "reasonLast"),
			"action": Strings.t(loc, "startNextRound"),
			"secondary": "",
		}
	if kind == "match":
		return {
			"main": Strings.t(loc, "matchWon", {"name": p.priya}),
			"sub": Strings.t(loc, "matchRematch", {"count": 7}),
			"action": Strings.t(loc, "rematch"),
			"secondary": "",
		}
	return {
		"main": Strings.t(loc, "leaveConfirm"),
		"sub": "",
		"action": Strings.t(loc, "leave"),
		"secondary": Strings.t(loc, "close"),
	}

func _draw() -> void:
	if app == null:
		return
	_hits = {}
	var loc: String = app.locale
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 2.2)
	# Frozen context table behind the verdict (seats + hand only, no narration)
	TableScript.paint_table(self, app, int(app.variant_of("table")), false, {}, true, true, true)
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0.02, 0.01, 0.015, 0.60))
	var content := _content(loc)
	if int(app.variant()) == 0:
		_draw_sealed(loc, content, pulse)
	else:
		_draw_on_felt(loc, content, pulse)

func _draw_sealed(loc: String, content: Dictionary, pulse: float) -> void:
	var is_leave: bool = str(app.overlay_kind) == "leave"
	var is_match: bool = str(app.overlay_kind) == "match"
	var size := Vector2(740, 372 if is_match else 320)
	var center := Vector2(960, 424)
	var top := center.y - size.y * 0.5
	Paint.parchment(self, center, size, -0.014, true)
	Paint.wax_seal(self, Vector2(center.x + size.x * 0.5 - 62, center.y + size.y * 0.5 - 52), 32, "heart")
	if is_leave:
		Paint.wrapped(self, str(content.main), 960, top + 78, 590, 30, Paint.INK, "hud", "center", 1.34)
	elif is_match:
		Paint.wrapped(self, str(content.main), 960, top + 104, 580, 40, Paint.INK, "display", "center", 1.3)
	else:
		Paint.wrapped(self, str(content.main), 960, top + 110, 560, 40, Paint.INK, "display", "center", 1.3)
	if str(content.sub) != "":
		Paint.wrapped(self, str(content.sub), 960, top + 208, 580, 22, Paint.INK_RED, "hud", "center", 1.4)
	# Secondary (cancel) as an ink inscription at the letter's top-right
	if str(content.secondary) != "":
		var sec: String = str(content.secondary)
		var sw := Paint.width(sec, 22, "hud")
		var sec_center := Vector2(center.x + size.x * 0.5 - 40.0 - sw * 0.5, top + 42.0)
		var rect := Rect2(sec_center.x - sw * 0.5 - 12, sec_center.y - 20, sw + 24, 40)
		var hov := rect.has_point(app.hover)
		Paint.text_c(self, sec, sec_center, 22, Paint.INK_RED if hov else Paint.INK_SEPIA, "hud")
		_hits["secondary"] = rect
	# Primary commit on the felt beneath the letter
	var action_y := 660.0
	var btn := Paint.primary_button(self, Vector2(960, action_y), str(content.action), 29, "display", _hovering(Rect2(960 - 200, action_y - 34, 400, 68)), pulse, 23.0)
	_hits["action"] = btn

func _draw_on_felt(loc: String, content: Dictionary, pulse: float) -> void:
	var is_leave: bool = str(app.overlay_kind) == "leave"
	var is_match: bool = str(app.overlay_kind) == "match"
	# A single wax seal above the verdict as ornament, no panel.
	Paint.glow(self, Vector2(960, 286), 150, 110, Paint.GOLD_BRIGHT, 0.22 + 0.06 * pulse)
	Paint.wax_seal(self, Vector2(960, 282), 30, "heart")
	var main_size := 46 if (is_leave or is_match) else 52
	var main_kind := "hud" if is_leave else "display"
	Paint.wrapped(self, str(content.main), 960, 334, 1200, main_size, Paint.PARCHMENT, main_kind, "center", 1.3, 8)
	if str(content.sub) != "":
		Paint.wrapped(self, str(content.sub), 960, 458, 1000, 26, Paint.GOLD_BRIGHT, "hud", "center", 1.35, 6)
	var action_y := 604.0
	var btn := Paint.primary_button(self, Vector2(960, action_y), str(content.action), 30, "display", _hovering(Rect2(960 - 200, action_y - 34, 400, 68)), pulse, 24.0)
	_hits["action"] = btn
	if str(content.secondary) != "":
		var sec: String = str(content.secondary)
		var sw := Paint.width(sec, 26, "display")
		var sec_center := Vector2(960, action_y + 68.0)
		var rect := Paint.lit_text(self, sec, sec_center, 26, "display", _hovering(Rect2(sec_center.x - sw * 0.5 - 18, sec_center.y - 26, sw + 36, 52)), true, Paint.PARCHMENT_DIM)
		_hits["secondary"] = rect

func handle_click(pos: Vector2) -> bool:
	for key in _hits.keys():
		if (_hits[key] as Rect2).has_point(pos):
			return true
	return false
