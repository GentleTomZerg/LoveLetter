## Shared helpers for the view-state tests (not a test file — the runner only
## discovers `tests/test_*.gd`).
extends RefCounted

const View = preload("res://game/view.gd")
const Packets = preload("res://net/packets.gd")

const CARD_NAMES := {
	1: "Guard",
	2: "Priest",
	3: "Baron",
	4: "Handmaid",
	5: "Prince",
	6: "King",
	7: "Countess",
	8: "Princess",
}

## A wire-shaped card dict, e.g. `card(1)` -> Guard.
static func card(rank: int) -> Dictionary:
	return {"rank": rank, "name": CARD_NAMES[rank]}


## A two-seat snapshot-shaped view dict (p0 = Alice/self, p1 = Bob/other).
static func base_view_dict(self_id: String = "p0", other_id: String = "p1") -> Dictionary:
	var players: Array = []
	var roster: Dictionary = {}
	var seats := [
		{"id": self_id, "name": "Alice"},
		{"id": other_id, "name": "Bob"},
	]
	for seat in seats:
		players.append({
			"id": seat["id"],
			"name": seat["name"],
			"robot": false,
			"tokens": 0,
			"out": false,
			"protected": false,
			"discardPile": [],
			"handCount": 0,
		})
		roster[seat["id"]] = seat["name"]
	return {
		"phase": "round",
		"roomCode": "AAAA",
		"capacity": 2,
		"tokenTarget": 7,
		"roundNumber": 1,
		"players": players,
		"currentTurn": self_id,
		"pendingChoice": null,
		"deckCount": 10,
		"burnedCount": 1,
		"faceUpRemoved": [],
		"roundWinnerIds": [],
		"matchWinnerId": null,
		"hand": [],
		"log": [],
		"logSeq": 0,
		"roster": roster,
	}


static func base_view(self_id: String = "p0", other_id: String = "p1"):
	return View.view_from_dict(base_view_dict(self_id, other_id))


## Canonical JSON for comparing expected fixture views (JSON numbers parse as
## floats in Godot; integral floats normalize to ints).
static func canonical(value: Variant) -> String:
	return JSON.stringify(_normalize(value))


## Same comparison ignoring the client-side log (a snapshot-sourced view has
## an empty log while a kept-view fold carries history).
static func canonical_game_state(view_dict: Dictionary) -> String:
	var stripped := view_dict.duplicate(true)
	stripped.erase("log")
	stripped.erase("logSeq")
	return canonical(stripped)


static func _normalize(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			if is_finite(value) and value == floor(value):
				return int(value)
			return value
		TYPE_DICTIONARY:
			var out: Dictionary = {}
			for key in value:
				out[str(key)] = _normalize(value[key])
			return out
		TYPE_ARRAY:
			var out: Array = []
			for item in value:
				out.append(_normalize(item))
			return out
		_:
			return value
