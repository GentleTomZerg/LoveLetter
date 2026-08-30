/**
 * Robot driver — the `robotIntent` seam (B2/ADR-0009, revised B4/ADR-0012).
 *
 * A pure `state → Intent` function for a Robot seat's turn: it never issues
 * `nextRound` or `rematch` (round advancement is server-side, rematch is
 * human-driven). Legality comes from the state, not the rules — targets from
 * `pendingChoice.targets`, Guard ranks from `namedOptions`, hand index from
 * the robot's own hand. RNG is injected for deterministic tests.
 *
 * `kind` is the seam: `'strong'` (the default brain for every Robot seat,
 * ADR-0012) searches the belief — exact expectimax at 2 seats, belief-
 * weighted MCTS at 3–4; `'random'` plays legal moves (the test double and a
 * future easy knob); `'core'` is the rule-core heuristic baseline used as
 * the MCTS rollout policy and as a ladder benchmark. Same signature, swap
 * the brain — the rest of the engine stays blind to how a robot decides.
 */

import type { GameState, Intent, Rank } from './types.js';
import { coreIntent, strongIntent } from './strong.js';

export type BotKind = 'random' | 'strong' | 'core';

function pick<T>(items: readonly T[], rng: () => number): T {
  return items[Math.floor(rng() * items.length)]!;
}

/**
 * Resolve the overload: robotIntent(state, playerId, rng?) or
 * robotIntent(state, playerId, kind, rng?). `kind` defaults to 'strong'
 * (ADR-0012: the strong brain is the default for every Robot seat).
 */
function resolveArgs(
  kindOrRng: BotKind | (() => number) | undefined,
  rngMaybe: (() => number) | undefined,
): { kind: BotKind; rng: () => number } {
  if (typeof kindOrRng === 'function') {
    return { kind: 'strong', rng: kindOrRng };
  }
  if (typeof kindOrRng === 'string') {
    return { kind: kindOrRng as BotKind, rng: rngMaybe ?? Math.random };
  }
  return { kind: 'strong', rng: Math.random };
}

/**
 * Pure driver: returns a legal `playCard` or `choice` for `playerId`.
 * Never returns `nextRound` or `rematch`. Throws if the seat has no legal
 * move (wrong phase / not your turn).
 */
export function robotIntent(
  state: GameState,
  playerId: string,
  kindOrRng?: BotKind | (() => number),
  rngMaybe?: () => number,
): Intent {
  const { kind, rng } = resolveArgs(kindOrRng, rngMaybe);

  switch (kind) {
    case 'strong':
      // The search never peeks: `strongIntent`'s clairvoyant option is
      // test-only and unreachable from this seam (ADR-0012 honesty boundary).
      return strongIntent(state, playerId, { rng });
    case 'core':
      return coreIntent(state, playerId, rng);
    case 'random':
      return randomIntent(state, playerId, rng);
  }
}

/** The random brain: any legal move, uniformly. */
export function randomIntent(state: GameState, playerId: string, rng: () => number): Intent {
  const pc = state.pendingChoice;
  if (pc !== null) {
    if (pc.playerId !== playerId) {
      throw new Error(`robotIntent: pending choice belongs to ${pc.playerId}, not ${playerId}`);
    }
    if (pc.kind === 'guard') {
      return {
        type: 'choice',
        playerId,
        choice: {
          kind: 'guard',
          targetPlayerId: pick(pc.targets, rng),
          namedRank: pick(pc.namedOptions as readonly Rank[], rng),
        },
      };
    }
    return {
      type: 'choice',
      playerId,
      choice: { kind: pc.kind, targetPlayerId: pick(pc.targets, rng) },
    };
  }

  if (state.phase !== 'round') {
    throw new Error(`robotIntent: not in round (phase=${state.phase})`);
  }
  if (state.currentTurn !== playerId) {
    throw new Error(`robotIntent: not your turn (turn=${state.currentTurn}, player=${playerId})`);
  }
  const actor = state.players.find((p) => p.id === playerId);
  if (!actor) throw new Error(`robotIntent: unknown player ${playerId}`);
  if (actor.hand.length === 0) throw new Error(`robotIntent: ${playerId} has no cards`);
  const which = (actor.hand.length > 1 && rng() < 0.5 ? 1 : 0) as 0 | 1;
  return { type: 'playCard', playerId, which };
}