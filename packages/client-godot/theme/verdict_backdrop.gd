## Backdrop art for the end-of-round / end-of-match / leave-confirm overlays.
## Felt verdict: dimmed table + a single wax seal ornament above the verdict.
## Letter verdict (leave confirm): dimmed table + a parchment letter with seal.
extends Control

const Paint = preload("res://theme/table_paint.gd")

@export var letter: bool = false

var _time0 := 0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	_time0 = Time.get_ticks_msec()

func _process(_delta: float) -> void:
	if visible:
		queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1920, 1080), Color(0.02, 0.01, 0.015, 0.60))
	if letter:
		Paint.parchment(self, Vector2(960, 424), Vector2(740, 320), -0.014, true)
		Paint.wax_seal(self, Vector2(960 + 740 * 0.5 - 62, 424 + 320 * 0.5 - 52), 32, "heart")
	else:
		var pulse := 0.5 + 0.5 * sin((Time.get_ticks_msec() - _time0) / 1000.0 * 2.2)
		Paint.glow(self, Vector2(960, 286), 150, 110, Paint.GOLD_BRIGHT, 0.22 + 0.06 * pulse)
		Paint.wax_seal(self, Vector2(960, 282), 30, "heart")
