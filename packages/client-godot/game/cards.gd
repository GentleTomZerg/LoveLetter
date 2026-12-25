## Localized card names and rank lookup — a port of the name half of
## `packages/client/src/i18n/cards.ts`. Locale-keyed so adding zh is data only
## (G14 defers zh in v1); `tests/test_messages.gd` compares the en table with
## the fixture generated from core's `CARD_INFO`.
extends RefCounted

const DEFAULT_LOCALE := "en"

const NAMES := {
	"en": {
		1: "Guard",
		2: "Priest",
		3: "Baron",
		4: "Handmaid",
		5: "Prince",
		6: "King",
		7: "Countess",
		8: "Princess",
	},
}

## "Guard" for rank 1 … "Princess" for rank 8; unknown ranks stringify.
static func card_name(rank: int, locale: String = DEFAULT_LOCALE) -> String:
	var names: Dictionary = NAMES.get(locale, NAMES[DEFAULT_LOCALE])
	return str(names.get(rank, rank))

## Reverse lookup (used by the draw log line, which carries the card's name);
## returns 0 when the name is unknown.
static func rank_by_name(card: String, locale: String = DEFAULT_LOCALE) -> int:
	var names: Dictionary = NAMES.get(locale, NAMES[DEFAULT_LOCALE])
	for rank in names:
		if names[rank] == card:
			return int(rank)
	return 0
