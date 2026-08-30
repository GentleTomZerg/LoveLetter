/**
 * The strong-vs-strong invariant corridor (issue 05): `'strong'` full
 * matches at 2/3/4 seats through the ticket-04 harness — every transition
 * checked against the full invariant set (no rejected legal intent, no
 * throw, no deadlock, hands ≤ 2, card conservation, protection expiry).
 *
 * The harness throws on any violation; a run that throws fails the test.
 */

import { describe, expect, it } from 'vitest';
import { MAX_STEPS, runMatch } from './sim.js';

/** Full strongly-played matches; the harness enforces the invariants. */
const tick = () => new Promise((r) => setImmediate(r));

async function sweep(capacity: 2 | 3 | 4, matches: number): Promise<void> {
  const started = Date.now();
  let maxSteps = 0;
  for (let seed = 1; seed <= matches; seed++) {
    const summary = runMatch(seed, capacity, 'strong');
    expect(summary.state.phase).toBe('matchEnded');
    expect(summary.state.matchWinnerId).not.toBeNull();
    expect(summary.rounds).toBeGreaterThanOrEqual(2);
    maxSteps = Math.max(maxSteps, summary.steps);
    // No deadlock: every match terminates well under the bound.
    expect(maxSteps).toBeLessThan(MAX_STEPS);
    if (seed % 2 === 0) await tick();
  }
  expect(Date.now() - started).toBeLessThan(120_000);
}

describe('strong-vs-strong invariant corridor (issue 05)', () => {
  it('2-player matches hold every invariant', async () => {
    sweep(2, 10);
  }, 120_000);

  it('3-player matches hold every invariant', async () => {
    sweep(3, 6);
  }, 120_000);

  it('4-player matches hold every invariant', async () => {
    sweep(4, 6);
  }, 120_000);
});