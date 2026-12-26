## Localized card names and rank lookup — a port of the name half of
## `packages/client/src/i18n/cards.ts`. Locale-keyed: `en` plus Simplified
## Chinese (`zh`, official Chinese edition names). `tests/test_messages.gd`
## compares the en table with `messages-en.json` and the zh table with
## `messages-zh.json`.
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
	"zh": {
		1: "守卫",
		2: "祭司",
		3: "男爵",
		4: "侍女",
		5: "王子",
		6: "国王",
		7: "伯爵夫人",
		8: "公主",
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
