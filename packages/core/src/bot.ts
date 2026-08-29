/**
 * Robot driver — the v1 random brain (B2/B4).
 *
 * A pure `state → Intent` function for a Robot seat's turn: it never issues
 * `nextRound` or `rematch` (round advancement is server-side, rematch is
 * human-driven). Legality comes from the state, not the rules — targets from
 * `pendingChoice.targets`, Guard ranks from `namedOptions`, hand index from
 * the robot's own hand. RNG is injected for deterministic tests.
 *
 * `kind` is the seam: `'random'` v1, `'heuristic'` later (B4) — same
 * signature, swap the brain. For now both kinds use the random picker.
 */

import type { GameState, Intent, Rank } from './types.js';

export type BotKind = 'random' | 'heuristic';

function pick<T>(items: readonly T[], rng: () => number): T {
  return items[Math.floor(rng() * items.length)]!;
}

/**
 * Resolve the overload: robotIntent(state, playerId, rng?) or
 * robotIntent(state, playerId, kind, rng?). `kind` defaults to 'random'.
 */
function resolveArgs(
  kindOrRng: BotKind | (() => number) | undefined,
  rngMaybe: (() => number) | undefined,
): { kind: BotKind; rng: () => number } {
  if (typeof kindOrRng === 'function') {
    return { kind: 'random', rng: kindOrRng };
  }
  if (typeof kindOrRng === 'string') {
    return { kind: kindOrRng as BotKind, rng: rngMaybe ?? Math.random };
  }
  return { kind: 'random', rng: Math.random };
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
  void kind; // 'heuristic' reuses random until B4 lands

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
