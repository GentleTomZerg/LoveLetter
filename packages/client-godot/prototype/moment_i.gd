## THROWAWAY PROTOTYPE — Variant I: "Lantern Shelf".
## Candlelit Parlour base + Guard's "name a card" choice as seven face-down
## cards on a curved shelf; moving the mouse across one turns it face-up and
## lifts it like lantern light, click to accuse.
extends "res://prototype/proto_moment_base.gd"

func _ready() -> void:
	choice_hint = "Move across the cards to turn one over — click to accuse."


func _layout_choice_prompt() -> void:
	_prompt.position = Vector2(300, 592)
	_prompt_note.position = Vector2(360, 636)


func _build_choice_cards() -> void:
	var pivot := Vector2(960, 1340)
	var radius := 860.0
	var ranks := [2, 3, 4, 5, 6, 7, 8]
	var n := ranks.size()
	for i in n:
		var a := deg_to_rad(-16.0 + 32.0 * float(i) / float(n - 1))
		var pos := pivot + Vector2(sin(a) * radius, -cos(a) * radius)
		_add_choice_card(int(ranks[i]), pos, a * 0.75, Vector2(128, 184), i, Vector2(0, -1), 34.0, 1.22, true)
