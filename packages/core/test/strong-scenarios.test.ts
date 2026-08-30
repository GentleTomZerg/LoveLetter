/**
 * Scenario units for the strong brain (issue 05): the decision shapes the
 * belief search is required to get right — Baron math, Princess safety,
 * Prince self-v-opponent, Guard guesses from the posterior, King timing,
 * and forced-Countess hands. States are constructed from the public view
 * the brain actually reasons from; the deck is derived from the 16-card
 * composition so the belief never sees an impossible world set.
 */

import { describe, expect, it } from 'vitest';
import { apply, CARD_COUNTS, publicView, marginalHand, strongIntent } from '../src/index.js';
import type { GameState, PendingChoice, Rank } from '../src/index.js';
import { card, makeGame, p, seededRng } from './helpers.js';

// 1500 iterations: the value differences in the close scenarios (prince
// self-v-opponent) are small enough that the fixed budget must converge.
const opts = (seed = 11) => ({ rng: seededRng(seed), maxIterations: 1500, timeBudgetMs: Infinity });

/** A composition-consistent 2p state; the deck is whatever is left after the
 *  declared pockets (conservation-checked). */
function two(o: {
  A: Rank[];
  B: Rank[];
  burned?: Rank | null;
  removed: Rank[];
  discB?: Rank[];
  pending?: PendingChoice;
}): GameState {
  const left: Record<Rank, number> = { ...CARD_COUNTS };
  const eat = (ranks: readonly Rank[]) => {
    for (const x of ranks) {
      left[x] -= 1;
      if (left[x] < 0) throw new Error(`scenario state over-uses rank ${x}`);
    }
  };
  eat(o.A); eat(o.B); eat(o.discB ?? []); eat(o.removed);
  if (o.burned != null) eat([o.burned]);
  const deck: Rank[] = [];
  (Object.keys(left) as unknown as Rank[])
    .map(Number)
    .sort((a, b) => a - b)
    .forEach((rank) => {
      const r = rank as Rank;
      for (let i = 0; i < left[r]!; i++) deck.push(r);
    });
  const players = [
    p('A', { hand: o.A.map(card) }),
    p('B', { hand: o.B.map(card), discardPile: (o.discB ?? []).map(card) }),
  ];
  return makeGame(players, {
    deck: deck.map(card),
    burned: o.burned === null || o.burned === undefined ? null : card(o.burned),
    faceUpRemoved: o.removed.map(card),
    currentTurn: 'A',
    pendingChoice: o.pending ?? null,
    capacity: 2,
    tokenTarget: 7,
  });
}

/** Play the turn and resolve the follow-up choice, returning both intents. */
function playTurn(s0: GameState, seed = 11): { play: ReturnType<typeof act>; choice: ReturnType<typeof act> | null; applied: GameState | null } {
  const play = act(s0, seed);
  if (play === null) return { play, choice: null, applied: null };
  const res = apply(s0, play);
  if (!res.ok) throw new Error(`scenario play rejected: ${res.error}`);
  if (res.state.pendingChoice === null) return { play, choice: null, applied: res.state };
  return { play, choice: act(res.state, seed + 1), applied: res.state };
}

function act(s: GameState, seed: number) {
  try {
    return strongIntent(s, 'A', opts(seed));
  } catch {
    return null;
  }
}

/** Rank played by the first intent (deduced from the state + which). */
function playedRank(s0: GameState, intent: { type: 'playCard'; which: 0 | 1 }): Rank {
  return s0.players.find((p) => p.id === 'A')!.hand[intent.which]!.rank;
}

describe('strong scenarios: Guard guesses from the posterior', () => {
  it('guesses the posterior argmax when the counts favor a rank (2p)', () => {
    const s = two({
      A: [1, 8],
      B: [7],
      discB: [2, 2, 3, 4], // Priests shown gone — only one two-copy rank left
      removed: [1, 1, 1],
      burned: 5,
    });
    const view = publicView(s, 'A');
    const fav = { rank: 5 as Rank, p: marginalHand(view, 'B', 5) };
    expect(fav.p).toBeGreaterThan(marginalHand(view, 'B', 4));
    for (const g of [2, 3, 4, 6, 7] as Rank[]) {
      expect(fav.p).toBeGreaterThan(marginalHand(view, 'B', g));
    }
    const { play, choice } = playTurn(s);
    expect(play).toMatchObject({ type: 'playCard', which: 0 }); // the Guard
    expect(playedRank(s, play as { type: 'playCard'; which: 0 | 1 })).toBe(1);
    expect(choice).toMatchObject({ type: 'choice' });
    expect((choice as { type: 'choice'; choice: { kind: 'guard'; namedRank: Rank } }).choice.namedRank).toBe(5);
  });
});

describe('strong scenarios: Baron math', () => {
  it('plays the Baron when the remaining card likely outranks the field', () => {
    const s = two({ A: [3, 6], B: [2], discB: [3, 4], removed: [1, 1, 2], burned: 8 });
    const view = publicView(s, 'A');
    // Believed chance the field beats a 6 is small.
    const beaten = 1 - marginalHand(view, 'B', 6);
    void beaten;
    const { play } = playTurn(s);
    expect(playedRank(s, play as { type: 'playCard'; which: 0 | 1 })).toBe(3); // Baron
  });

  it('declines the Baron when the remaining card is a 1 (guaranteed loss)', () => {
    const s = two({ A: [3, 1], B: [2], discB: [3, 4], removed: [1, 1, 1], burned: 8 });
    const { play } = playTurn(s);
    expect(playedRank(s, play as { type: 'playCard'; which: 0 | 1 })).toBe(1); // Guard, not Baron
  });
});

describe('strong scenarios: Princess safety', () => {
  it('never plays the Princess while another card is playable', () => {
    const s = two({ A: [5, 8], B: [1], discB: [2, 3], removed: [1, 1, 2], burned: 7 });
    const { play, applied } = playTurn(s);
    expect(playedRank(s, play as { type: 'playCard'; which: 0 | 1 })).not.toBe(8);
    expect(applied).not.toBeNull();
    expect(applied!.players.find((p) => p.id === 'A')!.out).toBe(false);
  });
});

describe('strong scenarios: Prince self-v-opponent', () => {
  it('never self-princes while holding the Princess (self would discard her)', () => {
    // A self-targeted Prince discards the whole hand — with the Princess in
    // hand that ends the round for the chooser. The opponent is the only
    // sane target.
    const s = two({
      A: [8],
      B: [1],
      discB: [3, 4],
      removed: [1, 1, 1],
      burned: 5,
      pending: { kind: 'prince', playerId: 'A', targets: ['A', 'B'] },
    });
    const choice = act(s, 3);
    expect(choice).toMatchObject({ type: 'choice', choice: { kind: 'prince', targetPlayerId: 'B' } });
  });

  it('targets itself when the opponent is protected (the only legal target)', () => {
    const protectedS = two({
      A: [2],
      B: [1],
      discB: [3, 4],
      removed: [1, 1, 1],
      burned: 8,
      pending: { kind: 'prince', playerId: 'A', targets: ['A'] },
    });
    protectedS.players[1]!.protected = true;
    const choice = act(protectedS, 3);
    expect(choice).toMatchObject({ type: 'choice', choice: { kind: 'prince', targetPlayerId: 'A' } });
  });
});

describe('strong scenarios: King timing', () => {
  it('a played King takes the intended opponent (the single target at 2p)', () => {
    const s = two({
      A: [2],
      B: [1],
      discB: [3, 4],
      removed: [1, 1, 1],
      burned: 8,
      pending: { kind: 'king', playerId: 'A', targets: ['B'] },
    });
    const choice = act(s, 4);
    expect(choice).toMatchObject({ type: 'choice', choice: { kind: 'king', targetPlayerId: 'B' } });
  });
});

describe('strong scenarios: forced-Countess hands', () => {
  it('a {7,5} decision state resolves by leading the Countess (the engine rejects the royal)', () => {
    // Such a hand can only appear in a constructed state: the engine enforces
    // the Countess at every hand change, so the brain must simply return her.
    const s = two({ A: [7, 5], B: [1], discB: [2, 3], removed: [1, 1, 2], burned: 8 });
    const play = strongIntent(s, 'A', opts(7));
    expect(playedRank(s, play as { type: 'playCard'; which: 0 | 1 })).toBe(7);
  });
});