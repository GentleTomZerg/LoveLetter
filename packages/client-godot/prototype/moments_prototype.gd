## THROWAWAY PROTOTYPE — card moments & Guard choice UI on the chosen
## Candlelit Parlour (F) table.
##
## Three variants differ only in how the Guard's "name a card" choice happens:
##   G  Fanned Accusation — a fan of real card faces in front of you
##   H  Whisper Wheel     — a ring of card faces around the accused seat
##   I  Lantern Shelf     — face-down cards on a shelf, hover flips one up
## Every variant plays the missing reveal moments: Priest peek, Baron compare,
## Prince discard+redraw, King trade, Guard hit/miss, and elimination.
##
## Run: npm run godot:moments
extends Control

const Paint = preload("res://prototype/proto_paint.gd")
const Backdrop = preload("res://theme/court_backdrop.gd")
const VARIANTS := [
	{"key": "G", "name": "Fanned Accusation", "script": preload("res://prototype/moment_g.gd")},
	{"key": "H", "name": "Whisper Wheel", "script": preload("res://prototype/moment_h.gd")},
	{"key": "I", "name": "Lantern Shelf", "script": preload("res://prototype/moment_i.gd")},
]
const SCENARIOS := [
	{"key": "guard", "label": "Guard", "card": 1},
	{"key": "priest", "label": "Priest", "card": 2},
	{"key": "baron", "label": "Baron", "card": 3},
	{"key": "prince", "label": "Prince", "card": 5},
	{"key": "king", "label": "King", "card": 6},
]
const PROMPTS := {
	"guard": "Choose a seat to Guard.",
	"priest": "Choose whose hand to look at.",
	"baron": "Choose who to challenge.",
	"prince": "Choose who receives the Prince.",
	"king": "Choose whose hand to trade with.",
}

var state: Dictionary = {}
var _scenario: String = "guard"
var _variant_index: int = 0
var _variant: Control = null
var _variant_label: Label
var _overlay: Control
var _overlay_text: Label
var _scenario_buttons: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := Backdrop.new()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_switcher()
	_build_overlay()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--variant="):
			var key: String = arg.split("=")[1].to_upper()
			for i in VARIANTS.size():
				if VARIANTS[i].key == key:
					_variant_index = i
		elif arg.begins_with("--scenario="):
			_scenario = arg.split("=")[1].to_lower()
	_mount_variant()
	for arg in OS.get_cmdline_user_args():
		if arg == "--choose-target":
			_on_seat_clicked("wren")
		elif arg.begins_with("--pick="):
			_on_rank_chosen(int(arg.split("=")[1]))
	print("Moments prototype ready — G Fanned Accusation · H Whisper Wheel · I Lantern Shelf (←/→ = variant, 1-5 = card moment, Space = your turn → target)")


func _make_state(scenario: String) -> Dictionary:
	var card: int = 1
	for s in SCENARIOS:
		if s.key == scenario:
			card = int(s.card)
	var filler := 5 if scenario != "prince" else 6
	return {
		"room": "KESTREL",
		"round": 3,
		"deck": 7,
		"players": [
			{"id": "tom", "name": "Tom", "letter": "T", "robot": false, "self": true, "tokens": 2, "target": 5, "protected": false, "out": false, "discards": [4], "hand_count": 2},
			{"id": "priya", "name": "Priya", "letter": "P", "robot": false, "self": false, "tokens": 1, "target": 5, "protected": false, "out": false, "discards": [2], "hand_count": 2},
			{"id": "wren", "name": "Wren", "letter": "W", "robot": true, "self": false, "tokens": 0, "target": 5, "protected": false, "out": false, "discards": [3], "hand_count": 2},
		],
		"turn": "tom",
		"hand": [card, filler],
		"selected": 0,
		"prompt_kind": "target",
		"prompt_text": str(PROMPTS.get(scenario, "Choose a target.")),
		"prompt_note": "Priya is shielded until her next turn — Wren is the only legal target.",
		"target_pid": "wren",
		"caption": "Round 3 — your turn.",
		"caption_short": "Round 3 — your turn.",
		"chronicle": ["Priya wins round 1 with the Baron.", "Tom wins round 2 with the Princess."],
		"scenario": scenario,
		"scenario_card": card,
		"last_played": null,
	}


func _build_switcher() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#0b1220")
	sb.border_color = Color("#38bdf8")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 10
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)
	panel.position = Vector2(300, 6)
	panel.size = Vector2(1320, 48)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	var prev := _proto_button("←", 20)
	prev.pressed.connect(func(): _cycle_variant(-1))
	row.add_child(prev)
	_variant_label = Label.new()
	_variant_label.custom_minimum_size = Vector2(240, 0)
	_variant_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_variant_label.add_theme_font_override("font", Paint.hud_font())
	_variant_label.add_theme_font_size_override("font_size", 20)
	_variant_label.add_theme_color_override("font_color", Color("#f8fafc"))
	row.add_child(_variant_label)
	var next := _proto_button("→", 20)
	next.pressed.connect(func(): _cycle_variant(1))
	row.add_child(next)
	var sep := Label.new()
	sep.text = "  |  "
	sep.add_theme_color_override("font_color", Color("#475569"))
	row.add_child(sep)
	for s in SCENARIOS:
		var b := _proto_button(str(s.label), 18)
		var key: String = str(s.key)
		b.pressed.connect(func(): _load_scenario(key))
		row.add_child(b)
		_scenario_buttons.append({"key": key, "button": b})


func _proto_button(text: String, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", Paint.hud_font())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color("#e2e8f0"))
	b.add_theme_color_override("font_hover_color", Color("#38bdf8"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#111a2e")
	sb.border_color = Color("#334155")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	return b


func _build_overlay() -> void:
	_overlay = Control.new()
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.z_index = 60
	_overlay.visible = false
	add_child(_overlay)
	var scrim := ColorRect.new()
	scrim.color = Color(0.02, 0.01, 0.015, 0.72)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			_overlay.visible = false)
	_overlay.add_child(scrim)
	var scroll := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#efe0c0")
	sb.border_color = Color("#b08a3c")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 44
	sb.content_margin_right = 44
	sb.content_margin_top = 36
	sb.content_margin_bottom = 36
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = 24
	scroll.add_theme_stylebox_override("panel", sb)
	scroll.position = Vector2(480, 140)
	scroll.size = Vector2(960, 760)
	_overlay.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	scroll.add_child(box)
	var title := Label.new()
	title.text = "THE CHRONICLE"
	title.add_theme_font_override("font", Paint.display_font())
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color("#5a1a1e"))
	box.add_child(title)
	_overlay_text = Label.new()
	_overlay_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_text.add_theme_font_override("font", Paint.hud_font())
	_overlay_text.add_theme_font_size_override("font_size", 25)
	_overlay_text.add_theme_color_override("font_color", Color("#2a1a12"))
	_overlay_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_overlay_text)
	var close := Button.new()
	close.text = "Close"
	close.flat = true
	close.add_theme_font_override("font", Paint.hud_font())
	close.add_theme_font_size_override("font_size", 22)
	close.add_theme_color_override("font_color", Color("#5a1a1e"))
	close.pressed.connect(func(): _overlay.visible = false)
	box.add_child(close)


func _mount_variant() -> void:
	if _variant != null:
		_variant.queue_free()
		_variant = null
	state = _make_state(_scenario)
	var v: Dictionary = VARIANTS[_variant_index]
	var node: Control = (v.script as GDScript).new()
	_variant = node
	add_child(node)
	move_child(node, 1)
	node.bind(state)
	node.seat_clicked.connect(_on_seat_clicked)
	node.rank_chosen.connect(_on_rank_chosen)
	node.overlay_requested.connect(_on_overlay_requested)
	_variant_label.text = "%s · %s" % [v.key, v.name]
	for entry in _scenario_buttons:
		var b: Button = entry.button
		b.add_theme_color_override("font_color", Color("#38bdf8") if str(entry.key) == _scenario else Color("#e2e8f0"))


func _load_scenario(scenario: String) -> void:
	_scenario = scenario
	_mount_variant()


func _cycle_variant(dir: int) -> void:
	_variant_index = (_variant_index + dir + VARIANTS.size()) % VARIANTS.size()
	_mount_variant()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_LEFT:
			_cycle_variant(-1)
		elif event.keycode == KEY_RIGHT:
			_cycle_variant(1)
		elif event.keycode == KEY_SPACE:
			if state.prompt_kind == "target":
				_on_seat_clicked("wren")
		elif event.keycode == KEY_ESCAPE:
			_overlay.visible = false
		elif event.keycode >= KEY_1 and event.keycode <= KEY_5:
			var idx: int = event.keycode - KEY_1
			if idx >= 0 and idx < SCENARIOS.size():
				_load_scenario(str(SCENARIOS[idx].key))


func _on_overlay_requested(which: String) -> void:
	if which == "log":
		var lines: Array = state.chronicle.duplicate()
		lines.append(state.caption)
		_overlay_text.text = "\n\n".join(lines)
	else:
		_overlay_text.text = "(chat over this prototype is out of scope)"
	_overlay.visible = true


func _on_seat_clicked(pid: String) -> void:
	if state.prompt_kind != "target" or pid != state.target_pid:
		return
	if state.scenario == "guard":
		state.prompt_kind = "guard_choice"
		state.prompt_text = "Name the card you think Wren holds."
		state.prompt_note = _variant.choice_hint
		_variant.refresh()
	else:
		state.prompt_kind = ""
		state.prompt_text = ""
		state.prompt_note = ""
		state.target_pid = ""
		_variant.refresh()
		_variant.play_scenario()


func _on_rank_chosen(rank: int) -> void:
	if state.prompt_kind != "guard_choice":
		return
	state.prompt_kind = ""
	state.prompt_text = ""
	state.prompt_note = ""
	state.target_pid = ""
	_variant.refresh()
	_variant.resolve_guard(rank)
