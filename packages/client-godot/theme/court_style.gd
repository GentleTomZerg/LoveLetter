## Shared visual vocabulary for the native Godot UI (oxblood & gold court
## dashboard): deep glass panels, gold trim, soft shadows, wax-seal buttons.
extends RefCounted

const Palette = preload("res://theme/palette.gd")
const TokenSeals = preload("res://theme/token_seals.gd")
const Messages = preload("res://game/messages.gd")

const DEEP := Color("#120608")
const PANEL_DARK := Color(0.086, 0.031, 0.039, 0.92)
const PANEL_GLASS := Color(0.086, 0.031, 0.039, 0.78)
const PANEL_WARM := Color("#2a1216")
const GOLD_BRIGHT := Color("#e6c862")
const GOLD_DIM := Color("#8a6e22")
const PARCHMENT_DIM := Color("#cbb995")

static func panel(
	bg: Color = PANEL_DARK,
	border: Color = Palette.GOLD,
	border_width: int = 2,
	radius: int = 16,
	shadow: int = 14,
	margin_h: int = 16,
	margin_v: int = 12,
) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.border_width_left = border_width
	box.border_width_top = border_width
	box.border_width_right = border_width
	box.border_width_bottom = border_width
	box.corner_radius_top_left = radius
	box.corner_radius_top_right = radius
	box.corner_radius_bottom_left = radius
	box.corner_radius_bottom_right = radius
	box.shadow_color = Color(0, 0, 0, 0.55)
	box.shadow_size = shadow
	box.shadow_offset = Vector2(0, 5)
	box.content_margin_left = margin_h
	box.content_margin_right = margin_h
	box.content_margin_top = margin_v
	box.content_margin_bottom = margin_v
	return box

static func apply_panel(control: Control, bg: Color = PANEL_DARK, border: Color = Palette.GOLD, border_width: int = 2, radius: int = 16, shadow: int = 14, margin_h: int = 16, margin_v: int = 12) -> void:
	if control == null:
		return
	control.add_theme_stylebox_override("panel", panel(bg, border, border_width, radius, shadow, margin_h, margin_v))

static func style_button(button: Button, variant: String = "normal") -> void:
	if button == null:
		return
	var bg := Palette.WALNUT
	var hover := Palette.OXBLOOD
	var pressed := Palette.WAX_SEAL
	var border := Palette.GOLD
	var font_color := Palette.PARCHMENT
	if variant == "primary":
		bg = Color("#6f1c20")
		hover = Color("#8f2829")
		pressed = Palette.WAX_SEAL
		border = GOLD_BRIGHT
	elif variant == "danger":
		bg = Color("#5e1418")
		hover = Palette.WAX_SEAL
		pressed = Color("#6a1010")
		border = GOLD_BRIGHT
	elif variant == "ghost":
		bg = Color(0.08, 0.03, 0.04, 0.65)
		hover = Color(0.16, 0.055, 0.07, 0.9)
		pressed = Palette.OXBLOOD
		border = Color(Palette.GOLD, 0.65)
	button.add_theme_stylebox_override("normal", panel(bg, border, 2, 12, 6, 18, 9))
	button.add_theme_stylebox_override("hover", panel(hover, GOLD_BRIGHT, 2, 12, 8, 18, 9))
	button.add_theme_stylebox_override("pressed", panel(pressed, GOLD_BRIGHT, 2, 12, 4, 18, 9))
	button.add_theme_stylebox_override("focus", panel(Color(0, 0, 0, 0), GOLD_BRIGHT, 2, 12, 0, 18, 9))
	button.add_theme_stylebox_override("disabled", panel(Color(0.08, 0.035, 0.04, 0.72), Color(Palette.GOLD, 0.24), 1, 12, 0, 18, 9))
	button.add_theme_color_override("font_color", font_color)
	button.add_theme_color_override("font_hover_color", Color("#fff3d4"))
	button.add_theme_color_override("font_pressed_color", Color("#fff3d4"))
	button.add_theme_color_override("font_disabled_color", Color(Palette.PARCHMENT, 0.55))
	button.add_theme_font_size_override("font_size", 21)

static func badge(text: String, background: Color = Palette.WAX_SEAL, font_size: int = 13) -> PanelContainer:
	var badge := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = background
	box.border_color = Palette.GOLD
	box.border_width_left = 1
	box.border_width_top = 1
	box.border_width_right = 1
	box.border_width_bottom = 1
	box.corner_radius_top_left = 8
	box.corner_radius_top_right = 8
	box.corner_radius_bottom_left = 8
	box.corner_radius_bottom_right = 8
	box.content_margin_left = 7
	box.content_margin_right = 7
	box.content_margin_top = 1
	box.content_margin_bottom = 1
	badge.add_theme_stylebox_override("panel", box)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Palette.PARCHMENT)
	badge.add_child(label)
	return badge

## Fill an HBox with wax-seal tokens + a compact count label.
static func fill_token_row(row: HBoxContainer, tokens: int, target: int) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	row.add_theme_constant_override("separation", 6)
	var seals = TokenSeals.new()
	seals.setup(tokens, target)
	row.add_child(seals)
	var count := Label.new()
	count.text = "%d / %d" % [tokens, target]
	count.add_theme_font_size_override("font_size", 16)
	count.add_theme_color_override("font_color", GOLD_BRIGHT)
	row.add_child(count)
	row.tooltip_text = Messages.t(Messages.DEFAULT_LOCALE, "table.tokensTitle")

static func style_input(line_edit: LineEdit) -> void:
	if line_edit == null:
		return
	line_edit.add_theme_stylebox_override("normal", panel(Color(0.07, 0.028, 0.034, 0.92), Color(Palette.GOLD, 0.55), 1, 10, 0, 12, 8))
	line_edit.add_theme_stylebox_override("focus", panel(Color(0.09, 0.035, 0.04, 0.96), GOLD_BRIGHT, 2, 10, 0, 12, 8))
	line_edit.add_theme_color_override("font_color", Palette.PARCHMENT)
	line_edit.add_theme_color_override("font_placeholder_color", Color(Palette.PARCHMENT, 0.42))
	line_edit.add_theme_font_size_override("font_size", 19)
