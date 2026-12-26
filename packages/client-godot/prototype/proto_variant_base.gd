## THROWAWAY PROTOTYPE shared scaffolding for the UI redesign variants.
extends Control

const Paint = preload("res://prototype/proto_paint.gd")
const Palette = preload("res://theme/palette.gd")

signal card_selected(index: int)
signal seat_clicked(pid: String)
signal rank_chosen(rank: int)
signal overlay_requested(which: String)

const CARD_NAMES := {1: "Guard", 2: "Priest", 3: "Baron", 4: "Handmaid", 5: "Prince", 6: "King", 7: "Countess", 8: "Princess"}

var state: Dictionary
var use_rank_step: bool = false
var hover_index: int = -1
var hover_seat: String = ""
var _rank_chips: Array = []
var _ledger_newest: RichTextLabel
var _ledger_old: Array = []
var _ledger_prompt: Label
var _ledger_prompt_header: Label
var _ledger_note: Label
var _last_ledger_caption: String = ""
var _last_ledger_prompt: String = ""


class Painter extends Control:
	var draw_fn: Callable
	var continuous: bool = false

	func _init(fn: Callable = Callable()) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		draw_fn = fn

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if draw_fn.is_valid():
			draw_fn.call(self)

	func _process(_delta: float) -> void:
		if continuous:
			queue_redraw()


class HandCard extends Control:
	signal pressed
	var index: int = 0
	var tex: Texture2D
	var card_size: Vector2 = Vector2(210, 302)
	var selected: bool = false
	var hovered: bool = false
	var glowing: bool = false
	var _hover_t: float = 0.0
	var _sel_t: float = 0.0
	var _glow_t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		size = card_size + Vector2(0, 56)
		pivot_offset = Vector2(card_size.x * 0.5, size.y)
		mouse_entered.connect(func(): hovered = true)
		mouse_exited.connect(func(): hovered = false)

	func _process(delta: float) -> void:
		var want_h := 1.0 if hovered else 0.0
		var want_s := 1.0 if selected else 0.0
		var want_g := 1.0 if (glowing or selected) else 0.0
		_hover_t = move_toward(_hover_t, want_h, delta * 7.0)
		_sel_t = move_toward(_sel_t, want_s, delta * 9.0)
		_glow_t = move_toward(_glow_t, want_g, delta * 5.0)
		if _hover_t > 0.001 or _sel_t > 0.001 or _glow_t > 0.001 or hovered or selected or glowing:
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			emit_signal("pressed")
			accept_event()

	func _draw() -> void:
		var lift := _hover_t * 16.0 + _sel_t * 30.0
		var y := size.y - card_size.y - 8.0 - lift
		if _glow_t > 0.01:
			var g := Color(Paint.GOLD_BRIGHT, 0.30 + 0.22 * _glow_t)
			var c := Vector2(card_size.x * 0.5, y + card_size.y * 0.5)
			Paint.glow(self, c, card_size.x * 1.15, card_size.y * 0.85, g, 0.9 * _glow_t)
			Paint.glow(self, c, card_size.x * 1.05, card_size.y * 0.8, Color(Paint.GOLD, 0.6), _glow_t)
		draw_rect(Rect2(8, y + 10, card_size.x, card_size.y), Color(0, 0, 0, 0.4))
		draw_texture_rect(tex, Rect2(0, y, card_size.x, card_size.y), false)
		if selected:
			var r := Rect2(-4, y - 4, card_size.x + 8, card_size.y + 8)
			draw_rect(r, Paint.GOLD_BRIGHT, false, 3.0)


func bind(p_state: Dictionary) -> void:
	state = p_state
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()

func _build() -> void:
	pass

func refresh() -> void:
	pass

func on_event(_ev: Dictionary) -> void:
	pass

func anchor_of(_pid: String) -> Vector2:
	return Vector2(960, 540)

func _player(pid: String) -> Dictionary:
	for p in state.players:
		if p.id == pid:
			return p
	return {}

func _self_player() -> Dictionary:
	for p in state.players:
		if p.self:
			return p
	return state.players[0]

func _make_painter(fn: Callable, continuous: bool = false) -> Painter:
	var p := Painter.new(fn)
	p.continuous = continuous
	add_child(p)
	return p

func _make_label(text: String, pos: Vector2, w: float, size: int, color: Color, font_kind: String = "hud", align: int = HORIZONTAL_ALIGNMENT_CENTER, wrap: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = Vector2(w, 40)
	l.custom_minimum_size = Vector2(w, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	if font_kind == "display":
		l.add_theme_font_override("font", Paint.display_font())
	else:
		l.add_theme_font_override("font", Paint.hud_font())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color("#160709"))
	l.add_theme_constant_override("outline_size", 6)
	add_child(l)
	return l

func _make_hand_card(index: int, rank: int, card_size: Vector2, glowing: bool) -> HandCard:
	var c := HandCard.new()
	c.index = index
	c.tex = Paint.rank_tex(rank)
	c.card_size = card_size
	c.glowing = glowing
	c.selected = index == state.selected
	c.pressed.connect(func(): emit_signal("card_selected", index))
	add_child(c)
	return c

func _make_flat_button(text: String, pos: Vector2, size: int = 20) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Paint.hud_font())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Paint.PARCHMENT_DIM)
	b.add_theme_color_override("font_hover_color", Paint.GOLD_BRIGHT)
	b.add_theme_color_override("font_pressed_color", Paint.GOLD)
	b.position = pos
	b.size = Vector2(Paint.hud_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 24, 40)
	add_child(b)
	return b

class FlyingCard extends Control:
	var rank: int = 1
	var from: Vector2 = Vector2.ZERO
	var to: Vector2 = Vector2.ZERO
	var w: float = 140.0
	var h: float = 200.0
	var mid_lift: float = 90.0
	var dur: float = 0.42
	var t: float = 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		z_index = 40

	func _process(delta: float) -> void:
		t = minf(1.0, t + delta / dur)
		queue_redraw()
		if t >= 1.0:
			queue_free()

	func _draw() -> void:
		var e: float = 1.0 - pow(1.0 - t, 2.0)
		var p: Vector2 = from.lerp(to, e) + Vector2(0, -mid_lift * sin(t * PI))
		var rot: float = lerp(deg_to_rad(-8.0 if from.x < to.x else 8.0), 0.0, t)
		var sc: float = 1.0 + 0.32 * sin(t * PI)
		draw_set_transform(p, rot, Vector2(sc, sc))
		draw_rect(Rect2(-w * 0.5 + 6, -h * 0.5 + 12, w, h), Color(0, 0, 0, 0.35))
		draw_texture_rect(Paint.rank_tex(rank), Rect2(-w * 0.5, -h * 0.5, w, h), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Screen-space flying card for a played card moment.
func _fly_card(rank: int, from: Vector2, to: Vector2, w: float, h: float, mid_lift: float = 90.0) -> void:
	var c := FlyingCard.new()
	c.rank = rank
	c.from = from
	c.to = to
	c.w = w
	c.h = h
	c.mid_lift = mid_lift
	add_child(c)


## ---- Shared ledger column (Variants D and E) -----------------------------
func build_ledger(x: float, w: float) -> void:
	var header := _make_label("THE STORY", Vector2(x, 50), w, 23, Paint.GOLD_DIM, "hud", HORIZONTAL_ALIGNMENT_LEFT, false)
	header.add_theme_constant_override("outline_size", 4)
	_ledger_newest = RichTextLabel.new()
	_ledger_newest.bbcode_enabled = true
	_ledger_newest.scroll_active = false
	_ledger_newest.fit_content = true
	_ledger_newest.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ledger_newest.position = Vector2(x, 118)
	_ledger_newest.size = Vector2(w, 170)
	_ledger_newest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ledger_newest.add_theme_font_override("normal_font", Paint.hud_font())
	_ledger_newest.add_theme_font_override("bold_font", Paint.hud_font())
	_ledger_newest.add_theme_font_size_override("normal_font_size", 28)
	_ledger_newest.add_theme_font_size_override("bold_font_size", 28)
	_ledger_newest.add_theme_color_override("default_color", Paint.PARCHMENT)
	add_child(_ledger_newest)
	for i in 4:
		var l := _make_label("", Vector2(x, 300 + i * 112), w, 21, Color(Paint.PARCHMENT_DIM, 0.82 - i * 0.14), "hud", HORIZONTAL_ALIGNMENT_LEFT)
		l.add_theme_constant_override("outline_size", 4)
		_ledger_old.append(l)
	_ledger_prompt_header = _make_label("YOUR MOVE", Vector2(x, 790), w, 20, Paint.GOLD_DIM, "hud", HORIZONTAL_ALIGNMENT_LEFT, false)
	_ledger_prompt_header.add_theme_constant_override("outline_size", 4)
	_ledger_prompt_header.visible = false
	_ledger_prompt = _make_label("", Vector2(x, 824), w, 27, Paint.GOLD_BRIGHT, "hud", HORIZONTAL_ALIGNMENT_LEFT)
	_ledger_prompt.add_theme_constant_override("outline_size", 5)
	_ledger_note = _make_label("", Vector2(x, 928), w, 20, Color("#d98a8a"), "hud", HORIZONTAL_ALIGNMENT_LEFT)
	_ledger_note.add_theme_constant_override("outline_size", 4)


func refresh_ledger(delta_alpha: float = 0.35) -> void:
	if _ledger_newest == null:
		return
	var chron: Array = state.chronicle
	for i in _ledger_old.size():
		var l: Label = _ledger_old[i]
		var idx := chron.size() - 1 - i
		l.text = str(chron[idx]) if idx >= 0 else ""
	var markup: String = state.get("caption_markup", state.caption)
	if state.caption != _last_ledger_caption:
		_last_ledger_caption = state.caption
		_ledger_newest.text = markup
		_ledger_newest.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_ledger_newest, "modulate:a", 1.0, delta_alpha)
	if state.prompt_text != _last_ledger_prompt:
		_last_ledger_prompt = state.prompt_text
		_ledger_prompt.text = state.prompt_text
		_ledger_prompt.visible = state.prompt_text != ""
		_ledger_prompt_header.visible = state.prompt_text != ""
		_ledger_prompt.modulate.a = 0.0
		var tw2 := create_tween()
		tw2.tween_property(_ledger_prompt, "modulate:a", 1.0, 0.28)
	_ledger_note.text = state.prompt_note


## ---- Compact rank chips (Guard's second step) ----------------------------
func _clear_rank_chips() -> void:
	for c in _rank_chips:
		c.queue_free()
	_rank_chips.clear()


func _show_rank_chips(center_x: float, y: float) -> void:
	_clear_rank_chips()
	var names := {2: "Priest", 3: "Baron", 4: "Handmaid", 5: "Prince", 6: "King", 7: "Countess", 8: "Princess"}
	var ranks := [2, 3, 4, 5, 6, 7, 8]
	var w := 108.0
	var gap := 8.0
	var total := ranks.size() * w + (ranks.size() - 1) * gap
	var x0 := center_x - total * 0.5
	for i in ranks.size():
		var rank: int = ranks[i]
		var b := Button.new()
		b.text = "%d\n%s" % [rank, names[rank]]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", Paint.hud_font())
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_color_override("font_color", Color("#2a1a12"))
		b.add_theme_color_override("font_hover_color", Color("#5a1a1e"))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#efe0c0")
		sb.border_color = Color("#b08a3c")
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.shadow_color = Color(0, 0, 0, 0.4)
		sb.shadow_size = 6
		var sbh := sb.duplicate()
		sbh.bg_color = Color("#fff4da")
		sbh.border_color = Paint.GOLD_BRIGHT
		sbh.set_border_width_all(2)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sbh)
		b.add_theme_stylebox_override("pressed", sbh)
		b.position = Vector2(x0 + i * (w + gap), y)
		b.size = Vector2(w, 74)
		b.pressed.connect(func(): emit_signal("rank_chosen", rank))
		add_child(b)
		_rank_chips.append(b)
