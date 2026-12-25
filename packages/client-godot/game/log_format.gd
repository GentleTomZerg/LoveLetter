## Log formatting — a GDScript port of
## `packages/client/src/i18n/logFormat.ts` (ADR-0003).
##
## Structured LogEntry params (ids, ranks, flags) become locale-aware display
## lines. The view never carries display text; this is the single seam that
## renders it (for both the full log and the collapsed latest-event strip).
## Locale strings come from `game/messages.gd`.
extends RefCounted

const View = preload("res://game/view.gd")
const Cards = preload("res://game/cards.gd")
const Messages = preload("res://game/messages.gd")


## A room-activity line (playerGone/playerBack) with its socket arrival stamp —
## the shared clock that orders it against the game log.
class ActivityLine:
	var id: int
	var kind: String = "info"
	var params: Dictionary
	var arrival: int

	func _init(p_id: int = 0, p_what: String = "", p_arrival: int = 0) -> void:
		id = p_id
		params = {"what": p_what}
		arrival = p_arrival

	func as_entry() -> View.LogEntry:
		return View.LogEntry.new(id, kind, params)


## One merged display line: the entry, its stable UI key, and its arrival.
class MergedEntry:
	var key: String
	var entry: View.LogEntry
	var arrival: int

	func _init(p_key: String = "", p_entry: View.LogEntry = null, p_arrival: int = 0) -> void:
		key = p_key
		entry = p_entry
		arrival = p_arrival


## The card rank an entry carries for the collapsed strip's thumbnail, or 0
## when the entry carries none (only rank-bearing kinds set a `rank` param).
static func entry_rank(entry: View.LogEntry) -> int:
	var rank: Variant = entry.params.get("rank")
	if typeof(rank) == TYPE_INT or typeof(rank) == TYPE_FLOAT:
		var value := int(rank)
		if value >= 1 and value <= 8:
			return value
	return 0


## Merge the game log and room activity into one newest-first list, ordered by
## socket arrival. Entries without an arrival stamp sort as the oldest.
static func merge_log(
	log_entries: Array,
	activity: Array,
	log_arrivals: Dictionary,
) -> Array:
	var all: Array = []
	for entry in log_entries:
		all.append(MergedEntry.new("v%d" % entry.id, entry, int(log_arrivals.get(entry.id, -1))))
	for line in activity:
		all.append(MergedEntry.new("a%d" % line.id, line.as_entry(), line.arrival))
	all.sort_custom(func(a: MergedEntry, b: MergedEntry) -> bool: return a.arrival > b.arrival)
	return all


## The single newest entry across the game log and room activity, or null when
## both sequences are empty.
static func latest_log_entry(
	log_entries: Array,
	activity: Array,
	log_arrivals: Dictionary,
) -> Variant:
	var merged := merge_log(log_entries, activity, log_arrivals)
	if merged.is_empty():
		return null
	return merged[0].entry


## Format one room-activity line (playerGone/playerBack) directly.
static func format_activity_line(
	what: String,
	player_name: String,
	locale: String = Messages.DEFAULT_LOCALE,
) -> String:
	var entry := View.LogEntry.new(0, "info", {"what": what, "name": player_name})
	return format_log_entry(null, entry, locale)


## Format one structured log entry into its display line. `view` supplies the
## roster for name resolution (may be null for activity lines); `self_id` is
## the viewer's seat id ("You"/"yourself"); `locale` selects the dictionary.
static func format_log_entry(
	view: Variant,
	entry: View.LogEntry,
	locale: String = Messages.DEFAULT_LOCALE,
	self_id: String = "",
) -> String:
	var roster: Dictionary = {}
	if view != null:
		var typed_view := view as View.ViewState
		if typed_view != null:
			roster = typed_view.roster
	var params: Dictionary = entry.params

	match entry.kind:
		"play":
			return Messages.t(locale, "log.play", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
				"card": Cards.card_name(int(params.get("rank", 0))),
			})
		"fizzle":
			return Messages.t(locale, "log.fizzle", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
				"card": Cards.card_name(int(params.get("rank", 0))),
			})
		"choice":
			if _is_self(self_id, str(params.get("playerId", ""))):
				return Messages.t(locale, "log.choice.self")
			return Messages.t(locale, "log.choice.other", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
			})
		"guard":
			return Messages.t(locale, "log.guard", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
				"target": _display_name(roster, self_id, locale, str(params.get("targetId", ""))),
				"card": Cards.card_name(int(params.get("rank", 0))),
			})
		"baron":
			return Messages.t(locale, "log.baron", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
				"target": _display_name(roster, self_id, locale, str(params.get("targetId", ""))),
			})
		"prince":
			return Messages.t(locale, "log.prince", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
				"target": _target_name(roster, self_id, locale, str(params.get("targetId", ""))),
			})
		"king":
			return Messages.t(locale, "log.king", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
				"target": _display_name(roster, self_id, locale, str(params.get("targetId", ""))),
			})
		"draw":
			# The drawer's own stream carries the drawn card's name (privacy,
			# same as peek); their line names it.
			if typeof(params.get("name")) == TYPE_STRING:
				var drawn_name: String = params["name"]
				var rank := Cards.rank_by_name(drawn_name)
				var card_text := Cards.card_name(rank) if rank != 0 else drawn_name
				return Messages.t(locale, "log.draw.self", {"card": card_text})
			return Messages.t(locale, "log.draw", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
			})
		"miss":
			var target := _display_name(roster, self_id, locale, str(params.get("targetId", "")))
			var played := Cards.card_name(int(params.get("played", 0)))
			var guessed := Cards.card_name(int(params.get("rank", 0)))
			if _is_self(self_id, str(params.get("playerId", ""))):
				return Messages.t(locale, "log.miss.self", {
					"played": played,
					"target": target,
					"card": guessed,
				})
			return Messages.t(locale, "log.miss", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
				"played": played,
				"target": target,
				"card": guessed,
			})
		"tie":
			var tie_target := _display_name(roster, self_id, locale, str(params.get("targetId", "")))
			var tie_rank := Cards.card_name(int(params.get("rank", 0)))
			if _is_self(self_id, str(params.get("playerId", ""))):
				return Messages.t(locale, "log.tie.self", {
					"played": tie_rank,
					"target": tie_target,
				})
			return Messages.t(locale, "log.tie", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
				"played": tie_rank,
				"target": tie_target,
			})
		"peek":
			if params.has("rank") and params["rank"] != null:
				return Messages.t(locale, "log.peek.selfCard", {
					"target": _display_name(roster, self_id, locale, str(params.get("targetId", ""))),
					"card": Cards.card_name(int(params["rank"])),
				})
			if _is_self(self_id, str(params.get("playerId", ""))):
				return Messages.t(locale, "log.peek.self", {
					"target": _display_name(roster, self_id, locale, str(params.get("targetId", ""))),
				})
			return Messages.t(locale, "log.peek.other", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
				"target": _display_name(roster, self_id, locale, str(params.get("targetId", ""))),
			})
		"discard":
			if str(params.get("reason", "")) == "countess":
				return Messages.t(locale, "log.discard.countess", {
					"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
				})
			return Messages.t(locale, "log.discard.prince", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
				"card": Cards.card_name(int(params.get("rank", 0))),
			})
		"reveal":
			return Messages.t(locale, "log.reveal", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
				"card": Cards.card_name(int(params.get("rank", 0))),
			})
		"eliminate":
			if str(params.get("reason", "")) == "fold":
				return Messages.t(locale, "log.eliminate.fold", {
					"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
				})
			return Messages.t(locale, "log.eliminate.out", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
			})
		"round":
			var names: Array = []
			var winners: Variant = params.get("winners", [])
			if typeof(winners) == TYPE_ARRAY:
				for winner_id in winners:
					names.append(_display_name(roster, self_id, locale, str(winner_id)))
			var joined: String = Messages.join_localized_list(names, locale)
			if str(params.get("reason", "")) == "last-standing":
				return Messages.t(locale, "log.round.last", {"names": joined})
			return Messages.t(locale, "log.round.hand", {"names": joined})
		"match":
			return Messages.t(locale, "log.match", {
				"name": _display_name(roster, self_id, locale, str(params.get("winnerId", ""))),
			})
		"join":
			return Messages.t(locale, "log.join", {
				"name": _roster_name(roster, str(params.get("playerId", ""))),
			})
		"leave":
			return Messages.t(locale, "log.leave", {
				"name": _roster_name(roster, str(params.get("playerId", ""))),
			})
		"info":
			return _format_info(roster, self_id, locale, params)
		_:
			# Unknown kind (e.g. a newer server) — show raw text if present.
			return str(params.get("text", ""))


static func _format_info(
	roster: Dictionary,
	self_id: String,
	locale: String,
	params: Dictionary,
) -> String:
	match str(params.get("what", "")):
		"roomCreated":
			return Messages.t(locale, "log.info.roomCreated", {
				"roomCode": str(params.get("roomCode", "")),
			})
		"roundStarted":
			return Messages.t(locale, "log.info.roundStarted", {
				"roundNumber": params.get("roundNumber", 0),
			})
		"rematchStarted":
			return Messages.t(locale, "log.info.rematchStarted")
		"choiceAbandoned":
			return Messages.t(locale, "log.info.choiceAbandoned", {
				"name": _display_name(roster, self_id, locale, str(params.get("playerId", ""))),
			})
		"playerGone":
			return Messages.t(locale, "log.info.playerGone", {
				"name": str(params.get("name", "")),
			})
		"playerBack":
			return Messages.t(locale, "log.info.playerBack", {
				"name": str(params.get("name", "")),
			})
		_:
			# Unknown info line (e.g. a newer server) — show raw text if present.
			return str(params.get("text", ""))


static func _is_self(self_id: String, player_id: String) -> bool:
	return self_id != "" and player_id == self_id


## "You" for the viewer, else the roster name, else the raw id.
static func _display_name(
	roster: Dictionary,
	self_id: String,
	locale: String,
	player_id: String,
) -> String:
	if _is_self(self_id, player_id):
		return Messages.t(locale, "common.you")
	return str(roster.get(player_id, player_id))


## "yourself" for the viewer's own seat, else the display name.
static func _target_name(
	roster: Dictionary,
	self_id: String,
	locale: String,
	player_id: String,
) -> String:
	if _is_self(self_id, player_id):
		return Messages.t(locale, "common.yourself")
	return _display_name(roster, self_id, locale, player_id)


## The plain stored name — join/leave lines never say "You".
static func _roster_name(roster: Dictionary, player_id: String) -> String:
	return str(roster.get(player_id, player_id))
