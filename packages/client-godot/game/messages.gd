## Locale dictionaries and message formatting — a GDScript port of
## `packages/client/src/i18n/messages.ts` / `i18n/index.ts` (ADR-0004).
##
## One dictionary per language, keyed by message key. Only `en` ships in v1
## (G14 defers zh); the locale-keyed structure and `t`/`t_code` fallbacks
## are in place so adding a locale is data only. `tests/test_messages.gd`
## compares `EN` against the committed `messages-en.json` fixture generated
## from the TypeScript dictionary, so the two cannot drift.
##
## Note: unlike the web `tCode` (which looks up only `error.<code>` and falls
## back for bare roomClosed codes like `player_left`), `t_code` also resolves
## `error.roomClosed.<code>` so every wire code renders its message (ticket 04).
## Strings are copied verbatim from `messages.ts` for exact parity; that
## includes a few legacy web phrasings the glossary would otherwise avoid
## (e.g. "hearts (tokens)", "left the game") until the web dictionary changes.
extends RefCounted

const DEFAULT_LOCALE := "en"

const EN := {
	"common.you": "You",
	"common.yourself": "yourself",
	"common.listAnd": " and ",
	"common.listComma": ", ",
	"common.leaveConfirm": "Leave the game? Your seat will be freed immediately.",
	"app.connecting": "Connecting…",
	"app.connectionLost": "Connection lost — refresh to resume your seat. Your room is held for a minute after the drop.",
	"app.backHome": "Back to Home",
	"theme.light": "Switch to light theme",
	"theme.dark": "Switch to dark theme",
	"home.tagline": "A game of risk, deduction, and luck for 2–4 players.",
	"home.yourName": "Your name",
	"home.namePlaceholder": "e.g. Alice",
	"home.startCard": "Start a table",
	"home.joinCard": "Join a table",
	"home.haveCode": "I have a code?",
	"home.hideCode": "Hide code",
	"home.openTables": "Open tables",
	"home.noOpenRooms": "No open tables — start one!",
	"home.players": "Players",
	"home.createRoom": "Create room",
	"home.roomCode": "Room code",
	"home.joinRoom": "Join room",
	"lobby.room": "Room {code}",
	"lobby.tagline": "Share this code with your friends — the match starts automatically when all seats are full.",
	"lobby.you": "you",
	"lobby.reconnecting": "reconnecting…",
	"lobby.waiting": "Waiting…",
	"lobby.statusWaiting": "{seated}/{capacity} players seated — waiting for the rest…",
	"lobby.statusStarting": "{seated}/{capacity} players seated — starting!",
	"lobby.leaveGame": "Leave game",
	"lobby.startRobots": "Start with robots",
	"lobby.copyCode": "Copy code",
	"lobby.copyInvite": "Copy invite link",
	"lobby.copied": "Copied!",
	"game.room": "Room {code}",
	"game.round": "Round {number}",
	"game.deck": "Deck: {count}",
	"game.leaveGame": "Leave game",
	"game.turnBanner": "It's your turn — play a card.",
	"game.playChip": "Play",
	"game.emptyHand": "Your hand is empty.",
	"game.faceUp": "Removed face-up",
	"game.burned": "face-down removed card — unknown to all",
	"game.roundWonTail": "won the round.",
	"game.startNextRound": "Start next round",
	"game.matchWon": "{name} won the match!",
	"game.matchRematch": "First to {count} tokens — rematch with the same seats?",
	"game.rematch": "Rematch",
	"game.protected": "You are protected by the Handmaid",
	"game.logEmpty": "No events yet.",
	"game.manual": "Manual",
	"game.logTitle": "Game log",
	"game.rotateTitle": "Rotate your phone",
	"game.rotateHint": "The game locks to portrait orientation.",
	"manual.title": "Rules manual",
	"manual.quickRules": "Quick rules",
	"manual.cards": "The eight cards",
	"manual.rulings": "Adopted rulings",
	"manual.rule.setup": "Setup: 16 cards, 1 removed face-down; with 2 players, 3 more are removed face-up.",
	"manual.rule.turn": "On your turn: draw one card, then play one of your two cards face-up.",
	"manual.rule.countess": "The Countess must be discarded immediately whenever you hold the King or the Prince.",
	"manual.rule.protected": "The Handmaid makes you immune to other players' cards until the start of your next turn.",
	"manual.rule.roundEnd": "A round ends when only one player is left, or when the deck empties (highest hand wins).",
	"manual.rule.tokens": "Tokens to win: 7 for 2 players, 5 for 3, 4 for 4 — the first to the target wins the match.",
	"manual.rule.burned": "The face-down removed card is unknown to all players.",
	"manual.ruling.selfGuard": "The Guard cannot name itself — you always target another player.",
	"manual.ruling.tie": "A full tie at round end awards a token to every tied player.",
	"manual.ruling.countessTrade": "The Countess must be discarded immediately after a King trade.",
	"manual.ruling.princeBurned": "With 2 players, the Prince's empty-deck draw takes the face-down burned card.",
	"table.title": "Table",
	"table.robot": "robot",
	"table.youSuffix": " (you)",
	"table.tokensTitle": "hearts (tokens) won",
	"table.turn": "turn",
	"table.protected": "protected",
	"table.out": "out",
	"table.reconnecting": "reconnecting…",
	"table.discards": "Discarded: {count}",
	"table.hand": "hand",
	"table.handTitle": "Hand: {count}",
	"choice.priest": "Your Priest: whose hand do you want to see?",
	"choice.baron": "Your Baron: who do you challenge?",
	"choice.prince": "Your Prince: who discards and draws?",
	"choice.king": "Your King: who do you trade hands with?",
	"choice.guard": "Your Guard: who do you accuse, and of holding what?",
	"choice.guardRank": "Your Guard: which card do they hold?",
	"choice.choosing": "{name} is choosing…",
	"choice.someone": "Someone",
	"chat.title": "Chat",
	"chat.close": "Close",
	"chat.empty": "No messages yet.",
	"chat.placeholder": "Say something…",
	"chat.inputLabel": "Message",
	"chat.send": "Send",
	"log.play": "{name} played {card}",
	"log.fizzle": "{name}'s {card} had no legal target",
	"log.choice.self": "You must choose a target and a card",
	"log.choice.other": "{name} is choosing…",
	"log.guard": "{name} guessed {target} has {card}",
	"log.baron": "{name} compared hands with {target}",
	"log.miss": "{name}'s {played} missed — {target} didn't have the {card}",
	"log.miss.self": "Your {played} missed — {target} didn't have the {card}",
	"log.tie": "{name}'s {played} tied {target}",
	"log.tie.self": "Your {played} tied {target}",
	"log.prince": "{name} targeted {target} with the Prince",
	"log.king": "{name} traded hands with {target}",
	"log.draw": "{name} drew a card",
	"log.draw.self": "You drew {card}",
	"log.peek.self": "You looked at {target}'s hand",
	"log.peek.selfCard": "You looked at {target}'s hand: {card}",
	"log.peek.other": "{name} looked at {target}'s hand",
	"log.discard.countess": "{name} discarded the Countess (forced)",
	"log.discard.prince": "{name} discarded {card} (Prince)",
	"log.reveal": "{name} revealed {card}",
	"log.eliminate.out": "{name} is out",
	"log.eliminate.fold": "{name} folded (disconnected)",
	"log.round.last": "{names} won the round (last player standing)",
	"log.round.hand": "{names} won the round (highest hand)",
	"log.match": "{name} won the match!",
	"log.join": "{name} joined",
	"log.leave": "{name} left the game",
	"log.info.roomCreated": "Room {roomCode} created",
	"log.info.roundStarted": "Round {roundNumber} begins",
	"log.info.rematchStarted": "Rematch — a new match begins",
	"log.info.choiceAbandoned": "{name} left — their choice was abandoned",
	"log.info.playerGone": "{name} disconnected — seat held",
	"log.info.playerBack": "{name} reconnected",
	"scene.guard.accuses": "{actor} accuses {target} of the {card}?",
	"scene.guard.accuses.self": "You accuse {target} of the {card}?",
	"scene.guard.hit": "Hit! {target} had the {card}",
	"scene.guard.miss": "No — {target} didn't have the {card}",
	"scene.baron.vs.self": "Your {cardA} vs {target}'s {cardB}",
	"scene.baron.vs.other": "{target}'s {cardB} was lower than {actor}'s",
	"scene.baron.backfire": "{actor}'s {card} backfires",
	"scene.baron.backfire.self": "Your {card} backfires",
	"scene.baron.tie": "{actor} tied with {target}",
	"scene.baron.tie.self": "You tied with {target}",
	"scene.king.swapped": "Hands swapped",
	"scene.peek.self": "You saw {target}'s {card}",
	"scene.peek.other": "{actor} peeked at {target}",
	"scene.handmaid": "{actor} is protected",
	"scene.handmaid.self": "You are protected",
	"scene.prince": "{target} discards the {card}",
	"scene.prince.self": "You discard the {card}",
	"scene.countess": "{actor} discards the {card}",
	"scene.countess.forced": "{actor} discards the {card} (forced)",
	"scene.princess": "{actor} is out",
	"scene.princess.self": "You are out",
	"scene.fizzle": "{actor}'s {card} had no target",
	"scene.fizzle.self": "Your {card} had no target",
	"error.unknown": "Something went wrong.",
	"error.invalid_json": "invalid JSON",
	"error.unknown_packet": "unknown packet type: {type}",
	"error.already_in_room": "you are already in a room",
	"error.room_not_found": "room not found",
	"error.not_in_room": "you are not in a room",
	"error.invalid_packet": "invalid packet",
	"error.cannot_leave_room": "you cannot leave this room",
	"error.invalid_resume_packet": "invalid resume packet",
	"error.no_seat_found": "no seat found for this player",
	"error.empty_chat": "empty chat message",
	"error.room_missing": "room does not exist",
	"error.room_already_exists": "a room already exists",
	"error.invalid_room_code": "invalid room code",
	"error.invalid_capacity": "capacity must be 2–4 players",
	"error.invalid_player_name": "invalid player name",
	"error.room_already_started": "room has already started",
	"error.room_full": "room is full",
	"error.not_in_round": "not in a round",
	"error.pending_choice_open": "a pending choice must be resolved first",
	"error.not_your_turn": "not your turn",
	"error.out_of_round": "you are out of the round",
	"error.invalid_hand_index": "invalid hand index",
	"error.no_card_at_index": "no card at that hand index",
	"error.countess_forced": "the Countess must be discarded when you hold the King or Prince",
	"error.no_pending_choice": "no pending choice",
	"error.not_your_choice": "not your choice to make",
	"error.choice_mismatch": "choice does not match the pending choice",
	"error.illegal_target": "illegal target",
	"error.illegal_named_card": "illegal named card",
	"error.no_round_to_start": "no round is waiting to start",
	"error.match_not_over": "the match is not over",
	"error.no_round_in_progress": "no round in progress",
	"error.fold_turn_owner_only": "only the turn owner may be folded",
	"error.player_not_in_round": "player is not in the round",
	"error.fold_last_player": "the last player in the round cannot fold",
	"error.player_not_in_room": "player is not in this room",
	"error.room_needs_two": "the room cannot continue with one player",
	"error.roomClosed.player_left": "{name} left the game — match over",
	"error.roomClosed.no_show": "{name} didn't return — the match is over",
}

const MESSAGES := {
	"en": EN,
}

## Godot-only UI strings (the desktop client has controls the web client does
## not: server URL, reduced motion, reconnect). Kept out of `EN` so the exact
## parity fixture against `packages/client/src/i18n/messages.ts` stays intact;
## the same locale-keyed shape lets a future locale add its own table.
const EN_EXTRA := {
	"home.serverUrl": "Server URL",
	"home.serverUrlPlaceholder": "ws://localhost:3001/ws",
	"home.reducedMotion": "Reduce motion",
	"home.invalidServerUrl": "Invalid server URL: {url}",
	"app.connectionLostDesktop": "Connection lost — check the server and try again.",
	"app.retry": "Reconnect",
	"lobby.inviteText": "Join Love Letter — room {code}: {url}",
	"lobby.inviteUnavailable": "Room {code}",
	"game.roundReason.lastStanding": "Last player standing",
	"game.roundReason.highestHand": "Highest hand",
	"game.turnPrompt": "Your turn — choose a card to play.",
	"game.openLog": "Open the full story",
	"choice.priestPrompt": "Choose whose hand to look at with your Priest.",
	"choice.baronPrompt": "Choose who to challenge with your Baron.",
	"choice.princePrompt": "Choose who receives the Prince.",
	"choice.kingPrompt": "Choose whose hand to trade with your King.",
	"choice.guardTarget": "Choose a seat to Guard.",
	"choice.guardNote": "Shielded seats cannot be chosen.",
	"choice.guardRankName": "Name the card you think {name} holds.",
	"choice.guardRankNote": "Point at a card in the fan to accuse.",
}

const MESSAGES_EXTRA := {
	"en": EN_EXTRA,
}


## Interpolate {token} placeholders; an unknown key falls back to English, then
## the key itself.
static func t(locale: String, key: String, params: Dictionary = {}) -> String:
	var template: Variant = _template(locale, key)
	if template == null:
		return interpolate(key, params)
	return interpolate(str(template), params)


## Translate a wire error/roomClosed code: error codes look up `error.<code>`;
## roomClosed codes (e.g. `player_left`) also try `error.roomClosed.<code>`.
## Unknown codes fall back to the generic `error.unknown` line.
static func t_code(locale: String, code: String, params: Dictionary = {}) -> String:
	var template: Variant = _template(locale, "error.%s" % code)
	if template == null:
		template = _template(locale, "error.roomClosed.%s" % code)
	if template == null:
		template = _template(locale, "error.unknown")
	if template == null:
		template = "Something went wrong."
	return interpolate(str(template), params)


## Resolve the current session error banner text (wire code translated, or the
## local connection/URL message). Shared by Home, Lobby, and Game.
static func error_text(locale: String, wire_error: Variant, connection_error: String = "") -> String:
	if wire_error != null and typeof(wire_error) == TYPE_DICTIONARY:
		var err: Dictionary = wire_error
		return t_code(locale, str(err.get("code", "")), err.get("params", {}))
	return connection_error


## Look a key up in the requested locale, falling back to English (including
## the Godot-only extra table).
static func _template(locale: String, key: String) -> Variant:
	var dict: Dictionary = MESSAGES.get(locale, EN)
	var value: Variant = dict.get(key)
	if value != null:
		return value
	value = EN.get(key)
	if value != null:
		return value
	var extra: Dictionary = MESSAGES_EXTRA.get(locale, EN_EXTRA)
	value = extra.get(key)
	return value if value != null else EN_EXTRA.get(key)


## Interpolate {token} placeholders. Unknown tokens keep their braces;
## non-word braces are left alone (same rule as the TS interpolate).
static func interpolate(template: String, params: Dictionary = {}) -> String:
	if params.is_empty():
		return template
	var regex := RegEx.new()
	regex.compile("\\{(\\w+)\\}")
	var out := ""
	var pos := 0
	var found := regex.search(template, pos)
	while found != null:
		out += template.substr(pos, found.get_start() - pos)
		var token := found.get_string(1)
		if params.has(token):
			out += str(params[token])
		else:
			out += found.get_string(0)
		pos = found.get_end()
		found = regex.search(template, pos)
	out += template.substr(pos)
	return out


## Join already-resolved display names per locale convention: "A and B",
## "A, B and C" in English.
static func join_localized_list(items: Array, locale: String = DEFAULT_LOCALE) -> String:
	if items.is_empty():
		return ""
	if items.size() == 1:
		return str(items[0])
	var comma := t(locale, "common.listComma")
	var conjunction := t(locale, "common.listAnd")
	var rest := ""
	for i in items.size() - 1:
		if i > 0:
			rest += comma
		rest += str(items[i])
	return rest + conjunction + str(items[items.size() - 1])
