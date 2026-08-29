/**
 * `addBots` (ticket 01, B3): the server-only lobby action that seats a Robot
 * per empty seat. Robots are seats like any other — named from a fixed pool,
 * marked `robot: true`, never special-cased in play resolution (ADR-0009,
 * ADR-0010). The room always fills to capacity, so the existing full-check
 * auto-start deals the round; an `addBots` with no empty seats is an ok
 * no-op, so a stale double-press never errors.
 */

import { describe, expect, it } from 'vitest';
import { apply, buildView, reduceView, ROBOT_NAMES } from '../src/index.js';
import type { ViewState } from '../src/index.js';
import { eventsOf, makeGame, makeLobby, p, seededRng } from './helpers.js';

const rng = seededRng(1);

/** Open a room with the creator seated, then press the action as them. */
function createAndAddBots(capacity: 2 | 3 | 4) {
  let result = apply(null, { type: 'createRoom', roomCode: 'TEST', capacity, playerId: 'A', playerName: 'Alice' }, rng);
  if (!result.ok) throw new Error(result.error);
  return apply(result.state, { type: 'addBots', playerId: 'A' }, rng);
}

describe('addBots (server-only lobby action)', () => {
  it('seats a robot in every empty seat, named from the pool in seat order', () => {
    const result = createAndAddBots(4);
    expect(result.ok).toBe(true);
    if (!result.ok) return;
    const s = result.state;
    expect(s.players).toHaveLength(4);

    const robots = s.players.filter((x) => x.robot);
    expect(robots).toHaveLength(3);
    // Distinct, in-pool names — never a human's chosen name, never a repeat.
    expect(robots.map((x) => x.name)).toEqual([ROBOT_NAMES[0], ROBOT_NAMES[1], ROBOT_NAMES[2]]);
    expect(new Set(robots.map((x) => x.name)).size).toBe(robots.length);
    // Robot ids are minted server-side, distinct from human ids.
    expect(robots.map((x) => x.id)).toEqual(['robot-0', 'robot-1', 'robot-2']);

    // The human seat keeps its identity — robot is pure metadata.
    expect(s.players[0]).toMatchObject({ id: 'A', name: 'Alice', robot: false });

    // One playerJoined per robot so the view and replay see them arrive.
    const joins = eventsOf(result.events, 'playerJoined');
    expect(joins).toHaveLength(3);
    expect(joins.every((e) => e.player.robot)).toBe(true);
  });

  it('auto-starts the round when the table fills (B3 — no new start logic)', () => {
    const result = createAndAddBots(2);
    expect(result.ok).toBe(true);
    if (!result.ok) return;
    expect(result.state.phase).toBe('round');
    expect(result.state.roundNumber).toBe(1);
    expect(eventsOf(result.events, 'roundStarted')).toHaveLength(1);
    // Every seat was dealt and the first turn drew, exactly as a full
    // human table would.
    expect(eventsOf(result.events, 'cardDealt')).toHaveLength(2);
    expect(eventsOf(result.events, 'turnStarted')[0]).toMatchObject({ playerId: 'A' });
  });

  it('rejects outside the lobby, like joinRoom', () => {
    const round = makeGame([p('A'), p('B')]);
    expect(apply(round, { type: 'addBots', playerId: 'A' })).toMatchObject({ ok: false });

    const ended = makeGame([p('A'), p('B')], { phase: 'roundEnded', currentTurn: null });
    expect(apply(ended, { type: 'addBots', playerId: 'A' })).toMatchObject({ ok: false });

    const won = makeGame([p('A'), p('B')], { phase: 'matchEnded', currentTurn: null, matchWinnerId: 'A' });
    expect(apply(won, { type: 'addBots', playerId: 'A' })).toMatchObject({ ok: false });
  });

  it('rejects an actor who is not seated (the server stamps from a socket)', () => {
    const result = apply(makeLobby(2, ['A']), { type: 'addBots', playerId: 'Z' });
    expect(result).toMatchObject({ ok: false });
  });

  it('is an ok no-op on a full lobby — the action never errors while it is showing', () => {
    const full = makeLobby(2, ['A', 'B']);
    const result = apply(full, { type: 'addBots', playerId: 'A' });
    expect(result.ok).toBe(true);
    if (!result.ok) return;
    expect(result.events).toEqual([]);
    expect(result.state).toEqual(full); // nothing changed
    // Note: a press that lands after the room auto-started hits the
    // lobby-only check above; the server swallows that stale press before it
    // reaches the client as an error (ticket 03, like nextRound).
  });
});

describe('addBots alongside humans', () => {
  it('fills only seats a human has not taken — humans join freely first', () => {
    let result = apply(null, { type: 'createRoom', roomCode: 'TEST', capacity: 4, playerId: 'A', playerName: 'Alice' }, rng);
    if (!result.ok) throw new Error(result.error);
    result = apply(result.state, { type: 'joinRoom', playerId: 'B', playerName: 'Bob' }, rng);
    if (!result.ok) throw new Error(result.error);
    expect(result.state.phase).toBe('lobby'); // still open — joinRoom worked normally

    result = apply(result.state, { type: 'addBots', playerId: 'B' }, rng);
    expect(result.ok).toBe(true);
    if (!result.ok) return;
    // Seat order is preserved: A and B keep their seats, robots fill the tail.
    expect(result.state.players.map((x) => x.id)).toEqual(['A', 'B', 'robot-0', 'robot-1']);
    expect(result.state.players.map((x) => x.robot)).toEqual([false, false, true, true]);
    expect(result.state.phase).toBe('round');
  });

  it('never seats a robot into a spot a human later takes — robots appear only via addBots', () => {
    const s = makeLobby(3, ['A']);
    const result = apply(s, { type: 'joinRoom', playerId: 'B', playerName: 'Bob' });
    expect(result.ok).toBe(true);
    if (!result.ok) return;
    expect(result.state.players.map((x) => x.id)).toEqual(['A', 'B']);
    expect(result.state.players.some((x) => x.robot)).toBe(false);
    // The room is human-only until the explicit action seats robots.
    const withBots = apply(result.state, { type: 'addBots', playerId: 'A' });
    expect(withBots.ok).toBe(true);
    if (!withBots.ok) return;
    expect(withBots.state.players.map((x) => x.id)).toEqual(['A', 'B', 'robot-0']);
    expect(withBots.state.players.map((x) => x.robot)).toEqual([false, false, true]);
  });

  it('a full human room cannot be joined by robots (addBots is a no-op)', () => {
    const result = apply(makeLobby(2, ['A', 'B']), { type: 'addBots', playerId: 'A' });
    expect(result.ok).toBe(true);
    if (!result.ok) return;
    expect(result.state.players).toHaveLength(2);
    expect(result.state.players.every((x) => !x.robot)).toBe(true);
  });
});

describe('robot seats flow into views (B7)', () => {
  it('marks robot seats in buildView snapshots, humans never', () => {
    const result = createAndAddBots(3);
    if (!result.ok) throw new Error(result.error);
    const view = buildView(result.state, 'A');
    expect(view.players.map((x) => [x.id, x.robot])).toEqual([
      ['A', false],
      ['robot-0', true],
      ['robot-1', true],
    ]);
  });

  it('carries robot through reduceView replay of the join events', () => {
    const created = apply(null, { type: 'createRoom', roomCode: 'TEST', capacity: 2, playerId: 'A', playerName: 'Alice' }, rng);
    if (!created.ok) throw new Error(created.error);
    const result = apply(created.state, { type: 'addBots', playerId: 'A' }, rng);
    if (!result.ok) throw new Error(result.error);

    // A fresh client builds from the pre-action snapshot, then folds the
    // addBots batch — the robot seat must arrive marked.
    let view: ViewState | null = buildView(created.state, 'A');
    for (const e of result.events) view = reduceView(view, e, 'A');
    expect(view!.players.map((x) => [x.id, x.robot])).toEqual([
      ['A', false],
      ['robot-0', true],
    ]);
  });
});