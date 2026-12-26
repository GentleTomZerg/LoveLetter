## THROWAWAY PROTOTYPE — Variant H: "Whisper Wheel".
## Candlelit Parlour base + Guard's "name a card" choice as a ring of seven
## card faces orbiting the accused seat; hover enlarges the card you point at,
## click to accuse.
extends "res://prototype/proto_moment_base.gd"

func _ready() -> void:
	choice_hint = "Choose a card from the ring around Wren."


func _layout_choice_prompt() -> void:
	_prompt.position = Vector2(880, 592)
	_prompt_note.position = Vector2(880, 636)


func _build_choice_cards() -> void:
	var center: Vector2 = SEATS["wren"]
	var radius := 200.0
	var ranks := [2, 3, 4, 5, 6, 7, 8]
	var n := ranks.size()
	var start := -PI * 0.5 + PI * 2.0 / float(n) * 0.5
	for i in n:
		var a: float = start + TAU * float(i) / float(n)
		var dir := Vector2(cos(a), sin(a))
		var pos: Vector2 = center + dir * radius
		_add_choice_card(int(ranks[i]), pos, a + PI * 0.5, Vector2(88, 126), 5 + i, dir, 16.0, 1.55)
