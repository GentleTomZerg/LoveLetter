## English card names and rank lookup — shared by the log formatter and tests.
##
## Mirrors `CARD_INFO` in `packages/core/src/cards.ts` (names only for v1;
## effects/rules text arrives with any future manual/localization work).
extends RefCounted

const NAMES := {
	1: "Guard",
	2: "Priest",
	3: "Baron",
	4: "Handmaid",
	5: "Prince",
	6: "King",
	7: "Countess",
	8: "Princess",
}

## "Guard" for rank 1 … "Princess" for rank 8; unknown ranks stringify.
static func card_name(rank: int) -> String:
	return str(NAMES.get(rank, rank))

## Reverse lookup (used by the draw log line, which carries the card's name);
## returns 0 when the name is unknown.
static func rank_by_name(name: String) -> int:
	for rank in NAMES:
		if NAMES[rank] == name:
			return int(rank)
	return 0
