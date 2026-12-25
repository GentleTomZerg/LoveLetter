## Client-side view of the game — a GDScript port of the fold semantics in
## `packages/core/src/view.ts`.
##
## The engine owns authoritative state; a client renders a projection of it.
## The server sends each seat a private `snapshot.view` on join/resume; every
## later event folds into a typed ViewState with `reduce_view`. The fixtures
## carry expected final views computed by the TypeScript reducer, so
## `tests/test_view_fixtures.gd` guards fold parity with the web client.
##
## Model vocabulary follows the domain glossary (Card, PlayerView, LogEntry,
## ViewState, Roster). GDScript has no value-alias types, so three wire concepts
## are represented by primitives with documented shapes:
## - LogKind: a String whose values are listed in LOG_KINDS (asserted in
##   `_append_log`).
## - LogParams: a Dictionary with String keys and string/int/bool/Array values —
##   structured ids/ranks/flags only, never display text (ADR-0003).
## - Roster: a Dictionary mapping player id -> name.
## Engine events arrive as wire-shaped Dictionaries (the protocol layer's
## EventPacket keeps the payload raw); the reducer reads them defensively and
## the fixture oracle catches any protocol drift.

# ---------------------------------------------------------------------------
# Typed models
# ---------------------------------------------------------------------------

class Card:
	var rank: int
	var name: String

	func _init(p_rank: int = 0, p_name: String = "") -> void:
		rank = p_rank
		name = p_name


class Choice:
	var kind: String
	var target_player_id: String
	## Only meaningful for a Guard choice.
	var named_rank: int

	func _init(p_kind: String = "", p_target_player_id: String = "", p_named_rank: int = 0) -> void:
		kind = p_kind
		target_player_id = p_target_player_id
		named_rank = p_named_rank


class PendingChoice:
	var kind: String
	var player_id: String
	var targets: Array[String]
	## Guard only: the card ranks the chooser may name.
	var named_options: Array[int]

	func _init(
		p_kind: String = "",
		p_player_id: String = "",
		p_targets: Array[String] = [],
		p_named_options: Array[int] = [],
	) -> void:
		kind = p_kind
		player_id = p_player_id
		targets = p_targets
		named_options = p_named_options


class PlayerView:
	var id: String
	var name: String
	var robot: bool
	var tokens: int
	var out: bool
	var is_protected: bool
	var discard_pile: Array[Card]
	var hand_count: int

	func _init(
		p_id: String = "",
		p_name: String = "",
		p_robot: bool = false,
		p_tokens: int = 0,
		p_out: bool = false,
		p_protected: bool = false,
		p_discard_pile: Array[Card] = [],
		p_hand_count: int = 0,
	) -> void:
		id = p_id
		name = p_name
		robot = p_robot
		tokens = p_tokens
		out = p_out
		is_protected = p_protected
		discard_pile = p_discard_pile
		hand_count = p_hand_count


class LogEntry:
	var id: int
	var kind: String
	## LogParams: structured facts only (ids, ranks, flags, sub-keys).
	var params: Dictionary

	func _init(p_id: int = 0, p_kind: String = "", p_params: Dictionary = {}) -> void:
		id = p_id
		kind = p_kind
		params = p_params


class ViewState:
	var phase: String = "lobby"
	var room_code: String = ""
	var capacity: int = 2
	var token_target: int = 0
	var round_number: int = 0
	var players: Array[PlayerView] = []
	## Nullable outside a round.
	var current_turn: Variant = null
	var pending_choice: PendingChoice = null
	var deck_count: int = 0
	var burned_count: int = 0
	var face_up_removed: Array[Card] = []
	var round_winner_ids: Array[String] = []
	## Nullable until the match ends.
	var match_winner_id: Variant = null
	## The viewer's own private hand (the other seats' cards never appear).
	var hand: Array[Card] = []
	var log: Array[LogEntry] = []
	var log_seq: int = 0
	## Roster: every player id ever seen -> name (never shrinks, so historical
	## log lines keep resolving names after a player leaves).
	var roster: Dictionary = {}


## Every log kind the reducer can emit (mirror of TS `LogKind`).
const LOG_KINDS := [
	"play", "fizzle", "choice", "guard", "baron", "prince", "king", "peek",
	"discard", "draw", "reveal", "eliminate", "round", "match", "join",
	"leave", "info", "miss", "tie",
]


# ---------------------------------------------------------------------------
# Parsing / serialization (wire shape <-> typed models)
# ---------------------------------------------------------------------------

static func card_from_dict(value: Variant) -> Card:
	if typeof(value) != TYPE_DICTIONARY:
		return Card.new()
	var d: Dictionary = value
	return Card.new(int(d.get("rank", 0)), str(d.get("name", "")))


static func card_to_dict(card: Card) -> Dictionary:
	return {"rank": card.rank, "name": card.name}


static func cards_from_array(raw: Variant) -> Array[Card]:
	var cards: Array[Card] = []
	if typeof(raw) == TYPE_ARRAY:
		for item in raw:
			cards.append(card_from_dict(item))
	return cards


static func cards_to_array(cards: Array[Card]) -> Array:
	var out: Array = []
	for card in cards:
		out.append(card_to_dict(card))
	return out


static func choice_from_dict(d: Dictionary) -> Choice:
	var kind := str(d.get("kind", ""))
	var named_rank := int(d.get("namedRank", 0)) if kind == "guard" else 0
	return Choice.new(kind, str(d.get("targetPlayerId", "")), named_rank)


static func pending_choice_from_dict(value: Variant) -> PendingChoice:
	if typeof(value) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = value
	var targets: Array[String] = []
	var raw_targets: Variant = d.get("targets", [])
	if typeof(raw_targets) == TYPE_ARRAY:
		for target in raw_targets:
			targets.append(str(target))
	var named_options: Array[int] = []
	var raw_options: Variant = d.get("namedOptions")
	if typeof(raw_options) == TYPE_ARRAY:
		for option in raw_options:
			named_options.append(int(option))
	return PendingChoice.new(str(d.get("kind", "")), str(d.get("playerId", "")), targets, named_options)


static func pending_choice_to_dict(pending: PendingChoice) -> Dictionary:
	var d := {"kind": pending.kind, "playerId": pending.player_id, "targets": pending.targets}
	if pending.kind == "guard":
		d["namedOptions"] = pending.named_options
	return d


static func player_view_from_dict(d: Dictionary) -> PlayerView:
	return PlayerView.new(
		str(d.get("id", "")),
		str(d.get("name", "")),
		bool(d.get("robot", false)),
		int(d.get("tokens", 0)),
		bool(d.get("out", false)),
		bool(d.get("protected", false)),
		cards_from_array(d.get("discardPile", [])),
		int(d.get("handCount", 0)),
	)


static func player_view_to_dict(player: PlayerView) -> Dictionary:
	return {
		"id": player.id,
		"name": player.name,
		"robot": player.robot,
		"tokens": player.tokens,
		"out": player.out,
		"protected": player.is_protected,
		"discardPile": cards_to_array(player.discard_pile),
		"handCount": player.hand_count,
	}


static func log_entry_from_dict(d: Dictionary) -> LogEntry:
	var params: Dictionary = {}
	var raw_params: Variant = d.get("params")
	if typeof(raw_params) == TYPE_DICTIONARY:
		params = (raw_params as Dictionary).duplicate(true)
	return LogEntry.new(int(d.get("id", 0)), str(d.get("kind", "")), params)


static func log_entry_to_dict(entry: LogEntry) -> Dictionary:
	return {"id": entry.id, "kind": entry.kind, "params": entry.params}


## Parse a server `snapshot.view` Dictionary into the typed ViewState.
static func view_from_dict(d: Dictionary) -> ViewState:
	var v := ViewState.new()
	v.phase = str(d.get("phase", "lobby"))
	v.room_code = str(d.get("roomCode", ""))
	v.capacity = int(d.get("capacity", 2))
	v.token_target = int(d.get("tokenTarget", 0))
	v.round_number = int(d.get("roundNumber", 0))
	var raw_players: Variant = d.get("players", [])
	if typeof(raw_players) == TYPE_ARRAY:
		for raw_player in raw_players:
			if typeof(raw_player) == TYPE_DICTIONARY:
				v.players.append(player_view_from_dict(raw_player))
	var raw_turn: Variant = d.get("currentTurn")
	v.current_turn = raw_turn if typeof(raw_turn) == TYPE_STRING else null
	v.pending_choice = pending_choice_from_dict(d.get("pendingChoice"))
	v.deck_count = int(d.get("deckCount", 0))
	v.burned_count = int(d.get("burnedCount", 0))
	v.face_up_removed = cards_from_array(d.get("faceUpRemoved", []))
	var raw_winners: Variant = d.get("roundWinnerIds", [])
	if typeof(raw_winners) == TYPE_ARRAY:
		for winner_id in raw_winners:
			v.round_winner_ids.append(str(winner_id))
	var raw_match_winner: Variant = d.get("matchWinnerId")
	v.match_winner_id = raw_match_winner if typeof(raw_match_winner) == TYPE_STRING else null
	v.hand = cards_from_array(d.get("hand", []))
	var raw_log: Variant = d.get("log", [])
	if typeof(raw_log) == TYPE_ARRAY:
		for raw_entry in raw_log:
			if typeof(raw_entry) == TYPE_DICTIONARY:
				v.log.append(log_entry_from_dict(raw_entry))
	v.log_seq = int(d.get("logSeq", 0))
	var raw_roster: Variant = d.get("roster", {})
	if typeof(raw_roster) == TYPE_DICTIONARY:
		for key in raw_roster:
			v.roster[str(key)] = str(raw_roster[key])
	return v


## Serialize the typed ViewState back to the wire/expected-view JSON shape.
static func view_to_dict(v: ViewState) -> Dictionary:
	var players: Array = []
	for player in v.players:
		players.append(player_view_to_dict(player))
	var log: Array = []
	for entry in v.log:
		log.append(log_entry_to_dict(entry))
	var pending: Variant = null
	if v.pending_choice != null:
		pending = pending_choice_to_dict(v.pending_choice)
	return {
		"phase": v.phase,
		"roomCode": v.room_code,
		"capacity": v.capacity,
		"tokenTarget": v.token_target,
		"roundNumber": v.round_number,
		"players": players,
		"currentTurn": v.current_turn,
		"pendingChoice": pending,
		"deckCount": v.deck_count,
		"burnedCount": v.burned_count,
		"faceUpRemoved": cards_to_array(v.face_up_removed),
		"roundWinnerIds": v.round_winner_ids,
		"matchWinnerId": v.match_winner_id,
		"hand": cards_to_array(v.hand),
		"log": log,
		"logSeq": v.log_seq,
		"roster": v.roster.duplicate(),
	}


# ---------------------------------------------------------------------------
# Reducer (mirror of `reduceView` in packages/core/src/view.ts)
# ---------------------------------------------------------------------------

## Fold one engine event into a clone of `view` and return the clone.
## Returns null when `view` is null (events before the first snapshot).
## (`view` admits null even though the annotation is non-nullable — GDScript
## object types are nullable; returns null in that case.)
static func reduce_view(view: ViewState, event: Dictionary, self_id: String) -> ViewState:
	if view == null:
		return null
	# Structured clone through the codec (mirrors TS structuredClone).
	var v := view_from_dict(view_to_dict(view))
	var event_type: Variant = event.get("type")
	if typeof(event_type) != TYPE_STRING:
		return v

	match event_type:
		"roomCreated":
			v.room_code = str(event.get("roomCode", ""))
			v.capacity = int(event.get("capacity", 0))
			_append_log(v, "info", {
				"what": "roomCreated",
				"roomCode": v.room_code,
				"capacity": v.capacity,
			})
		"playerJoined":
			var raw_player: Dictionary = event.get("player", {})
			var joined := PlayerView.new(
				str(raw_player.get("id", "")),
				str(raw_player.get("name", "")),
				bool(raw_player.get("robot", false)),
			)
			v.players.append(joined)
			v.roster[joined.id] = joined.name
			_append_log(v, "join", {"playerId": joined.id})
		"rematchStarted":
			for player in v.players:
				player.tokens = 0
				player.out = false
				player.is_protected = false
				player.discard_pile = []
				player.hand_count = 0
			v.round_number = 0
			v.match_winner_id = null
			v.round_winner_ids = []
			v.hand = []
			_append_log(v, "info", {"what": "rematchStarted"})
		"roundStarted":
			v.phase = "round"
			v.round_number = int(event.get("roundNumber", 0))
			v.deck_count = int(event.get("deckCount", 0))
			v.face_up_removed = cards_from_array(event.get("faceUpRemoved", []))
			v.burned_count = 1 # every round removes one card face-down at setup
			v.current_turn = str(event.get("firstPlayerId", ""))
			v.pending_choice = null
			v.round_winner_ids = []
			for player in v.players:
				player.out = false
				player.is_protected = false
				player.discard_pile = []
				player.hand_count = 0
			v.hand = []
			_append_log(v, "info", {"what": "roundStarted", "roundNumber": v.round_number})
		"cardDealt":
			var player_id := str(event.get("playerId", ""))
			var dealt_player := player_by_id(v, player_id)
			if dealt_player != null:
				dealt_player.hand_count = 1
			if player_id == self_id and event.get("card") != null:
				v.hand = [card_from_dict(event["card"])]
		"turnStarted":
			var player_id := str(event.get("playerId", ""))
			v.current_turn = player_id
			# Handmaid immunity ends at the start of your next turn (§8.3).
			var turn_player := player_by_id(v, player_id)
			if turn_player != null:
				turn_player.is_protected = false
		"cardDrawn":
			var player_id := str(event.get("playerId", ""))
			# A draw when the deck is empty takes the face-down burned card
			# (ruling 4 — the face-up 2p removals are never drawn).
			var shrunk := v.deck_count > 0
			if v.deck_count == 0:
				v.burned_count = 0
			v.deck_count = maxi(0, v.deck_count - 1)
			var draw_player := player_by_id(v, player_id)
			if draw_player != null:
				draw_player.hand_count += 1
			var drawn_card: Card = null
			if event.get("card") != null:
				drawn_card = card_from_dict(event["card"])
			if player_id == self_id and drawn_card != null:
				v.hand.append(drawn_card)
			var params := {"playerId": player_id, "shrunk": shrunk}
			if player_id == self_id and drawn_card != null:
				params["name"] = drawn_card.name
			_append_log(v, "draw", params)
		"cardPlayed":
			var player_id := str(event.get("playerId", ""))
			var card := card_from_dict(event.get("card"))
			var play_player := player_by_id(v, player_id)
			if play_player != null:
				play_player.discard_pile.append(card)
				play_player.hand_count -= 1
				if card.rank == 4:
					play_player.is_protected = true # Handmaid (§4.4)
			if player_id == self_id:
				var which := int(event.get("which", 0))
				if which >= 0 and which < v.hand.size():
					v.hand.remove_at(which)
			_append_log(v, "play", {"playerId": player_id, "rank": card.rank})
		"cardFizzled":
			var card := card_from_dict(event.get("card"))
			_append_log(v, "fizzle", {
				"playerId": str(event.get("playerId", "")),
				"rank": card.rank,
			})
		"choiceRequired":
			v.pending_choice = pending_choice_from_dict(event.get("pendingChoice"))
			_append_log(v, "choice", {"playerId": str(event.get("playerId", ""))})
		"choiceMade":
			v.pending_choice = null
			var choice := choice_from_dict(event.get("choice", {}))
			var player_id := str(event.get("playerId", ""))
			match choice.kind:
				"guard":
					_append_log(v, "guard", {
						"playerId": player_id,
						"targetId": choice.target_player_id,
						"rank": choice.named_rank,
					})
				"priest":
					pass # the peek event carries the interesting log line
				"baron", "prince", "king":
					_append_log(v, choice.kind, {
						"playerId": player_id,
						"targetId": choice.target_player_id,
					})
		"choiceAbandoned":
			v.pending_choice = null
			_append_log(v, "info", {
				"what": "choiceAbandoned",
				"playerId": str(event.get("playerId", "")),
			})
		"guardMissed":
			_append_log(v, "miss", {
				"playerId": str(event.get("playerId", "")),
				"targetId": str(event.get("targetId", "")),
				"rank": int(event.get("guessRank", 0)),
				"played": int(event.get("rank", 0)),
			})
		"baronTied":
			_append_log(v, "tie", {
				"playerId": str(event.get("playerId", "")),
				"targetId": str(event.get("targetId", "")),
				"rank": int(event.get("rank", 0)),
			})
		"handTraded":
			var player_id := str(event.get("playerId", ""))
			var traded_player := player_by_id(v, player_id)
			if traded_player != null:
				traded_player.hand_count = int(event.get("count", 0))
			if player_id == self_id and event.get("cards") != null:
				# The received hand can be empty — rebuild even then (ticket 30).
				v.hand = cards_from_array(event["cards"])
		"handPeeked":
			var params := {
				"playerId": str(event.get("playerId", "")),
				"targetId": str(event.get("targetPlayerId", "")),
			}
			if str(event.get("playerId", "")) == self_id and event.get("card") != null:
				var peeked := card_from_dict(event["card"])
				params["rank"] = peeked.rank
			_append_log(v, "peek", params)
		"cardDiscarded":
			var player_id := str(event.get("playerId", ""))
			var card := card_from_dict(event.get("card"))
			var discard_player := player_by_id(v, player_id)
			if discard_player != null:
				discard_player.discard_pile.append(card)
				discard_player.hand_count -= 1
			if player_id == self_id:
				_remove_card_from_hand(v.hand, card)
			_append_log(v, "discard", {
				"playerId": player_id,
				"rank": card.rank,
				"reason": str(event.get("reason", "")),
			})
		"handRevealed":
			var player_id := str(event.get("playerId", ""))
			var card := card_from_dict(event.get("card"))
			var reveal_player := player_by_id(v, player_id)
			if reveal_player != null:
				reveal_player.discard_pile.append(card)
				reveal_player.hand_count -= 1
			if player_id == self_id:
				_remove_card_from_hand(v.hand, card)
			_append_log(v, "reveal", {"playerId": player_id, "rank": card.rank})
		"playerEliminated":
			var player_id := str(event.get("playerId", ""))
			var eliminated := player_by_id(v, player_id)
			if eliminated != null:
				eliminated.out = true
			_append_log(v, "eliminate", {
				"playerId": player_id,
				"reason": str(event.get("reason", "")),
			})
		"playerLeft":
			var player_id := str(event.get("playerId", ""))
			var remaining: Array[PlayerView] = []
			for player in v.players:
				if player.id != player_id:
					remaining.append(player)
			v.players = remaining
			var remaining_winners: Array[String] = []
			for winner_id in v.round_winner_ids:
				if winner_id != player_id:
					remaining_winners.append(winner_id)
			v.round_winner_ids = remaining_winners
			_append_log(v, "leave", {"playerId": player_id})
		"roundEnded":
			v.phase = "roundEnded"
			v.current_turn = null
			v.pending_choice = null
			var winners: Array[String] = []
			var raw_winners: Variant = event.get("winnerIds", [])
			if typeof(raw_winners) == TYPE_ARRAY:
				for winner_id in raw_winners:
					winners.append(str(winner_id))
			v.round_winner_ids = winners
			for winner_id in winners:
				var winner := player_by_id(v, winner_id)
				if winner != null:
					winner.tokens += 1
			_append_log(v, "round", {
				"winners": winners,
				"reason": str(event.get("reason", "")),
			})
		"matchEnded":
			v.phase = "matchEnded"
			v.match_winner_id = str(event.get("winnerId", ""))
			_append_log(v, "match", {"winnerId": v.match_winner_id})
		_:
			pass

	return v


# ---------------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------------

static func _append_log(v: ViewState, kind: String, params: Dictionary) -> void:
	assert(LOG_KINDS.has(kind), "unknown log kind: %s" % kind)
	v.log_seq += 1
	v.log.append(LogEntry.new(v.log_seq, kind, params))


## Find a seat by id, or null when it is gone. Unlike the TS reducer's `find(...)!`,
## an unknown seat is a no-op here — robust against replayed events for a leaver.
## Stable key for the viewer's hand (rank + name per card) — shared by the
## interaction reset check and the hand fan rebuild check.
static func hand_signature(hand: Array) -> String:
	var out := ""
	for raw in hand:
		var card: Card = raw
		out += "%d:%s," % [card.rank, card.name]
	return out


static func player_by_id(v: ViewState, player_id: String) -> PlayerView:
	for player in v.players:
		if player.id == player_id:
			return player
	return null


static func _remove_card_from_hand(hand: Array[Card], card: Card) -> void:
	for i in hand.size():
		if hand[i].rank == card.rank and hand[i].name == card.name:
			hand.remove_at(i)
			return
