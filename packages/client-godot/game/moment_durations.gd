## Duration budget for reusable moment pieces (tickets 06 + 13, ADR-0011 /
## ADR-0014 / ADR-0016).
##
## Every piece stays short and bounded: draw ≤ 1.5s, elimination ≤ 2.0s, and
## card-play moments (with the Action C hub-sentence prelude) ≤ 2.2s; round /
## match banners are 2.8s. No single moment exceeds the server's round-advance
## slot floor (ADVANCE_SLOT_MS = 3500ms). `tests/test_director.gd` asserts
## these bounds so drift fails loudly; changing a duration must re-check the
## server slots.
extends RefCounted

## Server pacing floors (packages/server/src/app.ts, ADR-0011).
const NARRATION_SLOT_MS := 4800
const ADVANCE_SLOT_MS := 3500

## Per-kind moment ceilings (G31, ADR-0016).
const MAX_CARD_PLAY_MS := 2200
const MAX_DRAW_MS := 1500
const MAX_ELIMINATE_MS := 2000
const MAX_BANNER_MS := 2800

## Reusable visual pieces and their authored durations in milliseconds.
const PIECES := {
	"deal": 700,
	"draw": 1000,
	"play": 1300,
	"discard": 1300,
	"reveal": 1000,
	"peek": 1800,
	"guard": 2200,
	"baron": 2100,
	"prince": 2100,
	"king": 1700,
	"eliminate": 2000,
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
	"prince": "prince",
	"king": "king",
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
	"prince": "res://game/moments/prince.tscn",
	"king": "res://game/moments/king.tscn",
	"eliminate": "res://game/moments/eliminate.tscn",
	"round_banner": "res://game/moments/round_banner.tscn",
	"match_banner": "res://game/moments/match_banner.tscn",
	"token_fly": "res://game/moments/token_fly.tscn",
}

const CARD_PLAY_PIECES := ["play", "discard", "peek", "guard", "baron", "prince", "king"]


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


## The ceiling for one piece: banners 2.8s, card-play 2.2s, elimination 2.0s,
## draw 1.5s, helper pieces (deal/token_fly/reveal) 1.5s.
static func ceiling_for_piece(piece: String) -> int:
	if piece == "round_banner" or piece == "match_banner":
		return MAX_BANNER_MS
	if piece == "eliminate":
		return MAX_ELIMINATE_MS
	if piece == "draw":
		return MAX_DRAW_MS
	if CARD_PLAY_PIECES.has(piece):
		return MAX_CARD_PLAY_MS
	return 1500
