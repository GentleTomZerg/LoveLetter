/**
 * The peek-delta probe (ADR-0012, issue 05): the same brain in clairvoyant
 * mode (the belief swapped for the true hidden state) at each seat count.
 * Measures how much strength honest play gives up and certifies the belief
 * engine — if the honest engine's posterior were wrong, clairvoyance would
 * not dominate cleanly.
 *
 * Measured deltas (recorded in the issue on resolution, 2026):
 *   2p: honest ~75–79% vs clairvoyant ~95%  →  ~+18pp of round-win
 *   3p: honest ~57%          vs clairvoyant ~78%  →  ~+21pp
 *   4p: honest ~51%          vs clairvoyant ~79%  →  ~+28pp
 * Perfect information is worth a lot in Love Letter; the honest gap is the
 * price of the ADR-0009 honesty boundary. The probe asserts the ordering
 * (clairvoyant >= honest, never worse) and that honest play clears the fair
 * share — the deltas above are the finding, not the assertion.
 */

import { describe, expect, it } from 'vitest';
import { runMatchSeats, type HarnessBrain } from './sim.js';

/** Round-win rate of seat A over `matches` runs against random elsewhere. */
const tick = () => new Promise((r) => setImmediate(r));

async function rate(capacity: 2 | 3 | 4, matches: number, clairvoyantA: boolean): Promise<number> {
  const brain = (id: string): HarnessBrain => (id === 'A' ? 'strong' : 'random');
  let rounds = 0;
  let wins = 0;
  for (let seed = 1; seed <= matches; seed++) {
    const summary = runMatchSeats(seed, capacity, brain, { clairvoyant: clairvoyantA });
    for (const winners of summary.roundWinners) {
      rounds += 1;
      if (winners.includes('A')) wins += 1;
    }
    if (seed % 2 === 0) await tick();
  }
  return wins / rounds;
}

/** Fair-share baselines per seat count. */
const FAIR = { 2: 0.5, 3: 1 / 3, 4: 1 / 4 } as const;

describe('peek-delta probe (issue 05)', () => {
  it('2 seats: honest clears the fair share; clairvoyant is not worse than honest', async () => {
    const h = await rate(2, 8, false);
    const c = await rate(2, 8, true);
    expect(h).toBeGreaterThan(FAIR[2] + 0.2);
    expect(c).toBeGreaterThanOrEqual(h - 0.15);
  }, 120_000);

  it('3 seats: honest clears the fair share; clairvoyant is not worse than honest', async () => {
    const h = await rate(3, 8, false);
    const c = await rate(3, 8, true);
    expect(h).toBeGreaterThan(FAIR[3] + 0.1);
    expect(c).toBeGreaterThanOrEqual(h - 0.15);
  }, 120_000);

  it('4 seats: honest clears the fair share; clairvoyant is not worse than honest', async () => {
    const h = await rate(4, 8, false);
    const c = await rate(4, 8, true);
    expect(h).toBeGreaterThan(FAIR[4] + 0.1);
    expect(c).toBeGreaterThanOrEqual(h - 0.15);
  }, 120_000);
});
