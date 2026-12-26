## THROWAWAY PROTOTYPE — card-moment animation polish on the live Candlelit
## Parlour table (Heart hub). Four beats, each with variants to pick from:
##   1) Draw to hand  — A Hold & land · B Reserved slot
##   2) Guard result  — A Claim at the seat · B Centre cross-exam · C Spotlight bust
##   3) Baron compare — A Centre duel (winner hidden) · B Verdict at loser's seat · C Face-down crossing
##   4) Elimination   — A Tip over & drop · B Candle dies · C Sweep off the table
##   5) Action (any card, actor = Priya, target = Wren, viewer = Tom):
##      A Light thread · B Card on the target · C Hub sentence
##
## Run: npm run godot:anim
## Keys: ←/→ variant · 1-5 beat · Space replay · H outcome/card · L EN/中文 · Esc quit
## CLI:  --scenario=draw|guard|baron|out  --variant=0|1|2  --outcome=hit|miss|target|actor|tie
##       --locale=en|zh  --shot=/path.png [--shot-1080] [--at=seconds] [--no-loop]
extends Control

const Paint = preload("res://theme/table_paint.gd")
const Backdrop = preload("res://theme/court_backdrop.gd")
const TableLayer = preload("res://game/table_layer.gd")
const SeatLayout = preload("res://theme/seat_layout.gd")
const Cards = preload("res://game/cards.gd")

const SCENARIOS := ["draw", "guard", "baron", "out", "action"]
const OUTCOMES := {
	"draw": ["default"],
	"guard": ["hit", "miss"],
	"baron": ["target", "actor", "tie"],
	"out": ["eliminate"],
	"action": ["guard", "priest", "handmaid", "prince", "king", "countess", "princess"],
}
const ACTION_RANKS := {
	"guard": 1, "priest": 2, "handmaid": 4, "prince": 5, "king": 6, "countess": 7, "princess": 8,
}
const VARIANT_LABELS := {
	"en": {
		"draw": ["A · Hold & land", "B · Reserved slot"],
		"guard": ["A · Claim at the seat", "B · Centre cross-exam", "C · Spotlight bust"],
		"baron": ["A · Centre duel (winner hidden)", "B · Verdict at loser's seat", "C · Face-down crossing"],
		"out": ["A · Tip over & drop", "B · Candle dies", "C · Sweep off the table"],
		"action": ["A · Light thread (actor → target)", "B · Card on the target", "C · Hub sentence"],
	},
	"zh": {
		"draw": ["A · 落后归位", "B · 预留空位"],
		"guard": ["A · 席位指控", "B · 中央对质", "C · 聚光揭晓"],
		"baron": ["A · 中央对决（赢家保密）", "B · 败者席上揭示", "C · 背面交换对决"],
		"out": ["A · 倾倒落下", "B · 烛火熄灭", "C · 扫离桌面"],
		"action": ["A · 光束连线（行动者→目标）", "B · 牌落目标席", "C · 中央铭文句"],
	},
}
const OUTCOME_LABELS := {
	"en": {"hit": "Hit", "miss": "Miss", "target": "Wren loses", "actor": "You lose", "tie": "Tie", "eliminate": "Eliminate"},
	"zh": {"hit": "命中", "miss": "未命中", "target": "Wren 输", "actor": "你输", "tie": "平局", "eliminate": "出局"},
}
const SCENARIO_BUTTONS := {
	"en": ["1 Draw", "2 Guard", "3 Baron", "4 Out", "5 Action"],
	"zh": ["1 抽牌", "2 守卫", "3 男爵", "4 出局", "5 行动"],
}
const STR := {
	"en": {
		"round": "Round {n}",
		"burned": "burned",
		"draw.yourTurn": "Your turn — draw a card.",
		"draw.drew": "You drew the {card}.",
		"draw.other": "{name} drew a card.",
		"guard.play": "You play the Guard on Wren.",
		"guard.accuse": "You accuse Wren of holding the {card}…",
		"guard.hit": "Hit! Wren had the {card}",
		"guard.miss": "No — Wren didn't have the {card}",
		"baron.play": "You play the Baron on Wren.",
		"baron.accuse": "You compare hands with Wren.",
		"baron.target": "Wren's {card} loses to you — Wren is out.",
		"baron.actor": "Your {card} loses to Wren — you are out.",
		"baron.tie": "Tie — neither card is revealed.",
		"out.caption": "Wren is out of the round.",
		"out.seal": "OUT",
		"play": "Space ⟳", "hkey": "H",
		"s1": "Priya won round 1 with the Baron.",
		"s2": "You won round 2 with the Princess.",
		"act.play.targeted": "{actor} plays the {card} on {target}.",
		"act.play.handmaid": "{actor} plays the Handmaid.",
		"act.play.countess": "{actor} is forced to discard the Countess.",
		"act.play.princess": "{actor} discards the Princess.",
		"act.guard.accuse": "{actor} accuses {target} of holding the {card}.",
		"act.guard.hit": "Hit! {target} had the {card}",
		"act.out": "{target} is out.",
		"act.priest": "{actor} looked at {target}'s hand — only {actor} sees it.",
		"act.handmaid": "{actor} is protected.",
		"act.prince.discard": "{target} discards the {card}.",
		"act.prince.draw": "{target} draws a new card.",
		"act.king": "{actor} and {target} traded hands — neither card is revealed.",
		"act.countess": "{actor} was forced to discard the Countess.",
		"act.princess": "{actor} discarded the Princess — out of the round.",
		"act.right.self": "herself",
		"act.right.forced": "forced",
		"act.right.out": "out",
	},
	"zh": {
		"round": "第 {n} 轮",
		"burned": "暗置",
		"draw.yourTurn": "你的回合——抽一张牌。",
		"draw.drew": "你抽到了{card}。",
		"draw.other": "{name} 抽了一张牌。",
		"guard.play": "你对 Wren 打出守卫。",
		"guard.accuse": "你指控 Wren 持有{card}……",
		"guard.hit": "命中！Wren 持有{card}",
		"guard.miss": "没有——Wren 没有{card}",
		"baron.play": "你对 Wren 打出男爵。",
		"baron.accuse": "你与 Wren 比较手牌。",
		"baron.target": "Wren 的{card}不敌你——Wren 出局。",
		"baron.actor": "你的{card}不敌 Wren——你出局。",
		"baron.tie": "平局——双方手牌均不公开。",
		"out.caption": "Wren 出局。",
		"out.seal": "出局",
		"play": "空格 ⟳", "hkey": "H",
		"s1": "Priya 凭男爵赢下第 1 轮。",
		"s2": "你凭公主赢下第 2 轮。",
		"act.play.targeted": "{actor} 对 {target} 打出{card}。",
		"act.play.handmaid": "{actor} 打出侍女。",
		"act.play.countess": "{actor} 被迫弃掉伯爵夫人。",
		"act.play.princess": "{actor} 弃掉公主。",
		"act.guard.accuse": "{actor} 指控 {target} 持有{card}。",
		"act.guard.hit": "命中！{target} 持有{card}",
		"act.out": "{target} 出局。",
		"act.priest": "{actor} 查看了 {target} 的手牌——只有 {actor} 能看到。",
		"act.handmaid": "{actor} 受到保护。",
		"act.prince.discard": "{target} 弃掉{card}。",
		"act.prince.draw": "{target} 重新抽一张牌。",
		"act.king": "{actor} 与 {target} 交换了手牌——双方手牌均不公开。",
		"act.countess": "{actor} 被迫弃掉伯爵夫人。",
		"act.princess": "{actor} 弃掉公主——出局。",
		"act.right.self": "自己",
		"act.right.forced": "被迫弃牌",
		"act.right.out": "出局",
	},
}

var locale := "en"
var scenario := "draw"
var variant := 0
var outcome := "default"

var own: Dictionary = {}
var players: Array = []
var hand_ranks: Array = []
var deck := 9
var turn_id := "tom"
var hidden_seats: Dictionary = {}
var _story_old: Array = []

var _gen := 0
var _loop := true
var _tweens: Array = []
var _spawned: Array = []
var _hand_nodes: Array = []
var _layout_tw: Tween = null
var _cap_tw: Tween = null
var _hand_slot_count := 0
var _ghost_alpha := 0.0
var _dim_alpha := 0.0
var _hollow_alpha := 0.0
var _glow: Dictionary = {}
var _thread_from := Vector2.ZERO
var _thread_to := Vector2.ZERO
var _thread_t := 0.0
var _sentence_left := ""
var _sentence_right := ""
var _sentence_arrow := false
var _sentence_card_name := ""
var _sentence_alpha := 0.0

var _table: Control
var _fx: Painter
var _hand_layer: Control
var _moment_layer: Control
var _caption: Label
var _impact: Label = null
var _chrome_layer: CanvasLayer
var _variant_label: Label
var _scenario_buttons: Array = []
var _outcome_button: Button
var _play_button: Button
var _locale_button: Button

var _shot_path := ""
var _shot_window := false
var _at_seconds := 2.2


class Painter extends Control:
	var draw_fn: Callable
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	func _process(_delta: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if draw_fn.is_valid():
			draw_fn.call(self)


class CardNode extends Control:
	const Paint = preload("res://theme/table_paint.gd")
	var rank: int = 1:
		set(v):
			rank = v
			queue_redraw()
	var face_up: bool = true:
		set(v):
			face_up = v
			queue_redraw()
	var card_size: Vector2 = Vector2(180, 258):
		set(v):
			card_size = v
			queue_redraw()
	var glow_amount: float = 0.0:
		set(v):
			glow_amount = v
			queue_redraw()
	var dim_amount: float = 0.0:
		set(v):
			dim_amount = v
			queue_redraw()
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var w := card_size.x
		var h := card_size.y
		if glow_amount > 0.01:
			Paint.glow(self, Vector2.ZERO, w * 1.2, h * 1.1, Color(Paint.GOLD_BRIGHT, 0.8), glow_amount)
		draw_rect(Rect2(-w * 0.5 + 6, -h * 0.5 + 12, w, h), Color(0, 0, 0, 0.38))
		var tex := Paint.rank_tex(rank) if face_up else Paint.back_tex()
		draw_texture_rect(tex, Rect2(-w * 0.5, -h * 0.5, w, h), false)
		if dim_amount > 0.01:
			draw_rect(Rect2(-w * 0.5, -h * 0.5, w, h), Color(0.02, 0.01, 0.015, dim_amount))


## One hand-drawn seat for the elimination beat (TableLayer can't rotate a
## single seat's medallion). Drawn at local origin = seat centre.
class SeatNode extends Control:
	const Paint = preload("res://theme/table_paint.gd")
	var letter := "W"
	var robot := true
	var name_text := ""
	var tokens := 0
	var tokens_target := 7
	var hand_count := 2
	var seal_text := "OUT"
	var seal_font := 16
	var tip := 0.0
	var drop_y := 0.0
	var dim := 0.0
	var hand_drop := 0.0
	var hand_alpha := 1.0
	var name_dim := 0.0
	var glow := 0.0
	var smoke := -1.0
	var seal := 0.0
	var seal_scale := 1.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 45
		set_process(true)

	func _process(_delta: float) -> void:
		queue_redraw()

	func _draw() -> void:
		if glow > 0.01:
			Paint.glow(self, Vector2.ZERO, 96, 96, Paint.GOLD_BRIGHT, glow * 0.85)
		draw_set_transform(Vector2(0, drop_y), tip, Vector2.ONE)
		var card_alpha := clampf(hand_alpha, 0.0, 1.0) * clampf(1.0 - hand_drop * 1.05, 0.0, 1.0)
		if card_alpha > 0.01:
			for i in hand_count:
				var spread := float(i) - float(hand_count - 1) * 0.5
				var cx := spread * 14.0 - 132.0 + hand_drop * spread * 52.0
				var cy := -28.0 + absf(spread) * 4.0 + hand_drop * (36.0 + i * 18.0)
				var w := 58.0
				var h := 84.0
				draw_rect(Rect2(cx - w * 0.5 + 5, cy - h * 0.5 + 8, w, h), Color(0, 0, 0, 0.36 * card_alpha))
				draw_texture_rect(Paint.back_tex(), Rect2(cx - w * 0.5, cy - h * 0.5, w, h), false, Color(1, 1, 1, card_alpha))
		Paint.medallion(self, Vector2.ZERO, 46.0, letter, robot, false)
		if dim > 0.01:
			draw_circle(Vector2.ZERO, 49.0, Color(0.02, 0.012, 0.016, 0.80 * clampf(dim, 0.0, 1.0)))
		Paint.token_row(self, Vector2(0, 112), tokens, tokens_target)
		var name_col := Paint.PARCHMENT.lerp(Paint.PARCHMENT_DIM, clampf(name_dim, 0.0, 1.0))
		Paint.text_c(self, name_text, Vector2(0, 78), 30, name_col, "display", 6)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if smoke >= 0.0 and smoke <= 0.995:
			for k in 3:
				var base_x := -20.0 + k * 20.0
				var pts := PackedVector2Array()
				for s in 9:
					var fy := 70.0 - s * 18.0 - smoke * 140.0
					pts.append(Vector2(base_x + sin(smoke * 7.0 + s * 0.7 + k * 1.9) * 8.0, fy))
				draw_polyline(pts, Color(Paint.PARCHMENT_DIM, 0.42 * sin(smoke * PI)), 2.5, true)
		if seal > 0.5:
			Paint.wax_seal(self, Vector2(0, 164), 30.0 * seal_scale, "none")
			Paint.text_c(self, seal_text, Vector2(0, 164), int(float(seal_font) * seal_scale), Paint.PARCHMENT, "display", 3)


# ---------------------------------------------------------------------------
# Lifecycle
# ---------------------------------------------------------------------------

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_parse_args()
	_build_stage()
	_build_chrome()
	print("Anim prototype ready — 1-4 beat · ←/→ variant · Space replay · H outcome · L 中文/EN · Esc quit")
	_start_beat()
	if _shot_path != "":
		_capture()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--scenario="):
			var s: String = arg.split("=")[1].to_lower()
			if SCENARIOS.has(s):
				scenario = s
		elif arg.begins_with("--variant="):
			var v: String = arg.split("=")[1]
			if v.is_valid_int():
				variant = int(v)
			elif v.length() > 0:
				variant = clampi(v.to_upper().unicode_at(0) - 65, 0, 3)
		elif arg.begins_with("--outcome="):
			outcome = arg.split("=")[1].to_lower()
		elif arg.begins_with("--locale="):
			locale = "zh" if arg.split("=")[1].to_lower().begins_with("zh") else "en"
		elif arg.begins_with("--shot="):
			_shot_path = arg.split("=")[1]
		elif arg == "--shot-1080":
			_shot_window = true
		elif arg.begins_with("--at="):
			_at_seconds = float(arg.split("=")[1])
		elif arg == "--no-loop":
			_loop = false
	if _shot_path != "":
		_loop = false
	variant = clampi(variant, 0, _variant_count() - 1)
	if not OUTCOMES[scenario].has(outcome):
		outcome = _default_outcome()


func _default_outcome() -> String:
	match scenario:
		"draw":
			return "default"
		"guard":
			return "hit"
		"baron":
			return "target"
		"action":
			return "guard"
		_:
			return "eliminate"


func _variant_count() -> int:
	return VARIANT_LABELS["en"][scenario].size()


func _tr(key: String, params: Dictionary = {}) -> String:
	var table: Dictionary = STR.get(locale, STR["en"])
	var text := str(table.get(key, STR["en"].get(key, key)))
	for k in params.keys():
		text = text.replace("{%s}" % str(k), str(params[k]))
	return text


func _card(rank: int) -> String:
	return Cards.card_name(rank, locale)


func _player(id: String) -> Dictionary:
	if id == "tom":
		return own
	for p in players:
		if str(p.id) == id:
			return p
	return {}


func _seat_pos(id: String) -> Vector2:
	if id == "tom":
		return SeatLayout.SELF_POS
	var arr: Array = SeatLayout.SEAT_POS[3]
	return arr[0] if id == "priya" else arr[1]


# ---------------------------------------------------------------------------
# Stage
# ---------------------------------------------------------------------------

func _build_stage() -> void:
	var bg := Backdrop.new()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_table = TableLayer.new()
	add_child(_table)
	_table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_table.mouse_filter = Control.MOUSE_FILTER_IGNORE

	_fx = Painter.new()
	_fx.draw_fn = _draw_fx
	add_child(_fx)
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_hand_layer = Control.new()
	_hand_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hand_layer)
	_hand_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_moment_layer = Control.new()
	_moment_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_moment_layer)
	_moment_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_caption = Label.new()
	_caption.position = Vector2(380, 322)
	_caption.size = Vector2(1160, 96)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caption.add_theme_font_override("font", Paint.hud_font())
	_caption.add_theme_font_size_override("font_size", 30)
	_caption.add_theme_color_override("font_color", Paint.PARCHMENT)
	_caption.add_theme_color_override("font_outline_color", Color("#160709"))
	_caption.add_theme_constant_override("outline_size", 8)
	_caption.z_index = 50
	add_child(_caption)


func _build_chrome() -> void:
	_chrome_layer = CanvasLayer.new()
	_chrome_layer.layer = 20
	add_child(_chrome_layer)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#0b1220")
	sb.border_color = Color("#38bdf8")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 10
	panel.add_theme_stylebox_override("panel", sb)
	_chrome_layer.add_child(panel)
	panel.position = Vector2(40, 6)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	var prev := _chrome_button("←", 20)
	prev.pressed.connect(func() -> void: _cycle_variant(-1))
	row.add_child(prev)
	_variant_label = Label.new()
	_variant_label.custom_minimum_size = Vector2(360, 0)
	_variant_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_variant_label.add_theme_font_override("font", Paint.hud_font())
	_variant_label.add_theme_font_size_override("font_size", 19)
	_variant_label.add_theme_color_override("font_color", Color("#f8fafc"))
	row.add_child(_variant_label)
	var next := _chrome_button("→", 20)
	next.pressed.connect(func() -> void: _cycle_variant(1))
	row.add_child(next)
	row.add_child(_chrome_sep())
	for i in SCENARIOS.size():
		var b := _chrome_button(str(SCENARIO_BUTTONS["en"][i]), 17)
		b.pressed.connect(func() -> void: _set_scenario(SCENARIOS[i]))
		row.add_child(b)
		_scenario_buttons.append(b)
	row.add_child(_chrome_sep())
	_outcome_button = _chrome_button("H", 17)
	_outcome_button.pressed.connect(_cycle_outcome)
	row.add_child(_outcome_button)
	_play_button = _chrome_button("Space ⟳", 17)
	_play_button.pressed.connect(func() -> void: _start_beat())
	row.add_child(_play_button)
	_locale_button = _chrome_button("EN/中文", 17)
	_locale_button.pressed.connect(_toggle_locale)
	row.add_child(_locale_button)


func _chrome_button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Paint.hud_font())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color("#e2e8f0"))
	b.add_theme_color_override("font_hover_color", Color("#38bdf8"))
	b.add_theme_color_override("font_pressed_color", Color("#38bdf8"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#111a2e")
	sb.border_color = Color("#334155")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 9
	sb.content_margin_right = 9
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	return b


func _chrome_sep() -> Label:
	var sep := Label.new()
	sep.text = "|"
	sep.add_theme_color_override("font_color", Color("#475569"))
	sep.add_theme_font_size_override("font_size", 18)
	return sep


func _refresh_chrome() -> void:
	if _variant_label == null:
		return
	var labels: Array = VARIANT_LABELS.get(locale, VARIANT_LABELS["en"])[scenario]
	var vname: String = str(labels[clampi(variant, 0, labels.size() - 1)])
	_variant_label.text = "%s  (%d/%d)" % [vname, variant + 1, labels.size()]
	var button_labels: Array = SCENARIO_BUTTONS.get(locale, SCENARIO_BUTTONS["en"])
	for i in _scenario_buttons.size():
		var b: Button = _scenario_buttons[i]
		b.text = str(button_labels[i])
		b.add_theme_color_override("font_color", Color("#38bdf8") if SCENARIOS[i] == scenario else Color("#e2e8f0"))
	var oname := str(OUTCOME_LABELS.get(locale, OUTCOME_LABELS["en"]).get(outcome, outcome))
	if scenario == "action":
		oname = _card(_action_rank(outcome))
	_outcome_button.text = "H · %s" % oname
	_play_button.text = _tr("play")
	_locale_button.text = "EN/中文"


# ---------------------------------------------------------------------------
# Input / switches
# ---------------------------------------------------------------------------

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key: int = (event as InputEventKey).keycode
	if key == KEY_LEFT:
		_cycle_variant(-1)
	elif key == KEY_RIGHT:
		_cycle_variant(1)
	elif key >= KEY_1 and key < KEY_1 + SCENARIOS.size():
		_set_scenario(SCENARIOS[key - KEY_1])
	elif key == KEY_SPACE:
		_start_beat()
	elif key == KEY_H:
		_cycle_outcome()
	elif key == KEY_L:
		_toggle_locale()
	elif key == KEY_ESCAPE:
		get_tree().quit()


func _set_scenario(next: String) -> void:
	scenario = next
	variant = 0
	outcome = _default_outcome()
	_start_beat()


func _cycle_variant(dir: int) -> void:
	variant = (variant + dir + _variant_count()) % _variant_count()
	_start_beat()


func _cycle_outcome() -> void:
	var list: Array = OUTCOMES[scenario]
	var idx := list.find(outcome)
	outcome = str(list[(idx + 1) % list.size()])
	_start_beat()


func _toggle_locale() -> void:
	locale = "zh" if locale == "en" else "en"
	_start_beat()


# ---------------------------------------------------------------------------
# Beat lifecycle
# ---------------------------------------------------------------------------

func _start_beat() -> void:
	_gen += 1
	var gen := _gen
	_clear_beat()
	_reset_scenario_state()
	_refresh_chrome()
	await _wait(0.35)
	if gen != _gen:
		return
	match scenario:
		"draw":
			await _beat_draw(gen)
		"guard":
			await _beat_guard(gen)
		"baron":
			await _beat_baron(gen)
		"out":
			await _beat_out(gen)
		"action":
			await _beat_action(gen)
	if gen != _gen:
		return
	if _loop:
		await _wait(1.9)
		if gen == _gen:
			_start_beat()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(maxf(0.001, seconds)).timeout


func _track(tw: Tween) -> Tween:
	_tweens.append(tw)
	return tw


func _clear_beat() -> void:
	for tw in _tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_tweens.clear()
	_layout_tw = null
	if _cap_tw != null and _cap_tw.is_valid():
		_cap_tw.kill()
	_cap_tw = null
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	if _impact != null and is_instance_valid(_impact):
		_impact.queue_free()
	_impact = null
	_glow.clear()
	_dim_alpha = 0.0
	_ghost_alpha = 0.0
	_hollow_alpha = 0.0
	_thread_t = 0.0
	_sentence_alpha = 0.0
	if _table != null:
		_table.hide_hub = false
	_hand_slot_count = 0


func _reset_scenario_state() -> void:
	hidden_seats.clear()
	_caption.text = ""
	if _caption != null:
		_caption.modulate.a = 1.0
	own = {
		"id": "tom", "name": "Tom", "letter": "T", "robot": false, "tokens": 2, "target": 5,
		"protected": false, "out": false, "discards": [4], "hand_count": 2,
	}
	players = [
		{
			"id": "priya", "name": "Priya", "letter": "P", "robot": false, "tokens": 1, "target": 5,
			"protected": false, "out": false, "discards": [2], "hand_count": 2,
		},
		{
			"id": "wren", "name": "Wren", "letter": "W", "robot": true, "tokens": 0, "target": 5,
			"protected": false, "out": false, "discards": [3], "hand_count": 2,
		},
	]
	deck = 9
	turn_id = "tom"
	_story_old = [_tr("s1"), _tr("s2")]
	match scenario:
		"draw":
			hand_ranks = [4, 2]
			own.discards = [2]
		"guard":
			hand_ranks = [1, 5]
			own.discards = [4]
		"baron":
			hand_ranks = [3, 6] if outcome != "tie" else [3, 5]
			own.discards = [4]
		"out":
			hand_ranks = [5, 2]
			own.discards = [4, 1]
			_player("wren").tokens = 1
		"action":
			hand_ranks = [4, 6]
			own.discards = [2]
			turn_id = "priya"
			_player("priya").discards = [5]
	for n in _hand_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_hand_nodes.clear()
	_rebuild_hand_nodes(false)
	_sync_table()


# ---------------------------------------------------------------------------
# Hand cards
# ---------------------------------------------------------------------------

func _hand_slot(index: int, count: int) -> Dictionary:
	var card_w := 220.0
	var spacing := 192.0
	if count > 2:
		spacing = minf(164.0, maxf(104.0, (1920.0 - card_w) / float(maxi(1, count - 1))))
	var total := card_w + spacing * float(count - 1)
	var start_x := (1920.0 - total) * 0.5
	var offset := float(index) - float(count - 1) * 0.5
	var x := start_x + spacing * float(index)
	var y := 680.0 + 42.0 + absf(offset) * 8.0
	return {"pos": Vector2(x + card_w * 0.5, y + 158.0), "rot": deg_to_rad(offset * 3.0)}


func _rebuild_hand_nodes(animate: bool) -> void:
	for n in _hand_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_hand_nodes.clear()
	for i in hand_ranks.size():
		var c := CardNode.new()
		c.card_size = Vector2(220, 316)
		c.rank = int(hand_ranks[i])
		c.face_up = true
		c.z_index = i
		_hand_layer.add_child(c)
		_hand_nodes.append(c)
	_layout_hand(animate)


func _layout_hand(animate: bool) -> void:
	if _layout_tw != null and _layout_tw.is_valid():
		_layout_tw.kill()
	_layout_tw = null
	var count: int = _hand_slot_count if _hand_slot_count > 0 else _hand_nodes.size()
	if count <= 0:
		return
	var targets: Array = []
	for i in _hand_nodes.size():
		targets.append(_hand_slot(i, count))
	if animate:
		_layout_tw = _track(create_tween())
		_layout_tw.set_parallel(true)
		for i in _hand_nodes.size():
			var node: CardNode = _hand_nodes[i]
			_layout_tw.tween_property(node, "position", targets[i].pos, 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_layout_tw.tween_property(node, "rotation", float(targets[i].rot), 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		for i in _hand_nodes.size():
			var node: CardNode = _hand_nodes[i]
			node.position = targets[i].pos
			node.rotation = float(targets[i].rot)


func _take_hand_node(index: int) -> CardNode:
	var node: CardNode = _hand_nodes[index]
	_hand_nodes.remove_at(index)
	hand_ranks.remove_at(index)
	_hand_layer.remove_child(node)
	_moment_layer.add_child(node)
	node.z_index = 60
	return node


func _sync_table() -> void:
	if _table == null:
		return
	var seats: Array = []
	for p in players:
		if hidden_seats.has(p.id):
			continue
		seats.append({
			"id": p.id, "name": p.name, "letter": p.letter, "robot": p.robot, "self": false,
			"tokens": p.tokens, "tokens_target": p.target, "protected": p.protected, "out": p.out,
			"discards": p.discards, "hand_count": p.hand_count, "pos": _seat_pos(p.id),
			"target": _glow.has(p.id),
		})
	var own_entry := {
		"id": own.id, "name": own.name, "letter": own.letter, "robot": false, "self": true,
		"tokens": own.tokens, "tokens_target": own.target, "protected": own.protected, "out": own.out,
		"discards": own.discards, "hand_count": hand_ranks.size(), "pos": SeatLayout.SELF_POS,
		"target": false,
	}
	_table.set_table({
		"seats": seats, "own": own_entry, "deck_count": deck, "phase": "round",
		"selection_mode": false, "target_id": "", "selectable": [],
		"turn_id": turn_id, "own_id": own.id,
	})


# ---------------------------------------------------------------------------
# Spawning + motion helpers
# ---------------------------------------------------------------------------

func _spawn_card(rank: int, face_up: bool, size: Vector2) -> CardNode:
	var c := CardNode.new()
	c.card_size = size
	c.rank = rank
	c.face_up = face_up
	c.z_index = 40
	_moment_layer.add_child(c)
	_spawned.append(c)
	return c


func _place(node: Control, pos: Vector2, scale: float, rot: float) -> void:
	if not is_instance_valid(node):
		return
	node.position = pos
	node.scale = Vector2(scale, scale)
	node.rotation = rot


func _arc(from: Vector2, to: Vector2, t: float, lift: float) -> Vector2:
	return from.lerp(to, t) + Vector2(0, -lift * sin(t * PI))


func _fly(node: Control, from: Vector2, to: Vector2, dur: float, lift: float, s0: float, s1: float, r0: float, r1: float) -> Tween:
	var tw := _track(create_tween())
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(node):
			return
		node.position = _arc(from, to, t, lift)
		node.scale = Vector2.ONE * lerpf(s0, s1, t)
		node.rotation = lerpf(r0, r1, t)
	, 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tw


func _flip_to_face(node: CardNode, rank: int, dur: float = 0.26) -> void:
	if not is_instance_valid(node):
		return
	var sx: float = node.scale.x
	var tw := _track(create_tween())
	tw.tween_property(node, "scale:x", sx * 0.04, dur * 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if is_instance_valid(node):
			node.rank = rank
			node.face_up = true)
	tw.tween_property(node, "scale:x", sx, dur * 0.58).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _tween_prop(obj: Object, prop: String, to: Variant, dur: float, trans: int = Tween.TRANS_SINE, ease: int = Tween.EASE_IN_OUT) -> Tween:
	var tw := _track(create_tween())
	tw.tween_property(obj, prop, to, dur).set_trans(trans).set_ease(ease)
	return tw


func _set_caption(text: String) -> void:
	_caption.text = text
	_caption.modulate.a = 0.0
	if _cap_tw != null and _cap_tw.is_valid():
		_cap_tw.kill()
	_cap_tw = _track(create_tween())
	_cap_tw.tween_property(_caption, "modulate:a", 1.0, 0.22)


func _impact_caption(text: String, center: Vector2, width: float = 620.0) -> void:
	if _impact != null and is_instance_valid(_impact):
		_impact.queue_free()
	var l := Label.new()
	l.text = text
	l.position = Vector2(center.x - width * 0.5, center.y - 32.0)
	l.size = Vector2(width, 64.0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", Paint.hud_font())
	l.add_theme_font_size_override("font_size", 25)
	l.add_theme_color_override("font_color", Paint.GOLD_BRIGHT)
	l.add_theme_color_override("font_outline_color", Color("#160709"))
	l.add_theme_constant_override("outline_size", 7)
	l.modulate.a = 0.0
	l.z_index = 45
	_moment_layer.add_child(l)
	_spawned.append(l)
	_impact = l
	_tween_prop(l, "modulate:a", 1.0, 0.22)


func _set_glow(id: String, color: Color, strength: float) -> void:
	if strength <= 0.01:
		_glow.erase(id)
	else:
		_glow[id] = {"color": color, "strength": strength}


func _play_card_to_discard(node: CardNode, dur: float) -> void:
	_spawned.append(node)
	node.z_index = 60
	var tw := _track(create_tween())
	tw.set_parallel(true)
	tw.tween_property(node, "position", SeatLayout.SELF_DISCARD + Vector2(0, -10), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "scale", Vector2(0.32, 0.32), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(node, "rotation", -0.18, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var fade := _track(create_tween())
	fade.tween_interval(dur - 0.14)
	fade.tween_property(node, "modulate:a", 0.0, 0.14)
	await _wait(dur)


# ---------------------------------------------------------------------------
# Beat 1 — Draw to hand
# ---------------------------------------------------------------------------

func _beat_draw(gen: int) -> void:
	var drawn := 6
	_set_caption(_tr("draw.yourTurn"))
	await _wait(0.40)
	if gen != _gen:
		return
	var slot: Dictionary = _hand_slot(2, 3)
	var target: Vector2 = slot.pos
	if variant == 1:
		# Reserved slot: hand already in its 3-slot layout with a ghost new slot.
		_hand_slot_count = 3
		_layout_hand(true)
		_ghost_alpha = 1.0
	var fly := _spawn_card(drawn, false, Vector2(220, 316))
	fly.position = SeatLayout.DECK_POS
	fly.scale = Vector2(0.46, 0.46)
	fly.rotation = 0.16
	fly.z_index = 60
	_fly(fly, SeatLayout.DECK_POS, target, 0.60, 90.0, 0.46, 1.0, 0.16, float(slot.rot))
	await _wait(0.60)
	if gen != _gen:
		return
	_place(fly, target, 1.0, float(slot.rot))
	await _wait(0.06)
	if gen != _gen:
		return
	_flip_to_face(fly, drawn, 0.26)
	await _wait(0.26)
	if gen != _gen:
		return
	# The flying card becomes the new hand card; existing cards make room.
	fly.rank = drawn
	fly.face_up = true
	fly.glow_amount = 0.7
	_tween_prop(fly, "glow_amount", 0.0, 0.5)
	_moment_layer.remove_child(fly)
	_hand_layer.add_child(fly)
	fly.z_index = _hand_nodes.size()
	_hand_nodes.append(fly)
	hand_ranks.append(drawn)
	_ghost_alpha = 0.0
	_hand_slot_count = 0
	deck -= 1
	_sync_table()
	_layout_hand(true)
	_set_caption(_tr("draw.drew", {"card": _card(drawn)}))
	await _wait(0.75)
	if gen != _gen:
		return
	# Opponent draw: deck → Wren's hand, count ticks when the card lands.
	var wren := _player("wren")
	var wren_pos: Vector2 = _seat_pos("wren") + Vector2(-132, -28)
	var opp := _spawn_card(1, false, Vector2(58, 84))
	opp.position = SeatLayout.DECK_POS
	opp.scale = Vector2(1.55, 1.55)
	opp.rotation = -0.10
	_fly(opp, SeatLayout.DECK_POS, wren_pos, 0.52, 70.0, 1.55, 1.0, -0.10, 0.14)
	await _wait(0.52)
	if gen != _gen:
		return
	_place(opp, wren_pos, 1.0, 0.14)
	wren.hand_count += 1
	deck -= 1
	_sync_table()
	_set_caption(_tr("draw.other", {"name": wren.name}))
	_tween_prop(opp, "modulate:a", 0.0, 0.38)
	await _wait(0.45)


# ---------------------------------------------------------------------------
# Beat 2 — Guard result
# ---------------------------------------------------------------------------

func _beat_guard(gen: int) -> void:
	var hit: bool = outcome == "hit"
	var guess := 4 if hit else 6
	var actual := 4
	var wren := _player("wren")
	_set_caption(_tr("guard.play"))
	var played: CardNode = _take_hand_node(0)
	_layout_hand(true)
	await _play_card_to_discard(played, 0.50)
	if gen != _gen:
		return
	own.discards.append(1)
	_sync_table()
	match variant:
		0:
			await _guard_claim_at_seat(gen, guess, actual, hit, wren)
		1:
			await _guard_centre(gen, guess, actual, hit, wren)
		_:
			await _guard_spotlight(gen, guess, actual, hit, wren)


func _guard_claim_at_seat(gen: int, guess: int, actual: int, hit: bool, wren: Dictionary) -> void:
	_set_glow("wren", Paint.GOLD_BRIGHT, 1.0)
	_sync_table()
	_set_caption(_tr("guard.accuse", {"card": _card(guess)}))
	var claim := _spawn_card(guess, true, Vector2(132, 186))
	claim.position = Vector2(1500, 506)
	claim.scale = Vector2(0.55, 0.55)
	claim.modulate.a = 0.0
	claim.glow_amount = 0.5
	var tw := _track(create_tween())
	tw.set_parallel(true)
	tw.tween_property(claim, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(claim, "modulate:a", 1.0, 0.22)
	tw.tween_property(claim, "glow_amount", 0.85, 0.30)
	tw.tween_property(claim, "rotation", -0.04, 0.30)
	var tcard := _spawn_card(actual, false, Vector2(132, 186))
	var from: Vector2 = _seat_pos("wren") + Vector2(-132, -28)
	tcard.position = from
	tcard.scale = Vector2(0.72, 0.72)
	tcard.rotation = 0.14
	_fly(tcard, from, Vector2(1660, 506), 0.44, 44.0, 0.72, 1.0, 0.14, 0.04)
	await _wait(0.44)
	if gen != _gen:
		return
	_place(tcard, Vector2(1660, 506), 1.0, 0.04)
	await _wait(0.22)
	if gen != _gen:
		return
	if hit:
		_flip_to_face(tcard, actual, 0.24)
		await _wait(0.24)
		if gen != _gen:
			return
		_tween_prop(claim, "glow_amount", 1.0, 0.18)
		_tween_prop(tcard, "glow_amount", 1.0, 0.18)
		_set_caption(_tr("guard.hit", {"card": _card(actual)}))
		await _wait(0.55)
		if gen != _gen:
			return
		_set_caption(_tr("out.caption"))
		wren.out = true
		wren.hand_count = 0
		_sync_table()
		await _wait(0.40)
		if gen != _gen:
			return
		_tween_prop(claim, "modulate:a", 0.0, 0.30)
		_fly(tcard, Vector2(1660, 506), _seat_pos("wren") + Vector2(132, 0), 0.42, 24.0, 1.0, 0.62, 0.04, 0.06)
		await _wait(0.42)
		if gen != _gen:
			return
		wren.discards.append(actual)
		_sync_table()
		_tween_prop(tcard, "modulate:a", 0.0, 0.24)
		await _wait(0.30)
	else:
		_set_caption(_tr("guard.miss", {"card": _card(guess)}))
		_tween_prop(claim, "dim_amount", 0.55, 0.26)
		_tween_prop(claim, "rotation", 0.13, 0.26)
		_tween_prop(claim, "glow_amount", 0.0, 0.26)
		_fly(tcard, Vector2(1660, 506), from, 0.44, 40.0, 1.0, 0.72, 0.04, 0.14)
		await _wait(0.46)
		if gen != _gen:
			return
		_tween_prop(tcard, "modulate:a", 0.0, 0.20)
		_tween_prop(claim, "modulate:a", 0.0, 0.32)
		await _wait(0.42)


func _guard_centre(gen: int, guess: int, actual: int, hit: bool, wren: Dictionary) -> void:
	_set_glow("wren", Paint.GOLD_BRIGHT, 0.8)
	_sync_table()
	_set_caption(_tr("guard.accuse", {"card": _card(guess)}))
	var claim := _spawn_card(guess, true, Vector2(176, 250))
	claim.position = Vector2(840, 556)
	claim.scale = Vector2(0.55, 0.55)
	claim.rotation = -0.10
	claim.glow_amount = 0.5
	claim.modulate.a = 0.0
	var tw := _track(create_tween())
	tw.set_parallel(true)
	tw.tween_property(claim, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(claim, "rotation", -0.04, 0.34)
	tw.tween_property(claim, "modulate:a", 1.0, 0.24)
	tw.tween_property(claim, "glow_amount", 0.7, 0.34)
	var tcard := _spawn_card(actual, false, Vector2(176, 250))
	var from: Vector2 = _seat_pos("wren") + Vector2(-132, -28)
	tcard.position = from
	tcard.scale = Vector2(0.60, 0.60)
	tcard.rotation = 0.12
	_fly(tcard, from, Vector2(1080, 556), 0.50, 60.0, 0.60, 1.0, 0.12, 0.04)
	await _wait(0.50)
	if gen != _gen:
		return
	_place(tcard, Vector2(1080, 556), 1.0, 0.04)
	await _wait(0.20)
	if gen != _gen:
		return
	if hit:
		_flip_to_face(tcard, actual, 0.24)
		await _wait(0.24)
		if gen != _gen:
			return
		_tween_prop(claim, "rotation", 0.05, 0.22)
		_tween_prop(tcard, "rotation", -0.05, 0.22)
		_tween_prop(claim, "position", Vector2(872, 556), 0.22)
		_tween_prop(tcard, "position", Vector2(1048, 556), 0.22)
		_tween_prop(claim, "glow_amount", 1.0, 0.22)
		_tween_prop(tcard, "glow_amount", 1.0, 0.22)
		_set_caption(_tr("guard.hit", {"card": _card(actual)}))
		await _wait(0.62)
		if gen != _gen:
			return
		_set_caption(_tr("out.caption"))
		wren.out = true
		wren.hand_count = 0
		_sync_table()
		await _wait(0.30)
		if gen != _gen:
			return
		_tween_prop(claim, "modulate:a", 0.0, 0.30)
		_fly(tcard, Vector2(1048, 556), _seat_pos("wren") + Vector2(132, 0), 0.44, 30.0, 1.0, 0.62, -0.05, 0.06)
		await _wait(0.44)
		if gen != _gen:
			return
		wren.discards.append(actual)
		_sync_table()
		_tween_prop(tcard, "modulate:a", 0.0, 0.24)
		await _wait(0.30)
	else:
		_set_caption(_tr("guard.miss", {"card": _card(guess)}))
		_tween_prop(claim, "rotation", 0.14, 0.24)
		_tween_prop(claim, "dim_amount", 0.55, 0.24)
		_tween_prop(claim, "glow_amount", 0.0, 0.24)
		_fly(tcard, Vector2(1080, 556), from, 0.44, 50.0, 1.0, 0.60, 0.04, 0.12)
		await _wait(0.46)
		if gen != _gen:
			return
		_tween_prop(tcard, "modulate:a", 0.0, 0.20)
		_tween_prop(claim, "modulate:a", 0.0, 0.32)
		await _wait(0.40)


func _guard_spotlight(gen: int, guess: int, actual: int, hit: bool, wren: Dictionary) -> void:
	_set_caption(_tr("guard.accuse", {"card": _card(guess)}))
	_tween_prop(self, "_dim_alpha", 0.52, 0.32)
	_set_glow("wren", Paint.GOLD_BRIGHT, 1.1)
	_sync_table()
	var tag := _spawn_card(guess, true, Vector2(104, 148))
	tag.position = _seat_pos("wren") + Vector2(0, 226)
	tag.scale = Vector2(0.5, 0.5)
	tag.modulate.a = 0.0
	tag.glow_amount = 0.9
	var tw := _track(create_tween())
	tw.set_parallel(true)
	tw.tween_property(tag, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(tag, "modulate:a", 1.0, 0.20)
	await _wait(0.42)
	if gen != _gen:
		return
	if hit:
		var big := _spawn_card(actual, false, Vector2(204, 288))
		var from: Vector2 = _seat_pos("wren") + Vector2(-132, -28)
		big.position = from
		big.scale = Vector2(0.55, 0.55)
		big.rotation = 0.12
		big.glow_amount = 0.6
		_fly(big, from, Vector2(960, 566), 0.46, 80.0, 0.55, 1.0, 0.12, 0.0)
		await _wait(0.46)
		if gen != _gen:
			return
		_place(big, Vector2(960, 566), 1.0, 0.0)
		_flip_to_face(big, actual, 0.26)
		_tween_prop(big, "glow_amount", 1.0, 0.26)
		await _wait(0.26)
		if gen != _gen:
			return
		_set_caption(_tr("guard.hit", {"card": _card(actual)}))
		await _wait(0.62)
		if gen != _gen:
			return
		_set_caption(_tr("out.caption"))
		wren.out = true
		wren.hand_count = 0
		_sync_table()
		_tween_prop(tag, "modulate:a", 0.0, 0.25)
		await _wait(0.30)
		if gen != _gen:
			return
		_fly(big, Vector2(960, 566), _seat_pos("wren") + Vector2(132, 0), 0.44, 40.0, 1.0, 0.58, 0.0, 0.06)
		await _wait(0.44)
		if gen != _gen:
			return
		wren.discards.append(actual)
		_sync_table()
		_tween_prop(big, "modulate:a", 0.0, 0.24)
		_tween_prop(self, "_dim_alpha", 0.0, 0.35)
		await _wait(0.40)
	else:
		_set_caption(_tr("guard.miss", {"card": _card(guess)}))
		_tween_prop(tag, "rotation", 0.16, 0.24)
		_tween_prop(tag, "dim_amount", 0.55, 0.24)
		_tween_prop(tag, "glow_amount", 0.0, 0.24)
		_tween_prop(self, "_dim_alpha", 0.25, 0.30)
		await _wait(0.42)
		if gen != _gen:
			return
		_tween_prop(tag, "modulate:a", 0.0, 0.34)
		_tween_prop(self, "_dim_alpha", 0.0, 0.34)
		await _wait(0.42)


# ---------------------------------------------------------------------------
# Beat 3 — Baron compare
# ---------------------------------------------------------------------------

func _beat_baron(gen: int) -> void:
	var wren := _player("wren")
	_set_caption(_tr("baron.play"))
	var played: CardNode = _take_hand_node(0)
	_layout_hand(true)
	await _play_card_to_discard(played, 0.50)
	if gen != _gen:
		return
	own.discards.append(3)
	_sync_table()
	match variant:
		0:
			await _baron_centre(gen, wren)
		1:
			await _baron_at_seat(gen, wren)
		_:
			await _baron_crossing(gen, wren)


func _baron_centre(gen: int, wren: Dictionary) -> void:
	_set_caption(_tr("baron.accuse"))
	var left := _spawn_card(6, false, Vector2(176, 250))
	var left_from := Vector2(620, 880)
	left.position = left_from
	left.scale = Vector2(0.55, 0.55)
	left.rotation = -0.12
	var right := _spawn_card(4, false, Vector2(176, 250))
	var right_from: Vector2 = _seat_pos("wren") + Vector2(-132, -28)
	right.position = right_from
	right.scale = Vector2(0.55, 0.55)
	right.rotation = 0.12
	_fly(left, left_from, Vector2(840, 556), 0.52, 70.0, 0.55, 1.0, -0.12, -0.04)
	_fly(right, right_from, Vector2(1080, 556), 0.52, 70.0, 0.55, 1.0, 0.12, 0.04)
	await _wait(0.52)
	if gen != _gen:
		return
	_place(left, Vector2(840, 556), 1.0, -0.04)
	_place(right, Vector2(1080, 556), 1.0, 0.04)
	await _wait(0.18)
	if gen != _gen:
		return
	if outcome == "tie":
		_set_caption(_tr("baron.tie"))
		_tween_prop(left, "rotation", -0.10, 0.22)
		_tween_prop(right, "rotation", 0.10, 0.22)
		_tween_prop(left, "position", Vector2(810, 556), 0.22)
		_tween_prop(right, "position", Vector2(1110, 556), 0.22)
		await _wait(0.60)
		if gen != _gen:
			return
		_tween_prop(left, "position", Vector2(760, 556), 0.30)
		_tween_prop(right, "position", Vector2(1160, 556), 0.30)
		_tween_prop(left, "modulate:a", 0.0, 0.30)
		_tween_prop(right, "modulate:a", 0.0, 0.30)
		await _wait(0.36)
		return
	var actor_loses := outcome == "actor"
	var loser := left if actor_loses else right
	var winner := right if actor_loses else left
	var loser_rank := int(hand_ranks[0]) if actor_loses else 4
	var loser_pos := Vector2(840, 556) if actor_loses else Vector2(1080, 556)
	_flip_to_face(loser, loser_rank, 0.26)
	await _wait(0.26)
	if gen != _gen:
		return
	_tween_prop(winner, "glow_amount", 1.0, 0.24)
	_tween_prop(loser, "dim_amount", 0.5, 0.24)
	_tween_prop(loser, "position", loser_pos + Vector2(0, 24), 0.28)
	_tween_prop(loser, "rotation", 0.12 if actor_loses else -0.12, 0.28)
	if actor_loses:
		_set_glow("wren", Paint.GOLD_BRIGHT, 1.0)
		own.out = true
		_sync_table()
		_set_caption(_tr("baron.actor", {"card": _card(loser_rank)}))
	else:
		_set_glow("tom", Paint.GOLD_BRIGHT, 1.0)
		wren.out = true
		wren.hand_count = 0
		_sync_table()
		_set_caption(_tr("baron.target", {"card": _card(loser_rank)}))
	await _wait(0.65)
	if gen != _gen:
		return
	_tween_prop(winner, "modulate:a", 0.0, 0.30)
	var dest: Vector2 = SeatLayout.SELF_DISCARD if actor_loses else _seat_pos("wren") + Vector2(132, 0)
	_fly(loser, loser.position, dest, 0.42, 30.0, 1.0, 0.60, loser.rotation, 0.05)
	await _wait(0.42)
	if gen != _gen:
		return
	if actor_loses:
		own.discards.append(loser_rank)
	else:
		wren.discards.append(loser_rank)
	_sync_table()
	_tween_prop(loser, "modulate:a", 0.0, 0.24)
	await _wait(0.30)


func _baron_at_seat(gen: int, wren: Dictionary) -> void:
	_set_caption(_tr("baron.accuse"))
	if outcome == "tie":
		_set_glow("tom", Paint.GOLD_BRIGHT, 0.6)
		_set_glow("wren", Paint.GOLD_BRIGHT, 0.6)
		_sync_table()
		_set_caption(_tr("baron.tie"))
		await _wait(0.60)
		if gen != _gen:
			return
		_set_glow("tom", Color.TRANSPARENT, 0.0)
		_set_glow("wren", Color.TRANSPARENT, 0.0)
		_sync_table()
		await _wait(0.30)
		return
	var actor_loses := outcome == "actor"
	var loser_rank := int(hand_ranks[0]) if actor_loses else 4
	var reveal_pos := Vector2(300, 800) if actor_loses else _seat_pos("wren") + Vector2(0, 226)
	var from := Vector2(345, 870) if actor_loses else _seat_pos("wren") + Vector2(-132, -28)
	if actor_loses:
		_set_glow("wren", Paint.GOLD_BRIGHT, 1.0)
	else:
		_set_glow("tom", Paint.GOLD_BRIGHT, 1.0)
	_sync_table()
	var card := _spawn_card(loser_rank, false, Vector2(164, 236))
	card.position = from
	card.scale = Vector2(0.7, 0.7)
	card.rotation = 0.10
	_fly(card, from, reveal_pos, 0.42, 20.0, 0.7, 1.0, 0.10, 0.0)
	await _wait(0.42)
	if gen != _gen:
		return
	_place(card, reveal_pos, 1.0, 0.0)
	_flip_to_face(card, loser_rank, 0.26)
	await _wait(0.26)
	if gen != _gen:
		return
	_tween_prop(card, "dim_amount", 0.45, 0.25)
	_tween_prop(card, "glow_amount", 0.6, 0.20)
	if actor_loses:
		own.out = true
		_sync_table()
		_set_caption(_tr("baron.actor", {"card": _card(loser_rank)}))
		_impact_caption(_tr("baron.actor", {"card": _card(loser_rank)}), Vector2(330, 640), 560.0)
	else:
		wren.out = true
		wren.hand_count = 0
		_sync_table()
		_set_caption(_tr("out.caption"))
		_impact_caption(_tr("baron.target", {"card": _card(loser_rank)}), Vector2(1580, 668), 600.0)
	await _wait(0.75)
	if gen != _gen:
		return
	var dest: Vector2 = SeatLayout.SELF_DISCARD if actor_loses else _seat_pos("wren") + Vector2(132, 0)
	_fly(card, reveal_pos, dest, 0.42, 26.0, 1.0, 0.60, 0.0, 0.05)
	await _wait(0.42)
	if gen != _gen:
		return
	if actor_loses:
		own.discards.append(loser_rank)
	else:
		wren.discards.append(loser_rank)
	_sync_table()
	_tween_prop(card, "modulate:a", 0.0, 0.24)
	if _impact != null and is_instance_valid(_impact):
		_tween_prop(_impact, "modulate:a", 0.0, 0.30)
	await _wait(0.32)


func _baron_crossing(gen: int, wren: Dictionary) -> void:
	_set_caption(_tr("baron.accuse"))
	var low := _spawn_card(6, false, Vector2(164, 236))
	var low_from := Vector2(620, 860)
	low.position = low_from
	low.scale = Vector2(0.60, 0.60)
	low.rotation = -0.14
	var high := _spawn_card(4, false, Vector2(164, 236))
	var high_from: Vector2 = _seat_pos("wren") + Vector2(-132, -28)
	high.position = high_from
	high.scale = Vector2(0.60, 0.60)
	high.rotation = 0.14
	# Both hands cross face-down at the centre.
	_fly(low, low_from, Vector2(1030, 556), 0.56, 110.0, 0.60, 1.0, -0.14, 0.06)
	_fly(high, high_from, Vector2(890, 556), 0.56, 90.0, 0.60, 1.0, 0.14, -0.06)
	await _wait(0.56)
	if gen != _gen:
		return
	_place(low, Vector2(1030, 556), 1.0, 0.06)
	_place(high, Vector2(890, 556), 1.0, -0.06)
	await _wait(0.30)
	if gen != _gen:
		return
	if outcome == "tie":
		_set_caption(_tr("baron.tie"))
		_tween_prop(low, "position", Vector2(1080, 556), 0.22)
		_tween_prop(high, "position", Vector2(840, 556), 0.22)
		await _wait(0.45)
		if gen != _gen:
			return
		_fly(low, Vector2(1080, 556), low_from, 0.42, 70.0, 1.0, 0.55, 0.06, 0.14)
		_fly(high, Vector2(840, 556), high_from, 0.42, 70.0, 1.0, 0.55, -0.06, -0.14)
		await _wait(0.44)
		if gen != _gen:
			return
		_tween_prop(low, "modulate:a", 0.0, 0.22)
		_tween_prop(high, "modulate:a", 0.0, 0.22)
		await _wait(0.30)
		return
	var actor_loses := outcome == "actor"
	var loser := low if actor_loses else high
	var winner := high if actor_loses else low
	var loser_rank := int(hand_ranks[0]) if actor_loses else 4
	var loser_pos := Vector2(1030, 556) if actor_loses else Vector2(890, 556)
	var winner_pos := Vector2(890, 556) if actor_loses else Vector2(1030, 556)
	_flip_to_face(loser, loser_rank, 0.26)
	await _wait(0.26)
	if gen != _gen:
		return
	_tween_prop(loser, "dim_amount", 0.5, 0.24)
	_tween_prop(loser, "position", loser_pos + Vector2(0, 30), 0.30)
	_tween_prop(loser, "glow_amount", 0.0, 0.24)
	if actor_loses:
		_set_glow("wren", Paint.GOLD_BRIGHT, 1.0)
		own.out = true
		_sync_table()
		_set_caption(_tr("baron.actor", {"card": _card(loser_rank)}))
		_fly(winner, winner_pos, _seat_pos("wren") + Vector2(-132, -28), 0.44, 70.0, 1.0, 0.55, 0.06, 0.12)
	else:
		_set_glow("tom", Paint.GOLD_BRIGHT, 1.0)
		wren.out = true
		wren.hand_count = 0
		_sync_table()
		_set_caption(_tr("baron.target", {"card": _card(loser_rank)}))
		_fly(winner, winner_pos, Vector2(620, 860), 0.44, 70.0, 1.0, 0.55, -0.06, -0.14)
	await _wait(0.46)
	if gen != _gen:
		return
	_tween_prop(winner, "modulate:a", 0.0, 0.22)
	var dest: Vector2 = SeatLayout.SELF_DISCARD if actor_loses else _seat_pos("wren") + Vector2(132, 0)
	_fly(loser, loser.position, dest, 0.42, 26.0, 1.0, 0.60, loser.rotation, 0.05)
	await _wait(0.44)
	if gen != _gen:
		return
	if actor_loses:
		own.discards.append(loser_rank)
	else:
		wren.discards.append(loser_rank)
	_sync_table()
	_tween_prop(loser, "modulate:a", 0.0, 0.22)
	await _wait(0.30)


# ---------------------------------------------------------------------------
# Beat 4 — Elimination ("fell out")
# ---------------------------------------------------------------------------

func _beat_out(gen: int) -> void:
	var wren := _player("wren")
	_set_caption(_tr("out.caption"))
	hidden_seats["wren"] = true
	_sync_table()
	var seat := SeatNode.new()
	seat.position = _seat_pos("wren")
	seat.letter = str(wren.letter)
	seat.robot = bool(wren.robot)
	seat.name_text = str(wren.name)
	seat.tokens = int(wren.tokens)
	seat.tokens_target = int(wren.target)
	seat.hand_count = int(wren.hand_count)
	seat.seal_text = _tr("out.seal")
	seat.seal_font = 16 if locale == "en" else 14
	_moment_layer.add_child(seat)
	_spawned.append(seat)
	await _wait(0.30)
	if gen != _gen:
		return
	match variant:
		0:
			await _out_tip(gen, seat, wren)
		1:
			await _out_candle(gen, seat, wren)
		_:
			await _out_sweep(gen, seat, wren)


func _out_tip(gen: int, seat: SeatNode, wren: Dictionary) -> void:
	seat.seal_scale = 1.7
	var tw := _track(create_tween())
	tw.set_parallel(true)
	tw.tween_property(seat, "hand_drop", 1.0, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(seat, "tip", 1.05, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN).set_delay(0.12)
	tw.tween_property(seat, "drop_y", 34.0, 0.52).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN).set_delay(0.12)
	tw.tween_property(seat, "dim", 0.58, 0.52).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN).set_delay(0.12)
	tw.tween_property(seat, "name_dim", 1.0, 0.42).set_delay(0.14)
	tw.tween_property(seat, "seal_scale", 1.0, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.55)
	await _wait(0.60)
	if gen != _gen:
		return
	seat.seal = 1.0
	await _wait(0.35)
	if gen != _gen:
		return
	wren.out = true


func _out_candle(gen: int, seat: SeatNode, wren: Dictionary) -> void:
	seat.glow = 1.0
	seat.smoke = 0.0
	seat.seal_scale = 1.7
	_set_glow("wren", Paint.GOLD_BRIGHT, 0.7)
	_sync_table()
	var tw := _track(create_tween())
	tw.set_parallel(true)
	tw.tween_property(seat, "hand_alpha", 0.0, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN).set_delay(0.12)
	tw.tween_property(seat, "hand_drop", 0.35, 0.55).set_delay(0.12)
	tw.tween_property(seat, "dim", 0.88, 0.70).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN).set_delay(0.08)
	tw.tween_property(seat, "name_dim", 1.0, 0.55)
	tw.tween_property(seat, "glow", 0.0, 0.70).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN).set_delay(0.08)
	tw.tween_property(seat, "smoke", 1.0, 0.95).set_delay(0.10)
	tw.tween_property(seat, "seal_scale", 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.62)
	await _wait(0.66)
	if gen != _gen:
		return
	seat.seal = 1.0
	_set_glow("wren", Color.TRANSPARENT, 0.0)
	_sync_table()
	await _wait(0.45)
	if gen != _gen:
		return
	seat.smoke = -1.0
	wren.out = true


func _out_sweep(gen: int, seat: SeatNode, wren: Dictionary) -> void:
	var lift := _track(create_tween())
	lift.tween_property(seat, "drop_y", -18.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await _wait(0.24)
	if gen != _gen:
		return
	_hollow_alpha = 1.0
	var sweep := _track(create_tween())
	sweep.set_parallel(true)
	sweep.tween_property(seat, "position", _seat_pos("wren") + Vector2(700, -300), 0.66).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	sweep.tween_property(seat, "rotation", 0.90, 0.66).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	sweep.tween_property(seat, "modulate:a", 0.0, 0.66).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	sweep.tween_property(seat, "hand_drop", 0.60, 0.40)
	await _wait(0.68)
	if gen != _gen:
		return
	seat.visible = false
	wren.out = true


# ---------------------------------------------------------------------------
# Painted table overlays
# ---------------------------------------------------------------------------

func _draw_fx(ci: CanvasItem) -> void:
	var time := Time.get_ticks_msec() / 1000.0
	var pulse := 0.5 + 0.5 * sin(time * 2.4)
	if _dim_alpha > 0.001:
		ci.draw_rect(Rect2(0, 0, 1920, 1080), Color(0.02, 0.012, 0.016, _dim_alpha))
	for id in _glow.keys():
		var g: Dictionary = _glow[id]
		var strength := float(g.get("strength", 0.0))
		if strength <= 0.01:
			continue
		var col: Color = g.get("color", Paint.GOLD_BRIGHT)
		var center: Vector2 = SeatLayout.SELF_POS if id == "tom" else _seat_pos(str(id))
		Paint.glow(ci, center + Vector2(0, 18), 256, 220, col, strength * (0.8 + 0.2 * pulse))
	# Hidden seat's discard trail stays on the table (out beat).
	for id in hidden_seats.keys():
		var p := _player(str(id))
		if p != null and p.size() > 0:
			Paint.discard_fan(ci, _seat_pos(str(id)) + Vector2(132, 0), p.discards, 82, 114)
	# Tributary turn light.
	if turn_id == "tom":
		Paint.glow(ci, Vector2(960, 1000), 440, 130, Paint.GOLD_BRIGHT, 0.20 + 0.08 * pulse)
	else:
		var tp: Vector2 = _seat_pos(turn_id)
		Paint.glow(ci, tp + Vector2(0, 18), 200, 170, Paint.GOLD_BRIGHT, 0.26 + 0.10 * pulse)
	# Hub labels mirroring game.tscn (deck count / round / burned); hidden while
	# the hub sentence owns the centre.
	if _sentence_alpha <= 0.01:
		Paint.text_c(ci, str(deck), Vector2(960, 600), 46, Paint.GOLD_BRIGHT, "display", 7)
		Paint.text_c(ci, _tr("round", {"n": 3}), Vector2(960, 644), 19, Paint.GOLD, "display", 4)
		Paint.card_back(ci, Vector2(1094, 512), 58, 84, 0.08)
		Paint.text_c(ci, _tr("burned"), Vector2(1094, 574), 15, Paint.PARCHMENT_DIM, "hud", 4)
	# Seat names.
	for p in players:
		if hidden_seats.has(str(p.id)):
			continue
		var pos: Vector2 = _seat_pos(str(p.id))
		var col := Paint.GOLD_BRIGHT if turn_id == str(p.id) else Paint.PARCHMENT
		if bool(p.out):
			col = Paint.PARCHMENT_DIM
		Paint.text_c(ci, str(p.name), pos + Vector2(0, 78), 30, col, "display", 6)
	var own_col := Paint.GOLD_BRIGHT if turn_id == "tom" else Paint.PARCHMENT
	if bool(own.out):
		own_col = Paint.PARCHMENT_DIM
	Paint.text_c(ci, str(own.name), SeatLayout.SELF_POS + Vector2(0, 58), 26, own_col, "display", 6)
	# Draw variant B: reserved ghost slot in the hand.
	if _ghost_alpha > 0.01:
		var slot: Dictionary = _hand_slot(2, 3)
		ci.draw_set_transform(slot.pos, float(slot.rot), Vector2.ONE)
		ci.draw_texture_rect(Paint.back_tex(), Rect2(-110, -158, 220, 316), false, Color(1, 1, 1, 0.16 + 0.06 * pulse))
		ci.draw_rect(Rect2(-110, -158, 220, 316), Color(Paint.GOLD_BRIGHT, 0.28 + 0.12 * pulse), false, 2.0)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Out variant C: empty-seat marker after the sweep.
	if _hollow_alpha > 0.01:
		var hp: Vector2 = _seat_pos("wren")
		ci.draw_arc(hp, 46.0, 0.0, TAU, 48, Color(Paint.GOLD_DIM, 0.55 * _hollow_alpha), 2.0, true)
		Paint.text_c(ci, "Wren", hp + Vector2(0, 78), 30, Color(Paint.PARCHMENT_DIM, 0.8 * _hollow_alpha), "display", 6)
		Paint.wax_seal(ci, hp + Vector2(0, 164), 30.0, "none")
		Paint.text_c(ci, _tr("out.seal"), hp + Vector2(0, 164), 15 if locale == "en" else 13, Paint.PARCHMENT, "display", 3)
	# Action variant A: light thread actor -> target (quadratic arc, drawn up to t).
	if _thread_t > 0.001:
		var p0 := _thread_from
		var p2 := _thread_to
		var ctrl := (p0 + p2) * 0.5 + Vector2(0, -190.0)
		var pts := PackedVector2Array()
		var steps := 48
		var count := maxi(2, int(round(float(steps) * clampf(_thread_t, 0.0, 1.0))))
		for i in count + 1:
			var t := float(i) / float(steps)
			pts.append(p0.lerp(ctrl, t).lerp(ctrl.lerp(p2, t), t))
		if pts.size() >= 2:
			ci.draw_polyline(pts, Color(Paint.GOLD_BRIGHT, 0.22), 16.0, true)
			ci.draw_polyline(pts, Color(Paint.GOLD_BRIGHT, 0.9), 3.0, true)
		var tip: Vector2 = pts[pts.size() - 1]
		Paint.glow(ci, tip, 34, 34, Paint.GOLD_BRIGHT, 0.9)
		ci.draw_circle(tip, 5.0, Color("#fff2cf"))
	# Action variant C: hub sentence "<Actor> [card] -> <Target>".
	if _sentence_alpha > 0.001 and _sentence_left != "":
		var sa: float = _sentence_alpha
		var sy := 505.0
		Paint.glow(ci, Vector2(960, sy), 430, 140, Paint.GOLD_BRIGHT, 0.16 * sa)
		Paint.text_r(ci, _sentence_left, 864.0, sy, 38, Color(Paint.GOLD_BRIGHT, sa), "display", 6)
		if _sentence_arrow:
			var ax := 1040.0
			ci.draw_line(Vector2(ax, sy), Vector2(ax + 62.0, sy), Color(Paint.GOLD_BRIGHT, sa), 3.0, true)
			ci.draw_line(Vector2(ax + 62.0, sy), Vector2(ax + 46.0, sy - 11.0), Color(Paint.GOLD_BRIGHT, sa), 3.0, true)
			ci.draw_line(Vector2(ax + 62.0, sy), Vector2(ax + 46.0, sy + 11.0), Color(Paint.GOLD_BRIGHT, sa), 3.0, true)
		Paint.text_l(ci, _sentence_right, Vector2(1114.0, sy + 13.0), 38, Color(Paint.PARCHMENT, sa), "display", 6)
		Paint.text_c(ci, _sentence_card_name, Vector2(960, 618), 18, Color(Paint.PARCHMENT_DIM, sa), "hud", 4)
	# Old story lines, faint, bottom right.
	for i in mini(3, _story_old.size()):
		Paint.wrapped(ci, str(_story_old[i]), 1310, 866 + i * 36, 548, 16, Color(Paint.PARCHMENT_DIM, 0.58 - i * 0.14), "hud", "left", 1.25, 4)


# ---------------------------------------------------------------------------
# Beat 5 — Action: who did what to whom (actor Priya, target Wren, viewer Tom)
# ---------------------------------------------------------------------------

func _action_rank(card: String) -> int:
	return int(ACTION_RANKS.get(card, 1))


func _beat_action(gen: int) -> void:
	var card := outcome
	var rank := _action_rank(card)
	var priya := _player("priya")
	var wren := _player("wren")
	var a_pos := _seat_pos("priya")
	var t_pos := _seat_pos("wren")
	var actor_hand: Vector2 = a_pos + Vector2(-132, -28)
	var actor_discard: Vector2 = a_pos + Vector2(132, 0)
	var targeted: bool = card in ["guard", "priest", "prince", "king"]
	if targeted:
		_set_caption(_tr("act.play.targeted", {"actor": priya.name, "target": wren.name, "card": _card(rank)}))
	elif card == "handmaid":
		_set_caption(_tr("act.play.handmaid", {"actor": priya.name}))
	elif card == "countess":
		_set_caption(_tr("act.play.countess", {"actor": priya.name}))
	else:
		_set_caption(_tr("act.play.princess", {"actor": priya.name}))
	_set_glow("priya", Paint.GOLD_BRIGHT, 1.0)
	_sync_table()
	await _wait(0.30)
	if gen != _gen:
		return
	match variant:
		0:
			await _action_thread(gen, card, rank, priya, wren, a_pos, t_pos, actor_hand, actor_discard, targeted)
		1:
			await _action_on_target(gen, card, rank, priya, wren, a_pos, t_pos, actor_hand, actor_discard, targeted)
		_:
			await _action_sentence(gen, card, rank, priya, wren, a_pos, t_pos, actor_hand, actor_discard, targeted)


func _spawn_played(rank: int, from: Vector2) -> CardNode:
	var c := _spawn_card(rank, true, Vector2(132, 186))
	c.position = from
	c.scale = Vector2(0.55, 0.55)
	c.rotation = 0.14
	c.glow_amount = 0.4
	return c


func _act_discard_played(gen: int, played: CardNode, actor_discard: Vector2, actor: Dictionary, rank: int) -> void:
	if not is_instance_valid(played):
		return
	_fly(played, played.position, actor_discard, 0.40, 24.0, 1.0, 0.40, 0.0, 0.10)
	await _wait(0.40)
	if gen != _gen or not is_instance_valid(played):
		return
	actor.discards.append(rank)
	_sync_table()
	_tween_prop(played, "modulate:a", 0.0, 0.20)
	await _wait(0.24)


## Variant A — the played card stays with the actor; a golden thread draws
## from the actor's seat to the target's seat and the effect happens there.
func _action_thread(gen: int, card: String, rank: int, priya: Dictionary, wren: Dictionary, a_pos: Vector2, t_pos: Vector2, actor_hand: Vector2, actor_discard: Vector2, targeted: bool) -> void:
	var played := _spawn_played(rank, actor_hand)
	var hover: Vector2 = a_pos + Vector2(0, 200)
	_fly(played, actor_hand, hover, 0.40, 30.0, 0.55, 1.0, 0.14, 0.0)
	await _wait(0.40)
	if gen != _gen:
		return
	_place(played, hover, 1.0, 0.0)
	if targeted:
		_thread_from = a_pos + Vector2(0, 20)
		_thread_to = t_pos
		_thread_t = 0.0
		_set_glow("wren", Paint.GOLD_BRIGHT, 1.0)
		_sync_table()
		_tween_prop(self, "_thread_t", 1.0, 0.32)
		await _wait(0.34)
		if gen != _gen:
			return
		await _act_effect(gen, card, priya, wren, t_pos + Vector2(0, 200), t_pos + Vector2(140, 200))
		if gen != _gen:
			return
		_tween_prop(self, "_thread_t", 0.0, 0.30)
		await _wait(0.20)
		if gen != _gen:
			return
	else:
		if card == "handmaid" or card == "princess":
			_thread_from = hover
			_thread_to = a_pos
			_thread_t = 0.0
			_tween_prop(self, "_thread_t", 1.0, 0.30)
			await _wait(0.30)
			if gen != _gen:
				return
		await _act_effect(gen, card, priya, wren, Vector2.ZERO, Vector2.ZERO)
		if gen != _gen:
			return
		_tween_prop(self, "_thread_t", 0.0, 0.28)
		await _wait(0.16)
		if gen != _gen:
			return
	await _act_discard_played(gen, played, actor_discard, priya, rank)


## Variant B — the played card itself is the messenger: it flies from the
## actor's hand and parks at the target's seat while the effect resolves.
func _action_on_target(gen: int, card: String, rank: int, priya: Dictionary, wren: Dictionary, a_pos: Vector2, t_pos: Vector2, actor_hand: Vector2, actor_discard: Vector2, targeted: bool) -> void:
	var played := _spawn_played(rank, actor_hand)
	var park: Vector2
	if targeted:
		park = t_pos + (Vector2(-176, 200) if card == "guard" else Vector2(-104, 200))
	else:
		park = a_pos + Vector2(0, 200)
	_fly(played, actor_hand, park, 0.46, 70.0, 0.55, 1.0, 0.14, 0.0)
	if targeted:
		_set_glow("wren", Paint.GOLD_BRIGHT, 1.0)
		_sync_table()
	await _wait(0.46)
	if gen != _gen:
		return
	_place(played, park, 1.0, 0.0)
	await _wait(0.16)
	if gen != _gen:
		return
	if targeted and card == "guard":
		await _act_effect(gen, card, priya, wren, t_pos + Vector2(-44, 200), t_pos + Vector2(92, 200))
	elif targeted:
		await _act_effect(gen, card, priya, wren, Vector2.ZERO, t_pos + Vector2(100, 200))
	else:
		await _act_effect(gen, card, priya, wren, Vector2.ZERO, Vector2.ZERO)
	if gen != _gen:
		return
	await _act_discard_played(gen, played, actor_discard, priya, rank)


## Variant C — the played card flies to the hub and an inscription sentence
## spells "<Actor> [card] -> <Target>" for the whole resolution.
func _action_sentence(gen: int, card: String, rank: int, priya: Dictionary, wren: Dictionary, a_pos: Vector2, t_pos: Vector2, actor_hand: Vector2, actor_discard: Vector2, targeted: bool) -> void:
	var played := _spawn_played(rank, actor_hand)
	var hub := Vector2(960, 505)
	_sentence_left = str(priya.name)
	if targeted:
		_sentence_right = str(wren.name)
		_sentence_arrow = true
	elif card == "handmaid":
		_sentence_right = _tr("act.right.self")
		_sentence_arrow = false
	elif card == "countess":
		_sentence_right = _tr("act.right.forced")
		_sentence_arrow = false
	else:
		_sentence_right = _tr("act.right.out")
		_sentence_arrow = false
	_sentence_card_name = _card(rank)
	_sentence_alpha = 0.0
	_table.hide_hub = true
	_fly(played, actor_hand, hub, 0.50, 90.0, 0.55, 1.0, 0.14, 0.0)
	if targeted:
		_set_glow("wren", Paint.GOLD_BRIGHT, 1.0)
		_sync_table()
	_tween_prop(self, "_sentence_alpha", 1.0, 0.28)
	await _wait(0.50)
	if gen != _gen:
		return
	_place(played, hub, 1.0, 0.0)
	await _wait(0.12)
	if gen != _gen:
		return
	if targeted:
		await _act_effect(gen, card, priya, wren, t_pos + Vector2(0, 200), t_pos + Vector2(140, 200))
	else:
		await _act_effect(gen, card, priya, wren, Vector2.ZERO, Vector2.ZERO)
	if gen != _gen:
		return
	_tween_prop(self, "_sentence_alpha", 0.0, 0.30)
	await _wait(0.16)
	if gen != _gen:
		return
	await _act_discard_played(gen, played, actor_discard, priya, rank)


## Shared per-card effect beat. `claim_at`/`reveal_at` are the grammar's slots
## at the target seat (unused for self-only cards).
func _act_effect(gen: int, card: String, priya: Dictionary, wren: Dictionary, claim_at: Vector2, reveal_at: Vector2) -> void:
	var a_pos := _seat_pos("priya")
	var t_pos := _seat_pos("wren")
	var actor_hand: Vector2 = a_pos + Vector2(-132, -28)
	var wren_hand: Vector2 = t_pos + Vector2(-132, -28)
	match card:
		"guard":
			var claim := _spawn_card(4, true, Vector2(118, 166))
			claim.position = claim_at
			claim.scale = Vector2(0.5, 0.5)
			claim.modulate.a = 0.0
			claim.glow_amount = 0.9
			var ctw := _track(create_tween())
			ctw.set_parallel(true)
			ctw.tween_property(claim, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			ctw.tween_property(claim, "modulate:a", 1.0, 0.20)
			_set_caption(_tr("act.guard.accuse", {"actor": priya.name, "target": wren.name, "card": _card(4)}))
			var tcard_g := _spawn_card(4, false, Vector2(118, 166))
			tcard_g.position = wren_hand
			tcard_g.scale = Vector2(0.7, 0.7)
			tcard_g.rotation = 0.12
			_fly(tcard_g, wren_hand, reveal_at, 0.42, 40.0, 0.7, 1.0, 0.12, 0.0)
			await _wait(0.42)
			if gen != _gen:
				return
			_place(tcard_g, reveal_at, 1.0, 0.0)
			_flip_to_face(tcard_g, 4, 0.24)
			await _wait(0.24)
			if gen != _gen:
				return
			_tween_prop(tcard_g, "glow_amount", 1.0, 0.18)
			_set_caption(_tr("act.guard.hit", {"target": wren.name, "card": _card(4)}))
			await _wait(0.58)
			if gen != _gen:
				return
			_set_caption(_tr("act.out", {"target": wren.name}))
			wren.out = true
			wren.hand_count = 0
			_sync_table()
			await _wait(0.35)
			if gen != _gen:
				return
			_tween_prop(claim, "modulate:a", 0.0, 0.26)
			var dest_g: Vector2 = t_pos + Vector2(132, 0)
			_fly(tcard_g, reveal_at, dest_g, 0.40, 24.0, 1.0, 0.60, 0.0, 0.06)
			await _wait(0.40)
			if gen != _gen:
				return
			wren.discards.append(4)
			_sync_table()
			_tween_prop(tcard_g, "modulate:a", 0.0, 0.22)
			await _wait(0.26)
		"priest":
			# Viewer Tom is not the actor: the targeted card stays face-down
			# (only Priya's own stream would reveal it).
			var tcard_p := _spawn_card(1, false, Vector2(118, 166))
			tcard_p.position = wren_hand
			tcard_p.scale = Vector2(0.7, 0.7)
			tcard_p.rotation = 0.12
			_fly(tcard_p, wren_hand, reveal_at, 0.42, 45.0, 0.7, 1.0, 0.12, 0.0)
			await _wait(0.42)
			if gen != _gen:
				return
			_place(tcard_p, reveal_at, 1.0, 0.0)
			tcard_p.glow_amount = 0.7
			_set_caption(_tr("act.priest", {"actor": priya.name, "target": wren.name}))
			await _wait(0.58)
			if gen != _gen:
				return
			_fly(tcard_p, reveal_at, wren_hand, 0.40, 40.0, 1.0, 0.7, 0.0, 0.12)
			await _wait(0.40)
			if gen != _gen:
				return
			_tween_prop(tcard_p, "modulate:a", 0.0, 0.20)
			await _wait(0.24)
		"handmaid":
			priya.protected = true
			_sync_table()
			_set_caption(_tr("act.handmaid", {"actor": priya.name}))
			await _wait(0.72)
		"prince":
			var disc_rel := t_pos + Vector2(132, 0)
			var disc := _spawn_card(4, true, Vector2(118, 166))
			disc.position = wren_hand
			disc.scale = Vector2(0.7, 0.7)
			disc.rotation = 0.12
			_fly(disc, wren_hand, reveal_at, 0.42, 40.0, 0.7, 1.0, 0.12, 0.0)
			_set_caption(_tr("act.prince.discard", {"target": wren.name, "card": _card(4)}))
			await _wait(0.42)
			if gen != _gen:
				return
			_place(disc, reveal_at, 1.0, 0.0)
			await _wait(0.38)
			if gen != _gen:
				return
			_fly(disc, reveal_at, disc_rel, 0.38, 22.0, 1.0, 0.60, 0.0, 0.06)
			await _wait(0.38)
			if gen != _gen:
				return
			wren.discards.append(4)
			wren.hand_count = maxi(0, int(wren.hand_count) - 1)
			_sync_table()
			_tween_prop(disc, "modulate:a", 0.0, 0.20)
			_set_caption(_tr("act.prince.draw", {"target": wren.name}))
			var drawn := _spawn_card(1, false, Vector2(58, 84))
			drawn.position = SeatLayout.DECK_POS
			drawn.scale = Vector2(1.5, 1.5)
			drawn.rotation = -0.10
			_fly(drawn, SeatLayout.DECK_POS, wren_hand, 0.46, 60.0, 1.5, 1.0, -0.10, 0.12)
			await _wait(0.46)
			if gen != _gen:
				return
			wren.hand_count = int(wren.hand_count) + 1
			deck -= 1
			_sync_table()
			_tween_prop(drawn, "modulate:a", 0.0, 0.22)
			await _wait(0.28)
		"king":
			var a_card := _spawn_card(1, false, Vector2(118, 166))
			a_card.position = actor_hand
			a_card.scale = Vector2(0.7, 0.7)
			a_card.rotation = -0.12
			var w_card := _spawn_card(1, false, Vector2(118, 166))
			w_card.position = wren_hand
			w_card.scale = Vector2(0.7, 0.7)
			w_card.rotation = 0.12
			_set_caption(_tr("act.king", {"actor": priya.name, "target": wren.name}))
			_fly(a_card, actor_hand, wren_hand, 0.54, 120.0, 0.7, 0.7, -0.12, 0.12)
			_fly(w_card, wren_hand, actor_hand, 0.54, 120.0, 0.7, 0.7, 0.12, -0.12)
			await _wait(0.54)
			if gen != _gen:
				return
			_tween_prop(a_card, "modulate:a", 0.0, 0.22)
			_tween_prop(w_card, "modulate:a", 0.0, 0.22)
			await _wait(0.28)
		"countess":
			_set_caption(_tr("act.countess", {"actor": priya.name}))
			await _wait(0.55)
		"princess":
			_set_caption(_tr("act.princess", {"actor": priya.name}))
			priya.out = true
			priya.hand_count = 0
			_sync_table()
			await _wait(0.55)


# ---------------------------------------------------------------------------
# Screenshot capture (dev check)
# ---------------------------------------------------------------------------

func _capture() -> void:
	if _shot_window:
		get_window().size = Vector2i(1920, 1080)
	await _wait(_at_seconds)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_shot_path)
	print("shot saved: %s %s at %.2fs (%s/%s/v%d/%s)" % [_shot_path, str(img.get_size()), _at_seconds, scenario, outcome, variant, locale])
	get_tree().quit()
