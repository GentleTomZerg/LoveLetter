## Test double for a moment scene: implements the ticket 06 contract
## (`play(context)`, `finish_now()`, signal `finished`) and records calls.
extends Control

signal finished

var moment = null
var context: Dictionary = {}
var play_count := 0
var finish_count := 0
var finished_count := 0
var active := false

func play(p_context: Dictionary) -> void:
	play_count += 1
	context = p_context
	moment = p_context.get("moment")
	active = true
	if bool(p_context.get("reduced_motion", false)):
		finish_now()

func finish_now() -> void:
	finish_count += 1
	if not active:
		return
	active = false
	finished_count += 1
	finished.emit()
