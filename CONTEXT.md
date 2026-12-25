# Love Letter Online

Server-authoritative multiplayer implementation of the original 16-card Love Letter (AEG 2012) in TypeScript. Two goals: a learning project for clean, explainable code, and a game friends can actually play on a LAN.

## Language

**Card**:
A member of the 16-card deck, each with a numeric rank (1–8) and an effect. Deck: Guard×5, Priest×2, Baron×2, Handmaid×2, Prince×2, King×1, Countess×1, Princess×1.
_Avoid_: role, suit, character (also a trademark-safety rule: never character names)

**Intent**:
A client→server request to change game state (`playCard`, `choice`, `rematch`). Validated by the engine; illegal intents are rejected, never guessed at.
_Avoid_: action, command, message

**Event**:
An immutable, ordered record of a state transition, appended to the event log (`cardPlayed`, `choiceRequired`, `handRevealed`, `playerEliminated`, `roundEnded`, `matchEnded`, …). The log powers reconnect replay and debugging.
_Avoid_: message, update, fact

**Phase**:
The top-level state machine of a game: lobby → round → roundEnded → matchEnded.

**Round**:
One play of the deck from setup to a winner — the last player standing, or the highest hand when the deck empties.
_Avoid_: game (a "game" is a whole match)

**Match**:
A series of rounds until a player reaches the token target (7 for 2 players, 5 for 3, 4 for 4).
_Avoid_: game, session

**Token**:
A unit of score awarded to the winner of a round; the first to the target wins the match.
_Avoid_: point, heart, win

**Grace**:
The 60-second window after a socket drop during which a player's seat is held. If their turn comes and they're still gone, they're folded out of the round; the seat is kept for the next round.

**Room**:
A table on the server where a match happens, keyed by a 4-letter code. A room holds 2–4 seats and the match state, and lives from creation until it closes; players join it by its code. The lobby is a room's phase, not a separate place.
_Avoid_: session

**Open room**:
A room in its lobby phase with at least one free seat — the unit the room directory lists, and the only kind of room a player can join. A room leaves the directory the moment it fills (auto-start) or the match begins.
_Avoid_: available table, waiting room

**Seat**:
A player's place at the table, carrying their public state — tokens, discards, hand count, and status (protected, out, reconnecting). Every player has exactly one; the viewer's own seat is their play area at the bottom of the stage, opponents' seats ring the table.
_Avoid_: dashboard (a seat is one concept whether it is the viewer's own or an opponent's)

**Robot**:
A seat that plays for itself — its intents are generated server-side from room state, never from a socket. Robots never enter grace, never chat, and are always marked as robots on the table.
_Avoid_: bot, AI player, computer player, NPC

**Brain**:
The decision procedure a Robot seat uses to choose its intents, selected by kind — `'random'` plays legal moves, `'strong'` searches its Belief. The seam keeps the rest of the engine blind to how a robot decides.
_Avoid_: AI, player model, policy

**Belief**:
A Robot's probability model of the hidden cards — what each other seat might hold and what remains in the deck — derived only from public information (own hand, face-up discards, deck composition, play history). The strong brain's search is an expectation over it; seeing the true cards at all is a test-only probe, never part of play.
_Avoid_: hunch, read, suspicion

**Protected**:
A player under the Handmaid's effect, unchoosable by other players' cards until the start of their next turn. Does not block their own Prince or the Countess.

**Burned**:
The card removed face-down from the deck at setup, unknown to all; used in the adopted 2-player ruling for a Prince empty-deck draw.

**Draw**:
The card taken from the deck — at the start of a turn, or for a Prince target after their forced discard. A draw on an empty deck takes the single face-down burned card (2-player ruling). The deck shrinking is public; the card itself is private to the drawer.
_Avoid_: supplement, refill

**PendingChoice**:
The engine state between the card's play and the resolution of its follow-up effect (Guard: player + card guess; Priest/Baron/Prince/King: target player). The turn is not over until resolved.

**Log entry**:
A display line derived from the event stream — who played what, who was eliminated, how the round ended — the deduction surface. Structured (a kind plus parameters) so each client renders it in its own language.
_Avoid_: news, feed, message, update

**Client**:
A front end that renders the game for one seat from the server's event stream — the web client (in a browser) and the Godot client (native desktop). Both speak the same protocol and the server treats them alike; a client's layout, motion, and Story never reach the server.
_Avoid_: app, frontend, UI

**Story**:
A client's narration of the game — each event gets its turn as a scene (a card moment) while the public state updates underneath; draws are held until their scene plays so the board and the narration agree. One story per client, rebuilt from the log; the server never sees it.
_Avoid_: animation, effects, timeline, cutscene

**Catch-up**:
The story's overload response: if events arrive faster than the narration can tell them one by one, the story abandons the backlog and follows the newest event until it clears — uniformly, whatever seat the events belong to. Deferred: pacing (ADR-0011) keeps the backlog at zero, so catch-up exists as the escape hatch for a future fast mode.
_Avoid_: fast-forward, skip mode, collapse

**Locale**:
The language a client renders the game in. Every client picks its own (auto-detected, with a manual toggle), so a single room can mix languages.
_Avoid_: language pack
