## Moment grouping and the held-draw ledger — a GDScript port of the
## correctness contract in `packages/client/src/story.ts` (ticket 05,
## ADR-0014). Pure data logic: no Node, scene, or DOM dependencies.
##
## Fresh log entries group into [`Moment`]s in log order (each carrying the
## entry ids it narrates and the entries themselves), and every `draw` entry
## enters the draw ledger. The director positions the story at the head
## moment's last entry id while a moment plays, or at the newest log id when
## idle; draws beyond that position are withheld from the displayed board
## (see [`lag_view_of`]) until the story reaches them, then release once.
##
## Grouping is deterministic across batch boundaries: feeding the same log as
## one batch or one entry per call produces the same moments in the same
## order. A targeting play (Guard/Priest/Baron/Prince/King) stays pending
## across calls until its marker and completion arrive; its moment narrates
## the whole play (play/choice/marker/outcome). Other entries emit their own
## moment immediately. Pending moments that never complete flush when the next
## unrelated entry arrives.
##
## Two edge cases shape the ledger, same as the web `story.ts`:
##  1. **Forced-Countess collision.** A Countess draw is followed in the same
##     apply burst by her forced discard — the view folds both, net hand-count
##     change zero, so withholding the draw would underflow the displayed
##     count. A `discard` (countess) for a player with a held draw cancels it:
##     the drawer's own stream matches by card identity; every other stream
##     sees no name and cancels the player's most recent held draw.
##  2. **Burned-card draw.** A draw on an empty deck takes the face-down burned
##     card (ruling 4) — `shrunk: false`, so the lagged deck is never inflated.
extends RefCounted

const View = preload("res://game/view.gd")
const Cards = preload("res://game/cards.gd")

## The web uses `undefined` for "no story position" (empty log). GDScript has
## no undefined; log ids start at 1, so -1 carries that meaning.
const NO_POSITION := -1

## Moment kinds — one per narratable beat. `line` covers simple log lines
## (info/join/leave/choice) that have no card beat of their own.
const KIND_PLAY := "play"
const KIND_DRAW := "draw"
const KIND_PEEK := "peek"
const KIND_GUARD := "guard"
const KIND_BARON := "baron"
const KIND_PRINCE := "prince"
const KIND_KING := "king"
const KIND_DISCARD := "discard"
const KIND_REVEAL := "reveal"
const KIND_ELIMINATE := "eliminate"
const KIND_ROUND := "round"
const KIND_MATCH := "match"
const KIND_LINE := "line"

## Targeting card rank -> pending card kind (mirrors scenes.ts TARGETING).
const TARGETING_KINDS := {1: "guard", 2: "peek", 3: "baron", 5: "prince", 6: "king"}

## Pending-play stages.
const STAGE_MARKER := "marker" # play (+ choice) seen, awaiting marker/fizzle
const STAGE_COMPLETION := "completion" # guard/baron marker seen, awaiting miss/tie/reveal
const STAGE_HIT := "hit" # guard/baron hit reveal seen, absorbing reveals + eliminate
const STAGE_PEEK_OPEN := "peek_open" # peek seen, absorbing further peek entries
const STAGE_PRINCE_OPEN := "prince_open" # prince marker seen, absorbing target discards

## Pending-entry consumption results.
const CONSUME_NONE := 0 # entry does not belong to the pending moment
const CONSUME_KEEP := 1 # entry absorbed; pending stays open
const CONSUME_FLUSH := 2 # entry absorbed and completed the moment


## One draw the story is telling (or has told) — the ledger record.
class DrawRecord:
	## The draw's log entry id — the story position is measured against it.
	var entry_id: int
	var player_id: String
	## Whether this draw shrank the deck — false for the burned-card draw
	## (ruling 4: the deck count does not shrink), so the lagged deck is never
	## inflated (edge ②).
	var shrunk: bool
	## The drawn card's name — only on the drawer's own stream (privacy, same
	## as peek); the countess collision (edge ①) matches on it. Empty string
	## when the stream does not know the card.
	var name: String
	## Cancelled by a same-burst discard (edge ①) — the drawn card was
	## discarded in the same burst; releasing it would show a card that is
	## gone and underflow the hand count. Cancelled draws never release.
	var cancelled: bool

	func _init(
		p_entry_id: int = 0,
		p_player_id: String = "",
		p_shrunk: bool = false,
		p_name: String = "",
		p_cancelled: bool = false,
	) -> void:
		entry_id = p_entry_id
		player_id = p_player_id
		shrunk = p_shrunk
		name = p_name
		cancelled = p_cancelled


## One correlated beat of the story: the log entries it narrates, in order.
class Moment:
	var kind: String
	var entry_ids: Array[int] = []
	var entries: Array[View.LogEntry] = []

	func _init(p_kind: String = "", p_entries: Array = []) -> void:
		kind = p_kind
		for raw in p_entries:
			var entry: View.LogEntry = raw
			entries.append(entry)
			entry_ids.append(entry.id)

	## The story position this moment narrates: its completion (last) entry.
	func last_entry_id() -> int:
		if entry_ids.is_empty():
			return -1
		return entry_ids[entry_ids.size() - 1]


## A targeting play awaiting its resolution across batches.
class PendingPlay:
	## The card's kind (guard/peek/baron/prince/king) — matches the marker.
	var card_kind: String = ""
	## The emitted moment kind; starts as `play` and becomes the effect kind
	## once the marker arrives (a fizzle or unfinished play stays `play`).
	var out_kind: String = ""
	var stage: String = ""
	var actor_id: String = ""
	var target_id: String = ""
	var entries: Array[View.LogEntry] = []

	func _init(
		p_card_kind: String = "",
		p_out_kind: String = "",
		p_stage: String = "",
		p_actor_id: String = "",
		p_target_id: String = "",
	) -> void:
		card_kind = p_card_kind
		out_kind = p_out_kind
		stage = p_stage
		actor_id = p_actor_id
		target_id = p_target_id

	func clone() -> PendingPlay:
		var copy := PendingPlay.new(card_kind, out_kind, stage, actor_id, target_id)
		copy.entries.assign(entries)
		return copy


## The story builder's memory across batches: the draw ledger and the
## targeting play awaiting its resolution (if any).
class StoryState:
	var draws: Array[DrawRecord] = []
	var pending: PendingPlay = null


## One batch's contribution: the next state, the moments to enqueue, and the
## draw split against the fold-time story position.
class MomentsResult:
	var state: StoryState
	var moments: Array[Moment] = []
	var held: Array[DrawRecord] = []
	var released: Array[DrawRecord] = []


## The draw ledger split against a story position.
class HeldSplit:
	var held: Array[DrawRecord] = []
	var released: Array[DrawRecord] = []


static func initial_state() -> StoryState:
	return StoryState.new()


## The newest log entry id (0 when the log is empty).
static func max_log_id(log_entries: Array) -> int:
	var newest := 0
	for raw in log_entries:
		var entry: View.LogEntry = raw
		if entry.id > newest:
			newest = entry.id
	return newest


## The story position: the head moment's last entry id while the story plays
## (it tells up to it), or the newest log id when idle (a drain releases
## everything up to the newest entry). NO_POSITION only while the log is empty.
## Reduced motion enqueues nothing, so the position is always the newest id —
## draws release instantly (edge ④); the mount baseline skips history, so a
## reconnecting client's ledger starts empty — nothing is ever held (edge ④).
static func story_position(log_entries: Array, head: Variant = null) -> int:
	if head != null:
		var moment: Moment = head
		if not moment.entry_ids.is_empty():
			return moment.last_entry_id()
	var newest := max_log_id(log_entries)
	return NO_POSITION if newest == 0 else newest


## Classify the draw ledger against the story position: held = beyond the
## position (withheld from the lagged view), released = passed (applied).
## Cancelled draws never release.
static func held_and_released(draws: Array, position: int) -> HeldSplit:
	var split := HeldSplit.new()
	if position < 0:
		return split
	for raw in draws:
		var draw: DrawRecord = raw
		if draw.cancelled:
			continue
		if draw.entry_id > position:
			split.held.append(draw)
		else:
			split.released.append(draw)
	return split


## Draws the story is holding at `position` — beyond the story position.
static func held_draws(state: StoryState, position: int) -> Array[DrawRecord]:
	if state == null:
		return []
	return held_and_released(state.draws, position).held


## Map a batch of fresh log entries to moments and ledger updates — the
## grouping builder plus the draw ledger (the web `storyFor` contract).
## `position` is the story position at fold time (the head moment's completion
## entry, or the newest log id when idle): new draws classify against it, and
## the countess cancellation (edge ①) needs it to know which draws are still
## held. The display re-derives the split from the live position on every
## render as the queue drains, so the fold-time split is returned for
## convenience only.
static func moments_for(new_entries: Array, state: StoryState, position: int = NO_POSITION) -> MomentsResult:
	var current := state if state != null else initial_state()
	var next_state := StoryState.new()
	next_state.draws.assign(current.draws)
	var pending: PendingPlay = current.pending.clone() if current.pending != null else null
	var moments: Array[Moment] = []

	# The draw ledger folds in log order, independent of moment grouping.
	for raw in new_entries:
		var entry: View.LogEntry = raw
		if entry.kind == "draw":
			next_state.draws.append(_draw_record_from(entry))
		elif entry.kind == "discard":
			next_state.draws = _cancel_for_discard(next_state.draws, entry, position)

	for raw in new_entries:
		var entry: View.LogEntry = raw
		if pending != null:
			var consumed := _feed_pending(pending, entry, moments)
			if consumed == CONSUME_KEEP:
				continue
			if consumed == CONSUME_FLUSH:
				pending = null
				continue
			# The entry starts a new beat — flush the open pending moment first.
			_flush_pending(pending, moments)
			pending = null
		if entry.kind == "play":
			var params := entry.params
			var rank := int(params.get("rank", 0))
			if TARGETING_KINDS.has(rank):
				var card_kind: String = TARGETING_KINDS[rank]
				var opened := PendingPlay.new(
					card_kind, KIND_PLAY, STAGE_MARKER, str(params.get("playerId", "")), "",
				)
				opened.entries.append(entry)
				pending = opened
			else:
				moments.append(Moment.new(KIND_PLAY, [entry]))
		else:
			moments.append(Moment.new(_kind_for_entry(entry.kind), [entry]))

	next_state.pending = pending
	var result := MomentsResult.new()
	result.state = next_state
	result.moments = moments
	var split := held_and_released(next_state.draws, position)
	result.held = split.held
	result.released = split.released
	return result


## The lagged display view (the web `lagViewOf` contract): the true view with
## not-yet-told draws withheld — the drawer's own card, the deck count, and
## the seat hand counts keep their pre-draw values until the story releases
## the draw. Held self cards come out of the hand by identity (a duplicate
## keeps its own slot); the deck count is inflated only by the held draws that
## shrank it (a burned-card draw never shrank it — edge ②); per-player hand
## counts lose their held draws. Everything else (tokens, discards,
## out/protected, turn, phase) is identical to the true view.
static func lag_view_of(view: View.ViewState, held: Array) -> View.ViewState:
	if held.is_empty():
		return view
	if view == null:
		return null
	var next := View.view_from_dict(View.view_to_dict(view))
	for raw in held:
		var draw: DrawRecord = raw
		var player := View.player_by_id(next, draw.player_id)
		if player != null:
			player.hand_count = maxi(0, player.hand_count - 1)
		if draw.shrunk:
			next.deck_count += 1
		# Only the drawer's own stream carries the drawn card's name — remove
		# it from the displayed hand by identity, so a duplicate of the same
		# card keeps its own slot.
		if draw.name != "":
			for i in next.hand.size():
				if next.hand[i].name == draw.name:
					next.hand.remove_at(i)
					break
	return next


# ---------------------------------------------------------------------------
# Grouping helpers
# ---------------------------------------------------------------------------

static func _kind_for_entry(kind: String) -> String:
	match kind:
		"draw":
			return KIND_DRAW
		"peek":
			return KIND_PEEK
		"guard", "miss":
			return KIND_GUARD
		"baron", "tie":
			return KIND_BARON
		"prince":
			return KIND_PRINCE
		"king":
			return KIND_KING
		"fizzle":
			return KIND_PLAY
		"discard":
			return KIND_DISCARD
		"reveal":
			return KIND_REVEAL
		"eliminate":
			return KIND_ELIMINATE
		"round":
			return KIND_ROUND
		"match":
			return KIND_MATCH
		_:
			return KIND_LINE


static func _flush_pending(pending: PendingPlay, moments: Array[Moment]) -> void:
	if pending.entries.is_empty():
		return
	moments.append(Moment.new(pending.out_kind, pending.entries))


## Whether the reveal/eliminate belongs to the pending guard/baron scene: the
## guard's target, or the baron's target or the actor (a backfire).
static func _is_hit_player(pending: PendingPlay, player_id: String) -> bool:
	if player_id == pending.target_id:
		return true
	return pending.card_kind == "baron" and player_id == pending.actor_id


## Fold one entry into the pending targeting play. Returns CONSUME_NONE when
## the entry does not belong to it (the caller flushes and starts a new beat),
## CONSUME_KEEP when absorbed and still open, CONSUME_FLUSH when absorbed and
## the moment completed (already appended to `moments`).
static func _feed_pending(pending: PendingPlay, entry: View.LogEntry, moments: Array[Moment]) -> int:
	var params := entry.params
	var kind := entry.kind
	var player_id := str(params.get("playerId", ""))
	match pending.stage:
		STAGE_MARKER:
			if kind == "choice":
				pending.entries.append(entry)
				return CONSUME_KEEP
			if kind == "fizzle":
				pending.entries.append(entry)
				pending.out_kind = KIND_PLAY
				_flush_pending(pending, moments)
				return CONSUME_FLUSH
			if kind == pending.card_kind:
				pending.entries.append(entry)
				pending.out_kind = pending.card_kind
				pending.target_id = str(params.get("targetId", ""))
				match pending.card_kind:
					"king":
						_flush_pending(pending, moments)
						return CONSUME_FLUSH
					"peek":
						pending.stage = STAGE_PEEK_OPEN
						return CONSUME_KEEP
					"prince":
						pending.stage = STAGE_PRINCE_OPEN
						return CONSUME_KEEP
					_:
						# guard / baron await their completion entry
						pending.stage = STAGE_COMPLETION
						return CONSUME_KEEP
			return CONSUME_NONE
		STAGE_COMPLETION:
			if pending.card_kind == "guard" and kind == "miss":
				if str(params.get("targetId", "")) == pending.target_id:
					pending.entries.append(entry)
					_flush_pending(pending, moments)
					return CONSUME_FLUSH
			if pending.card_kind == "baron" and kind == "tie":
				if str(params.get("targetId", "")) == pending.target_id:
					pending.entries.append(entry)
					_flush_pending(pending, moments)
					return CONSUME_FLUSH
			if kind == "reveal" and _is_hit_player(pending, player_id):
				pending.entries.append(entry)
				pending.stage = STAGE_HIT
				return CONSUME_KEEP
			return CONSUME_NONE
		STAGE_HIT:
			if kind == "reveal" and _is_hit_player(pending, player_id):
				pending.entries.append(entry)
				return CONSUME_KEEP
			if kind == "eliminate" and _is_hit_player(pending, player_id):
				if str(params.get("reason", "")) == pending.card_kind:
					pending.entries.append(entry)
					_flush_pending(pending, moments)
					return CONSUME_FLUSH
			return CONSUME_NONE
		STAGE_PEEK_OPEN:
			if kind == "peek" and player_id == pending.actor_id:
				if str(params.get("targetId", "")) == pending.target_id:
					pending.entries.append(entry)
					return CONSUME_KEEP
			return CONSUME_NONE
		STAGE_PRINCE_OPEN:
			if kind == "discard" and str(params.get("reason", "")) == "prince":
				if player_id == pending.target_id:
					pending.entries.append(entry)
					return CONSUME_KEEP
			if kind == "eliminate" and player_id == pending.target_id:
				if str(params.get("reason", "")) == "princess":
					pending.entries.append(entry)
					_flush_pending(pending, moments)
					return CONSUME_FLUSH
			return CONSUME_NONE
	return CONSUME_NONE


static func _draw_record_from(entry: View.LogEntry) -> DrawRecord:
	var params := entry.params
	var name := ""
	var raw_name: Variant = params.get("name")
	if typeof(raw_name) == TYPE_STRING:
		name = raw_name
	return DrawRecord.new(
		entry.id,
		str(params.get("playerId", "")),
		params.get("shrunk") == true,
		name,
		false,
	)


## Edge ① — a forced Countess discard collides with a held draw: the drawn
## card was discarded in the same burst. Releasing it would show a card that
## is gone and underflow the hand count, so the held draw is cancelled. The
## drawer's own stream knows the drawn card and matches by identity; every
## other stream sees no name and cancels the player's most recent held draw —
## the count is the public signal there, and the identity of the cancelled
## draw does not change the count.
static func _cancel_for_discard(draws: Array[DrawRecord], entry: View.LogEntry, position: int) -> Array[DrawRecord]:
	var params := entry.params
	if str(params.get("reason", "")) != "countess":
		return draws
	var raw_player: Variant = params.get("playerId")
	if typeof(raw_player) != TYPE_STRING:
		return draws
	var player_id: String = raw_player
	# Only draws the story has not yet told can collide — a released draw was
	# already applied; cancelling it would drop it from the display retroactively.
	var held_by_player: Array[DrawRecord] = []
	for draw in draws:
		if draw.cancelled or draw.player_id != player_id:
			continue
		if position < 0 or draw.entry_id > position:
			held_by_player.append(draw)
	if held_by_player.is_empty():
		return draws
	var discarded_name := ""
	var raw_rank: Variant = params.get("rank")
	if typeof(raw_rank) == TYPE_INT or typeof(raw_rank) == TYPE_FLOAT:
		var rank := int(raw_rank)
		if rank >= 1 and rank <= 8:
			discarded_name = Cards.card_name(rank, "en")
	var hit: DrawRecord = null
	if discarded_name != "":
		for draw in held_by_player:
			if draw.name != "" and draw.name == discarded_name:
				hit = draw
				break
	if hit == null:
		for draw in held_by_player:
			if hit == null or draw.entry_id > hit.entry_id:
				hit = draw
	var next: Array[DrawRecord] = []
	for draw in draws:
		if draw == hit:
			next.append(DrawRecord.new(draw.entry_id, draw.player_id, draw.shrunk, draw.name, true))
		else:
			next.append(draw)
	return next
