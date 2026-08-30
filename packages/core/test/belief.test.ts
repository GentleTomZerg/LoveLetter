/**
 * Belief engine units (ADR-0012, issue 05): the exact posterior over the
 * hidden cards from public information only — own hand, face-up discards,
 * deck composition, hand sizes, and play history.
 *
 * The reference the tracker checks against: the "Love Letter Tracker"
 * family's model — per-opponent posteriors recomputed from the *unexposed*
 * cards (hands, deck, "the hole"/burned) after every public reveal. The
 * Monty-Hall-style play-history insight enters exactly: a card that came
 * and went through a seat (played, forced-discarded, or revealed on
 * elimination) is no longer held there, so every revealed card is excluded
 * from the posterior. The tests below hand-compute that unexposed-card
 * posterior and assert the engine reproduces it.
 */

import { describe, expect, it } from 'vitest';
import {
  CARD_COUNTS,
  enumerateWorlds,
  hiddenSlotCount,
  marginalHand,
  marginalHandBelow,
  publicView,
  sampleWorld,
  unaccounted,
} from '../src/index.js';
import type { GameState, Rank } from '../src/index.js';
import { card, deckOf, makeGame, p, seededRng } from './helpers.js';

const M = (r: Rank): number => CARD_COUNTS[r];
const sum = (xs: number[]): number => xs.reduce((a, b) => a + b, 0);

/**
 * A composition-consistent 2-player round state. The handler states what it
 * cares about — own hand, opponent hand, opponent's discards, the public 2p
 * removals, the burned card — and the *deck* is derived (with an explicit
 * conservation check) as exactly the multiset the 16-card composition has
 * left over. Every test therefore exercises the real conservation law while
 * asserting the posterior the unexposed cards imply.
 */
function countedTwoPlayerState(opts: {
  myHand: Rank[];
  oppHand: Rank[]; // true cards; public knows only the size
  oppDiscards?: Rank[];
  removed: Rank[];
  burned?: Rank | null;
  oppProtected?: boolean;
  fixedDeck?: { use: boolean };
}): GameState {
  const oppDiscards = opts.oppDiscards ?? [];
  const burned = opts.burned ?? null;
  const removed = opts.removed;
  const leftover: Record<Rank, number> = { ...CARD_COUNTS };
  const eat = (ranks: readonly Rank[]) => {
    for (const r of ranks) {
      leftover[r] -= 1;
      if (leftover[r] < 0) throw new Error(`test state over-uses rank ${r}`);
    }
  };
  eat(opts.myHand);
  eat(opts.oppHand);
  eat(oppDiscards);
  eat(removed);
  if (burned !== null) eat([burned]);
  const deck: Rank[] = [];
  (Object.keys(leftover) as unknown as Rank[])
    .map(Number)
    .sort((a, b) => a - b)
    .forEach((rank) => {
      const r = rank as Rank;
      for (let i = 0; i < leftover[r]!; i++) deck.push(r);
    });

  const cardOf = (ranks: readonly Rank[]) => ranks.map((r) => card(r));
  return makeGame(
    [
      p('A', { hand: cardOf(opts.myHand) }),
      p('B', {
        hand: cardOf(opts.oppHand),
        discardPile: cardOf(oppDiscards),
        protected: opts.oppProtected ?? false,
      }),
    ],
    {
      deck: cardOf(deck),
      burned: burned === null ? null : card(burned),
      faceUpRemoved: cardOf(removed),
      currentTurn: 'A',
      capacity: 2,
      tokenTarget: 7,
    },
  );
}

describe('belief: derivation and conservation', () => {
  it('unaccounted = composition − own hand − every public card (the exact play-history exclusion)', () => {
    const state = countedTwoPlayerState({
      myHand: [8],
      oppHand: [1],
      oppDiscards: [1, 3, 5],
      removed: [1, 1, 2],
      burned: 7,
    });
    const view = publicView(state, 'A');
    const counts = unaccounted(view);

    // Revealed/excluded: my 8, B's discards {1,3,5}, removals {1,1,2},
    // the burn slot 7 (burned card unknown, but its *slot* is unexposed).
    // Unaccounted multiset: 1×1, 2×1, 3×1, 4×2, 5×1, 6×1, 7... (the burn is
    // not in `counts` as content — it is one of the slots). Total size:
    // 16 − 1 − 3 − 3 = 9 = B's hidden (1) + deck (7) + burn (1).
    expect(sum(Object.values(counts))).toBe(9);
    expect(hiddenSlotCount(view)).toBe(9);
    expect(view.deckCount).toBe(7);
    // Revealed cards are truly excluded: no 3 can sit in B's hand after B
    // discarded a 3 — the only unexposed 3 sits in the deck/burn.
    expect(counts[3]).toBe(1);
    expect(counts[5]).toBe(1);
    expect(counts[8]).toBe(0);
  });

  it('conservation: hidden slots always exactly hold the unaccounted cards', () => {
    const seq = seededRng(7);
    for (let i = 0; i < 200; i++) {
      const burnedAlive = seq() < 0.5;
      // Derive the deck size from the composition so the view conserves:
      // A holds 2 (a hand full), B holds 1 with two discards, three public
      // removals, and the burn slot.
      const deckCount = 16 - 2 - 2 - 3 - 1 - (burnedAlive ? 1 : 0);
      const view = {
        observerId: 'A',
        myHand: [1, 8] as Rank[],
        seats: [
          { id: 'A', handCount: 2, discardPile: [], tokens: 0, protected: false, out: false },
          { id: 'B', handCount: 1, discardPile: [1, 3] as Rank[], tokens: 0, protected: false, out: false },
        ],
        deckCount,
        burnedAlive,
        removed: [2, 4, 6] as Rank[],
        composition: { ...CARD_COUNTS },
      };
      const counts = unaccounted(view);
      const hidden = hiddenSlotCount(view);
      expect(sum(Object.values(counts))).toBe(hidden);
    }
  });
});

describe('belief: posterior marginals (reference-checked)', () => {
  it('the opponent card is uniform over the unexposed slots — the tracker model', () => {
    // B revealed and discarded four cards (1,1,3,6) and holds one card; the
    // deck has whatever is left; the burn holds the Princess — but public
    // knowledge only knows the Princess is unexposed. Unexposed slots:
    // B's hand (1) + deck (4) + burn (1) = 6.
    const state = countedTwoPlayerState({
      myHand: [5, 4],
      oppHand: [2],
      oppDiscards: [1, 1, 3, 6],
      removed: [1, 2, 3],
      burned: 8,
    });
    const view = publicView(state, 'A');
    const slots = 1 + view.deckCount + 1;
    expect(sum(Object.values(unaccounted(view)))).toBe(slots);
    // P(B holds the Princess) = 1/slots — every unexposed slot is equally
    // likely to hold the single Princess.
    expect(marginalHand(view, 'B', 8)).toBeCloseTo(1 / slots, 10);
    // The Countess is an unexposed singleton too; the King was revealed in
    // B's own pile — exclusion makes P(B holds King) zero exactly.
    expect(marginalHand(view, 'B', 7)).toBeCloseTo(1 / slots, 10);
    expect(marginalHand(view, 'B', 6)).toBe(0);
  });

  it('the play-history weight is the exact EXCLUSION of revealed cards (not the published 5/7 over-count)', () => {
    // Newheiser's published Monty-Hall formula — P(opp holds Princess) =
    // (opponent's draws)/(draws + cards remaining) — counts an opponent's
    // four revealed cards as possible Princess locations (5/7 in his worked
    // example). The exact posterior (the tracker's unexposed model) excludes
    // revealed cards: they are face-up, so the Princess can only sit in the
    // surviving unexposed slots — B's hand, the deck, or the burn.
    const state = countedTwoPlayerState({
      myHand: [4, 5],
      oppHand: [2],
      oppDiscards: [1, 1, 1, 3], // four public plays, never the Princess
      removed: [2, 3, 4],
      burned: 8,
    });
    const view = publicView(state, 'A');
    const slots = 1 + view.deckCount + 1;
    expect(marginalHand(view, 'B', 8)).toBeCloseTo(1 / slots, 10);
    expect(marginalHand(view, 'B', 8)).not.toBeCloseTo(5 / 7, 2);
  });

  it('the burned card adds exactly one posterior slot (2p ruling 4)', () => {
    const base = {
      myHand: [4, 5] as Rank[],
      oppHand: [2] as Rank[],
      oppDiscards: [1, 1, 3] as Rank[],
      removed: [1, 2, 3] as Rank[],
    };
    const withBurn = countedTwoPlayerState({ ...base, burned: 8 });
    const withoutBurn = countedTwoPlayerState({ ...base, burned: null });
    const viewW = publicView(withBurn, 'A');
    const viewN = publicView(withoutBurn, 'A');
    // Same unexposed count either way (the burn slot becomes a deck card),
    // so the Princess posterior is identical; the slot decompositions differ
    // only in the burn flag vs the deck length.
    expect(marginalHand(viewW, 'B', 8)).toBeCloseTo(marginalHand(viewN, 'B', 8), 10);
    expect(viewW.burnedAlive).toBe(true);
    expect(viewN.burnedAlive).toBe(false);
    expect(viewW.deckCount).toBe(viewN.deckCount - 1);
  });

  it('hypergeometric marginals are exact for multi-copy ranks', () => {
    const state = countedTwoPlayerState({
      myHand: [8],
      oppHand: [1],
      removed: [4, 6, 7],
      burned: 1,
    });
    const view = publicView(state, 'A');
    const slots = 1 + view.deckCount + 1;
    // Guards: 5 unexposed; Priests: 2; all uniform over the slots.
    expect(marginalHand(view, 'B', 1)).toBeCloseTo(5 / slots, 10);
    expect(marginalHand(view, 'B', 2)).toBeCloseTo(2 / slots, 10);
  });

  it('marginalHandBelow — the exact prefix hypergeometric for Baron/King math', () => {
    const state = countedTwoPlayerState({
      myHand: [3, 6],
      oppHand: [2],
      oppDiscards: [1, 7],
      removed: [1, 2, 4],
      burned: 5,
    });
    const view = publicView(state, 'A');
    const counts = unaccounted(view);
    const low = sum(([1, 2, 3, 4, 5] as Rank[]).map((r) => counts[r] ?? 0));
    const total = sum(Object.values(counts));
    expect(marginalHandBelow(view, 'B', 6)).toBeCloseTo(low / total, 10);
    // Probabilities across every threshold partition the support.
    expect(marginalHandBelow(view, 'B', 2)).toBeGreaterThan(0);
  });
});

describe('belief: sampling vs exhaustive enumeration', () => {
  it('sampleWorld frequencies match enumerateWorlds weights (the same posterior)', () => {
    const state = countedTwoPlayerState({
      myHand: [8],
      oppHand: [1],
      oppDiscards: [3],
      removed: [1, 1, 2],
      burned: 5,
    });
    const view = publicView(state, 'A');
    const worlds = enumerateWorlds(view);
    const totalWeight = worlds.reduce((s, w) => s + w.weight, 0);

    const exactP = new Map<Rank, number>();
    for (const w of worlds) {
      const card = w.world.hands.get('B')![0]!;
      exactP.set(card, (exactP.get(card) ?? 0) + w.weight / totalWeight);
    }

    const seq = seededRng(42);
    const samples = new Map<Rank, number>();
    const n = 40_000;
    for (let i = 0; i < n; i++) {
      const w = sampleWorld(view, seq);
      const card = w.hands.get('B')![0]!;
      samples.set(card, (samples.get(card) ?? 0) + 1);
    }
    for (const [card, p] of exactP) {
      const freq = (samples.get(card) ?? 0) / n;
      expect(freq).toBeCloseTo(p, 2);
    }
  });

  it('sampler is deterministic under a seeded rng', () => {
    const state = countedTwoPlayerState({
      myHand: [8],
      oppHand: [1],
      oppDiscards: [3, 4],
      removed: [1, 1, 2],
      burned: 5,
    });
    const view = publicView(state, 'A');
    const a = sampleWorld(view, seededRng(1));
    const b = sampleWorld(view, seededRng(1));
    expect(a).toEqual(b);
  });
});