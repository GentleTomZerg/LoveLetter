## THROWAWAY PROTOTYPE — Variant G: "Fanned Accusation".
## Candlelit Parlour base + Guard's "name a card" choice as a fan of real card
## faces rising from the table in front of you; hover lifts a card in the fan,
## click to accuse.
extends "res://prototype/proto_moment_base.gd"

func _ready() -> void:
	choice_hint = "Point at a card in the fan to accuse Wren."


func _layout_choice_prompt() -> void:
	_prompt.position = Vector2(300, 358)
	_prompt_note.position = Vector2(360, 400)


func _build_choice_cards() -> void:
	var pivot := Vector2(960, 1160)
	var radius := 630.0
	var ranks := [2, 3, 4, 5, 6, 7, 8]
	var n := ranks.size()
	for i in n:
		var a := deg_to_rad(-28.0 + 56.0 * float(i) / float(n - 1))
		var pos := pivot + Vector2(sin(a) * radius, -cos(a) * radius)
		var dir := (pos - pivot).normalized()
		_add_choice_card(int(ranks[i]), pos, a, Vector2(146, 208), i, dir, 30.0, 1.10)
