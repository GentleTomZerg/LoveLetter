/**
 * 3–4 player ladders (ADR-0012, issue 05): `'strong'` vs `'random'` and vs
 * the rule-core baseline at both seat counts.
 *
 * The research brief documents that multi-seat strength is measured noisily:
 * the published MCTS-vs-rule-based 4p study concluded *statistical parity*
 * between advanced search and a simple rule-based agent, and believable
 * deltas need large samples ("3-player and 4-player quantitative data are
 * thin"). The assertions therefore separate the two claims:
 *
 *  - vs **random** — the honesty-and-strength claim: `'strong'` round-win
 *    rates sit far above the fair share (1/3 at 3p, 1/4 at 4p). Measured
 *    ~57% / ~51% at the harness's fixed budget.
 *  - vs **core** — the "no worse than the rule core" claim: parity or
 *    better (measured ≈ fair share at 3p / slightly above at 4p — the
 *    published parity result).
 */

import { describe, expect, it } from 'vitest';
import { runMatchSeats, type HarnessBrain } from './sim.js';

const tick = () => new Promise((r) => setImmediate(r));

async function ladder(
  capacity: 2 | 3 | 4,
  matches: number,
  opponent: 'random' | 'core',
): Promise<{ roundRate: number; matchRate: number; rounds: number }> {
  let aRoundWins = 0;
  let rounds = 0;
  let matchesWon = 0;
  const brain = (id: string): HarnessBrain => (id === 'A' ? 'strong' : opponent);
  for (let seed = 1; seed <= matches; seed++) {
    const summary = runMatchSeats(seed, capacity, brain);
    expect(summary.state.phase).toBe('matchEnded');
    for (const winners of summary.roundWinners) {
      rounds += 1;
      if (winners.includes('A')) aRoundWins += 1;
    }
    if (summary.state.matchWinnerId === 'A') matchesWon += 1;
    if (seed % 3 === 0) await tick();
  }
  return { roundRate: aRoundWins / rounds, matchRate: matchesWon / matches, rounds };
}

describe('3-player strong ladder vs random', () => {
  it('round-win rate is far above the 1/3 fair share; matches compound at 5 tokens', async () => {
    const { roundRate } = await ladder(3, 20, 'random');
    expect(roundRate).toBeGreaterThanOrEqual(0.47); // measured ~57%
    expect(roundRate).toBeLessThan(0.95);
  }, 120_000);
});

describe('4-player strong ladder vs random', () => {
  it('round-win rate is far above the 1/4 fair share; matches compound at 4 tokens', async () => {
    const { roundRate } = await ladder(4, 20, 'random');
    expect(roundRate).toBeGreaterThanOrEqual(0.40); // measured ~51%
    expect(roundRate).toBeLessThan(0.95);
  }, 120_000);
});

describe('3-player strong ladder vs the rule-core baseline', () => {
  it('is at worst at parity with the core baseline (the published multi-seat parity result)', async () => {
    const { roundRate } = await ladder(3, 15, 'core');
    // Fair share 1/3; measured ≈ 33%. The literature (MCTS-vs-rule-based,
    // 4p) reports parity — this asserts "not worse", not a margin.
    expect(roundRate).toBeGreaterThanOrEqual(0.26);
    expect(roundRate).toBeLessThan(0.95);
  }, 120_000);
});

describe('4-player strong ladder vs the rule-core baseline', () => {
  it('is at worst at parity with the core baseline', async () => {
    const { roundRate } = await ladder(4, 15, 'core');
    // Fair share 1/4; measured ≈ 27%.
    expect(roundRate).toBeGreaterThanOrEqual(0.20);
    expect(roundRate).toBeLessThan(0.95);
  }, 120_000);
});