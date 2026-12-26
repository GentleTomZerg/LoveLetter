## THROWAWAY PROTOTYPE — Love Letter Godot table redesign.
## Three radically different tabletop UI variants on fake game state,
## switchable with the floating bar (or ← / →); Space advances the scripted
## game moments so you can feel the motion and narration.
##
## Run: npm run godot:prototype   (or: godot --path packages/client-godot res://prototype/ui_prototype.tscn)
extends Control

const Paint = preload("res://prototype/proto_paint.gd")
const Backdrop = preload("res://theme/court_backdrop.gd")
const VARIANTS := [
	{"key": "A", "name": "Diegetic Table", "script": preload("res://prototype/variant_a.gd")},
	{"key": "B", "name": "Court Ledger", "script": preload("res://prototype/variant_b.gd")},
	{"key": "C", "name": "Spotlight Stage", "script": preload("res://prototype/variant_c.gd")},
	{"key": "D", "name": "Ledger & Stage", "script": preload("res://prototype/variant_d.gd")},
	{"key": "E", "name": "Ledger & Salon", "script": preload("res://prototype/variant_e.gd")},
	{"key": "F", "name": "Candlelit Parlour", "script": preload("res://prototype/variant_f.gd")},
]

const CARD_NAMES := {1: "Guard", 2: "Priest", 3: "Baron", 4: "Handmaid", 5: "Prince", 6: "King", 7: "Countess", 8: "Princess"}

const EVENTS := [
	{
		"kind": "play", "actor": "priya", "card": 4, "protect": "priya", "next_turn": "wren",
		"caption": "Priya plays the Handmaid — no one can choose her until her next turn.",
		"short": "Priya plays Handmaid — she is shielded", "impact": "priya",
	},
	{
		"kind": "play", "actor": "wren", "card": 1, "next_turn": "tom",
		"caption": "Wren plays the Guard on Tom and names the Priest. Tom shows the Baron — the guess misses.",
		"short": "Wren's Guard misses — no Priest", "impact": "tom",
	},
	{
		"kind": "prompt", "turn": "tom", "prompt_kind": "play",
		"prompt_text": "Your turn — choose a card to play.",
		"caption": "Tom draws and holds the Guard and the Prince.",
		"short": "", "impact": "tom",
	},
	{
		"kind": "play", "actor": "tom", "next_turn": "priya", "unprotect": "priya",
		"caption": "", "short": "", "impact": "wren",
	},
]

var state: Dictionary = {}
var _variant_index: int = 0
var _variant: Control = null
var _event_index: int = 0
var _variant_label: Label
var _switcher: PanelContainer
var _overlay: Control
var _overlay_text: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := Backdrop.new()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_reset_state()
	_build_switcher()
	_build_overlay()
	var start_event := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--variant="):
			var key: String = arg.split("=")[1].to_upper()
			for i in VARIANTS.size():
				if VARIANTS[i].key == key:
					_variant_index = i
		elif arg.begins_with("--event="):
			start_event = int(arg.split("=")[1])
	_mount_variant()
	for i in start_event:
		_advance()
	if "--card0" in OS.get_cmdline_user_args():
		_on_card_selected(0)
	if "--rank" in OS.get_cmdline_user_args():
		_on_seat_clicked("wren")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pick="):
			_on_rank_chosen(int(arg.split("=")[1]))
	print("UI prototype ready — variants: A Diegetic Table · B Court Ledger · C Spotlight Stage (←/→, Space = next moment)")


func _reset_state() -> void:
	state = {
		"room": "KESTREL",
		"round": 3,
		"deck": 9,
		"players": [
			{"id": "tom", "name": "Tom", "letter": "T", "robot": false, "self": true, "tokens": 2, "target": 5, "protected": false, "out": false, "discards": [4], "hand_count": 2},
			{"id": "priya", "name": "Priya", "letter": "P", "robot": false, "self": false, "tokens": 1, "target": 5, "protected": false, "out": false, "discards": [2], "hand_count": 2},
			{"id": "wren", "name": "Wren", "letter": "W", "robot": true, "self": false, "tokens": 0, "target": 5, "protected": false, "out": false, "discards": [3], "hand_count": 2},
		],
		"turn": "priya",
		"hand": [1, 5],
		"selected": -1,
		"prompt_kind": "",
		"prompt_text": "",
		"prompt_note": "",
		"target_pid": "",
		"caption": "Round 3 — Priya holds the first turn.",
		"caption_short": "Round 3 — Priya holds the first turn.",
		"caption_markup": "Round 3 — Priya holds the first turn.",
		"last_impact": "",
		"guard_guess": 0,
		"chronicle": [
			"Priya wins round 1 with the Baron.",
			"Tom wins round 2 with the Princess.",
		],
		"last_played": null,
	}
	_event_index = 0


func _player(pid: String) -> Dictionary:
	for p in state.players:
		if p.id == pid:
			return p
	return {}


func _build_switcher() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_switcher = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#0b1220")
	sb.border_color = Color("#38bdf8")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 10
	_switcher.add_theme_stylebox_override("panel", sb)
	layer.add_child(_switcher)
	_switcher.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_switcher.position = Vector2(960 - 360, 6)
	_switcher.size = Vector2(720, 48)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	_switcher.add_child(row)
	var prev := _proto_button("←", 20)
	prev.pressed.connect(func(): _cycle_variant(-1))
	row.add_child(prev)
	_variant_label = Label.new()
	_variant_label.custom_minimum_size = Vector2(280, 0)
	_variant_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_variant_label.add_theme_font_override("font", Paint.hud_font())
	_variant_label.add_theme_font_size_override("font_size", 20)
	_variant_label.add_theme_color_override("font_color", Color("#f8fafc"))
	row.add_child(_variant_label)
	var next := _proto_button("→", 20)
	next.pressed.connect(func(): _cycle_variant(1))
	row.add_child(next)
	var sep := Label.new()
	sep.text = " | "
	sep.add_theme_color_override("font_color", Color("#475569"))
	row.add_child(sep)
	var advance := _proto_button("Next moment  (Space)", 18)
	advance.pressed.connect(func(): _advance())
	row.add_child(advance)
	var reset := _proto_button("Reset", 18)
	reset.pressed.connect(func(): _reset_all())
	row.add_child(reset)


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
	var v: Dictionary = VARIANTS[_variant_index]
	var node: Control = (v.script as GDScript).new()
	_variant = node
	add_child(node)
	move_child(node, 1)
	node.bind(state)
	node.card_selected.connect(_on_card_selected)
	node.seat_clicked.connect(_on_seat_clicked)
	node.rank_chosen.connect(_on_rank_chosen)
	node.overlay_requested.connect(_on_overlay_requested)
	_variant_label.text = "%s · %s" % [v.key, v.name]


func _cycle_variant(dir: int) -> void:
	_variant_index = (_variant_index + dir + VARIANTS.size()) % VARIANTS.size()
	_mount_variant()


func _reset_all() -> void:
	_reset_state()
	_mount_variant()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_LEFT:
			_cycle_variant(-1)
		elif event.keycode == KEY_RIGHT:
			_cycle_variant(1)
		elif event.keycode == KEY_SPACE:
			_advance()
		elif event.keycode == KEY_ESCAPE:
			_overlay.visible = false


func _on_overlay_requested(which: String) -> void:
	if which == "log":
		var lines: Array = state.chronicle.duplicate()
		lines.append(state.caption)
		_overlay_text.text = "\n\n".join(lines)
		_overlay.visible = true
	else:
		_overlay_text.text = "(chat over this prototype is out of scope)"
		_overlay.visible = true


func _markup(text: String) -> String:
	var out := text
	for pname in ["Priya", "Wren", "Tom"]:
		out = out.replace(pname, "[b]%s[/b]" % pname)
	for rank in [1, 2, 3, 4, 5, 6, 7, 8]:
		var cname: String = CARD_NAMES[rank]
		out = out.replace(cname, "[color=#e6c862]%s[/color]" % cname)
	return out


func _set_caption(full: String, short: String, impact: String) -> void:
	state.caption = full
	state.caption_short = short
	state.caption_markup = _markup(full)
	state.last_impact = impact


func _on_card_selected(index: int) -> void:
	if state.turn != "tom" or state.prompt_kind == "":
		return
	if state.prompt_kind == "target" and state.selected == index:
		state.selected = -1
		state.prompt_kind = "play"
		state.prompt_text = "Your turn — choose a card to play."
		state.prompt_note = ""
		state.target_pid = ""
	elif state.prompt_kind == "play" or state.prompt_kind == "card":
		state.selected = index
		state.prompt_kind = "target"
		var card_name: String = CARD_NAMES.get(int(state.hand[index]), "card")
		if card_name == "Guard":
			state.prompt_text = "Choose a seat to Guard."
		elif card_name == "Prince":
			state.prompt_text = "Choose who receives the Prince."
		else:
			state.prompt_text = "Choose a target for the %s." % card_name
		state.target_pid = "wren"
		state.prompt_note = "Priya is shielded until her next turn — Wren is the only legal target."
	_variant.refresh()


func _on_seat_clicked(pid: String) -> void:
	if state.prompt_kind != "target" or pid != state.target_pid:
		return
	if _event_index != EVENTS.size() - 1:
		return
	var selected_rank := -1
	if state.selected >= 0 and state.selected < state.hand.size():
		selected_rank = int(state.hand[state.selected])
	if selected_rank == 1 and _variant.use_rank_step:
		state.prompt_kind = "rank"
		state.prompt_text = "Name the card you think Wren holds."
		state.prompt_note = "A Guard cannot name another Guard."
		_variant.refresh()
		return
	_advance()


func _on_rank_chosen(rank: int) -> void:
	if state.prompt_kind != "rank":
		return
	state.guard_guess = rank
	_advance()


func _advance() -> void:
	if _event_index >= EVENTS.size():
		_reset_state()
		_mount_variant()
		return
	var ev: Dictionary = EVENTS[_event_index].duplicate()
	if ev.kind == "prompt":
		state.chronicle.append(state.caption)
		state.turn = ev.turn
		state.prompt_kind = ev.prompt_kind
		state.prompt_text = ev.prompt_text
		state.prompt_note = ""
		_set_caption(ev.caption, ev.short, ev.impact)
		_event_index += 1
		_variant.refresh()
		return
	# Play event.
	var actor: Dictionary = _player(ev.actor)
	var card: int = int(ev.get("card", 0))
	if ev.actor == "tom":
		var idx: int = state.selected if state.selected >= 0 else 0
		if idx < state.hand.size():
			card = int(state.hand[idx])
			state.hand.remove_at(idx)
		state.selected = -1
		if card == 0:
			card = 1
		ev.card = card
	var caption: String = ev.caption
	var short: String = ev.short
	var guess_rank: int = int(state.get("guard_guess", 0))
	if ev.actor == "tom":
		var cname: String = CARD_NAMES.get(card, "card")
		if cname == "Guard":
			var g := guess_rank if guess_rank > 0 else 2
			var gname: String = CARD_NAMES.get(g, "Priest")
			if g == 4:
				caption = "Tom plays the Guard on Wren and names the Handmaid. Wren shows the Handmaid — Wren is out of the round."
				short = "Wren is out — Handmaid named"
				var wren := _player("wren")
				wren.out = true
				wren.revealed = 4
				wren.hand_count = 0
			else:
				caption = "Tom plays the Guard on Wren and names the %s. Wren shows the Handmaid — the guess misses." % gname
				short = "Guard misses — Wren shows Handmaid"
		elif cname == "Prince":
			caption = "Tom plays the Prince on Wren — she discards the Handmaid and draws a fresh card."
			short = "Prince on Wren — she redraws"
		else:
			caption = "Tom plays the %s." % cname
			short = "Tom plays %s" % cname
	state.chronicle.append(state.caption)
	actor.discards.append(card)
	if ev.actor == "tom":
		actor.hand_count = maxi(1, state.hand.size())
	else:
		actor.hand_count = maxi(1, int(actor.hand_count) - 1)
	state.deck = maxi(0, int(state.deck) - 1)
	if ev.has("protect"):
		_player(ev.protect).protected = true
	if ev.has("unprotect"):
		_player(ev.unprotect).protected = false
	state.turn = ev.next_turn
	state.prompt_kind = ""
	state.prompt_text = ""
	state.prompt_note = ""
	state.target_pid = ""
	state.guard_guess = 0
	_set_caption(caption, short, ev.impact)
	state.last_played = {"actor": ev.actor, "card": card}
	_event_index += 1
	_variant.on_event(ev)
