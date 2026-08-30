/**
 * Determinism of the strong brain (issue 05): same seed → same intent;
 * seeded near-equal-move randomization varies only via the seed (the
 * documented Huibers anti-exploitation — never a fully deterministic
 * policy). The search is synchronous and consumes the seeded rng in a fixed
 * order: exhaustive world enumeration first (rng-free), then tree iterations
 * with one sampled world each.
 */

import { describe, expect, it } from 'vitest';
import { CARD_COUNTS, strongIntent } from '../src/index.js';
import type { GameState } from '../src/index.js';
import { makeGame, p, card, seededRng } from './helpers.js';

const c = (ranks: number[]) => ranks.map((r) => card(r as 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8));
const opts = (seed: number, maxIterations: number) => ({ rng: seededRng(seed), maxIterations, timeBudgetMs: Infinity });

/** Derive the deck from the 16-card composition so fixtures conserve. */
function derivedDeck(pockets: number[][], burned: number | null): number[] {
  const left: Record<number, number> = { ...CARD_COUNTS };
  const eat = (ranks: number[]) => {
    for (const x of ranks) {
      left[x] = left[x]! - 1;
      if (left[x]! < 0) throw new Error(`fixture over-uses rank ${x}`);
    }
  };
  for (const group of pockets) eat(group);
  if (burned !== null) eat([burned]);
  return (Object.keys(left) as unknown as number[])
    .map(Number)
    .sort((a, b) => a - b)
    .flatMap((r) => Array(left[r]!).fill(r));
}

/** A composition-consistent 2p pending-guard state (deck derived). */
function guardTieState(): GameState {
  // A holds the Princess; B revealed {3,4}; B holds a Guard; three Guards
  // were removed face-up; the burn is a Guard. Leftover: 2×2, 5×2 and
  // singletons — a perfect posterior tie between ranks 2 and 5.
  const A = [8]; const B = [1]; const discB = [3, 4]; const removed = [1, 1, 1];
  const burned = 1;
  const deck = derivedDeck([A, B, discB, removed], burned);
  return makeGame(
    [p('A', { hand: c(A) }), p('B', { hand: c(B), discardPile: c(discB) })],
    {
      deck: c(deck),
      burned: card(burned as 1),
      faceUpRemoved: c(removed),
      currentTurn: 'A',
      pendingChoice: { kind: 'guard', playerId: 'A', targets: ['B'], namedOptions: [2, 3, 4, 5, 6, 7, 8] },
      capacity: 2,
      tokenTarget: 7,
    },
  );
}

/** A mid-round 2p state: the exact-root + tree path is exercised. */
function midRoundState(): GameState {
  const A = [1, 8]; const B = [5]; const discB = [3, 4]; const removed = [1, 1, 3];
  const deck = derivedDeck([A, B, discB, removed], 1);
  return makeGame(
    [p('A', { hand: c(A) }), p('B', { hand: c(B), discardPile: c(discB) })],
    {
      deck: c(deck),
      burned: card(1),
      faceUpRemoved: c(removed),
      currentTurn: 'A',
      capacity: 2,
      tokenTarget: 7,
    },
  );
}

describe('strong brain determinism', () => {
  it('same state + same seed → identical intent, repeatedly (2p exact root)', () => {
    const s = midRoundState();
    const a = strongIntent(s, 'A', opts(7, 400));
    for (let i = 0; i < 5; i++) {
      expect(strongIntent(s, 'A', opts(7, 400))).toEqual(a);
    }
  });

  it('same state + same seed → identical intent at 3 seats', () => {
    const A = [1, 8]; const B = [5]; const C = [6];
    const s = makeGame(
      [p('A', { hand: c(A) }), p('B', { hand: c(B), discardPile: c([3]) }), p('C', { hand: c(C) })],
      {
        deck: c(derivedDeck([A, B, C, [3]], 3)),
        burned: card(3),
        currentTurn: 'A',
        capacity: 3,
        tokenTarget: 5,
      },
    );
    const a = strongIntent(s, 'A', opts(9, 400));
    for (let i = 0; i < 5; i++) {
      expect(strongIntent(s, 'A', opts(9, 400))).toEqual(a);
    }
  });

  it('pending-choice resolution is deterministic under a seed', () => {
    const A = [8]; const B = [1]; const discB = [3, 4]; const removed = [1, 1, 1];
    const s = makeGame(
      [p('A', { hand: c(A) }), p('B', { hand: c(B), discardPile: c(discB) })],
      {
        deck: c(derivedDeck([A, B, discB, removed], 5)),
        burned: card(5),
        faceUpRemoved: c(removed),
        currentTurn: 'A',
        pendingChoice: { kind: 'guard', playerId: 'A', targets: ['B'], namedOptions: [2, 3, 4, 5, 6, 7, 8] },
        capacity: 2,
        tokenTarget: 7,
      },
    );
    const a = strongIntent(s, 'A', opts(11, 400));
    for (let i = 0; i < 5; i++) {
      expect(strongIntent(s, 'A', opts(11, 400))).toEqual(a);
    }
  });

  it('anti-exploitation: near-equal moves vary only through the seed', () => {
    // A posterior tie: ranks 2 and 5 have equal unaccounted copies, so the
    // exact guard value is equal for both. The final choice must still vary
    // across seeds (seeded near-equal randomization — Huibers' flaw fix),
    // while any one seed stays stable.
    const s = guardTieState();
    const seen = new Map<string, number>();
    for (let seed = 0; seed < 24; seed++) {
      const intent = strongIntent(s, 'A', opts(seed, 300));
      const key = intent.type === 'choice' ? JSON.stringify(intent.choice) : 'play';
      seen.set(key, (seen.get(key) ?? 0) + 1);
    }
    expect(seen.size).toBeGreaterThanOrEqual(2);
    // The same seed is stable across calls.
    const again = strongIntent(s, 'A', opts(3, 300));
    expect(strongIntent(s, 'A', opts(3, 300))).toEqual(again);
  }, 60_000);
});