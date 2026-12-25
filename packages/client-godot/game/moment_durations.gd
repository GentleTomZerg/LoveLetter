## Duration budget for reusable moment pieces (ticket 06, ADR-0011/0014).
##
## Every piece stays short and bounded: ordinary beats ~0.6–1.5s, banners
## ~2.8s, and no single moment exceeds the server's round-advance slot floor
## (ADVANCE_SLOT_MS = 3500ms). `tests/test_director.gd` asserts these bounds
## so drift fails loudly; changing a duration must re-check the server slots.
extends RefCounted

## Server pacing floors (packages/server/src/app.ts, ADR-0011).
const NARRATION_SLOT_MS := 4800
const ADVANCE_SLOT_MS := 3500

## Reusable visual pieces and their authored durations in milliseconds.
const PIECES := {
	"deal": 700,
	"draw": 900,
	"play": 800,
	"discard": 900,
	"reveal": 1000,
	"peek": 1200,
	"guard": 1400,
	"baron": 1500,
	"eliminate": 1100,
	"round_banner": 2800,
	"match_banner": 2800,
	"token_fly": 900,
}

## Which piece narrates each Moment kind. `line` has no visual piece.
const MOMENT_PIECES := {
	"play": "play",
	"draw": "draw",
	"peek": "peek",
	"guard": "guard",
	"baron": "baron",
	"prince": "play",
	"king": "play",
	"discard": "discard",
	"reveal": "reveal",
	"eliminate": "eliminate",
	"round": "round_banner",
	"match": "match_banner",
}

## Piece paths for the reusable `.tscn` scenes.
const PIECE_SCENES := {
	"deal": "res://game/moments/deal.tscn",
	"draw": "res://game/moments/draw.tscn",
	"play": "res://game/moments/play.tscn",
	"discard": "res://game/moments/discard.tscn",
	"reveal": "res://game/moments/reveal.tscn",
	"peek": "res://game/moments/peek.tscn",
	"guard": "res://game/moments/guard.tscn",
	"baron": "res://game/moments/baron.tscn",
	"eliminate": "res://game/moments/eliminate.tscn",
	"round_banner": "res://game/moments/round_banner.tscn",
	"match_banner": "res://game/moments/match_banner.tscn",
	"token_fly": "res://game/moments/token_fly.tscn",
}


static func piece_for_moment(kind: String) -> String:
	return str(MOMENT_PIECES.get(kind, ""))


static func duration_for_piece(piece: String) -> int:
	return int(PIECES.get(piece, 0))


static func duration_for_moment(moment) -> int:
	if moment == null:
		return 0
	return duration_for_piece(piece_for_moment(moment.kind))


static func scene_path_for_piece(piece: String) -> String:
	return str(PIECE_SCENES.get(piece, ""))
