/**
 * The strong robot brain (ADR-0012, issue 05): belief-state search behind
 * the `robotIntent` seam.
 *
 * `strongIntent(state, playerId)` is a pure `state → Intent` function like
 * its `'random'` sibling, but the intent it returns comes from searching the
 * belief from `belief.ts`. One engine serves every seat count:
 *
 *  - **Belief-weighted MCTS (all counts).** Hidden worlds are sampled *from
 *    the exact posterior* (never uniform/naive — ADR-0012 consequence; naive
 *    state sampling measured 0–11% vs random). Each sampled world is played
 *    out through a shared tree in which every seat picks the tree's
 *    best-so-far move, and per-move averages are expected match-win
 *    (terminal value from the live token state: first to the target wins,
 *    with a leader-weighted continuation for later rounds). Time-bounded
 *    (~150ms default; fail-soft to best-so-far), synchronous, deterministic
 *    under a seeded rng.
 *
 *  - **Exact 1-ply root at 2 seats.** The 2p posterior is small (opponent
 *    hand ∪ deck ∪ burn over ≤ ~11 unaccounted cards), so the root
 *    candidates are evaluated over the *full* posterior enumeration —
 *    `Σᵥ P(world) · value(world)` — with an exactness cap on the world count
 *    beyond which the posterior is sampled. This is the issue's "enumerate
 *    hidden worlds at their true posterior probability" where the
 *    enumeration is cheap, backed by the belief-weighted search for the
 *    continuation. (The research table's heuristic baseline wins ~71.8% vs
 *    random with zero search; the belief carries the strength — unbounded
 *    exact recursion to round end was measured at ~10⁶–10⁷ memo classes per
 *    decision and rejected as infeasible on-the-fly.)
 *
 *  - **Anti-exploitation (ADR-0012; the documented Huibers flaw):** the
 *    final choice randomizes among near-equal moves via the injected rng —
 *    never a fully deterministic policy.
 *
 * Honesty boundary (ADR-0009, ADR-0012): the search reasons from the public
 * projection only — own hand, face-up discards, hand sizes, deck presence.
 * The one escape hatch, `opts.clairvoyant` (swap the sampled belief for the
 * true hidden state — the peek-delta probe), is unreachable from server
 * config or protocol: `robotIntent` never sets it.
 */

import { apply } from './engine.js';
import { shuffle } from './random.js';
import {
  determinizedState,
  enumerateWorlds,
  marginalHand,
  marginalHandBelow,
  publicView,
  sampleWorld,
} from './belief.js';
import type { GameState, Intent, PendingChoice, Rank } from './types.js';

// ---------------------------------------------------------------------------
// Rule-core baseline ("core" kind): decent public-info heuristics — the
// MCTS rollout policy and the ladder baseline the strong brain is measured
// against.
// ---------------------------------------------------------------------------

/** Play the lower card (never the Princess; Handmaid protects a strong
 *  card); Guard guesses and targets from the posterior marginals; Baron
 *  only when likely to win; Prince fishes for the Princess; King seizes the
 *  highest-believed hand. Deterministic given the state. */
export function coreIntent(state: GameState, playerId: string, rng: () => number = Math.random): Intent {
  const view = publicView(state, playerId);
  const pc = state.pendingChoice;
  if (pc !== null) {
    if (pc.playerId !== playerId) throw new Error(`coreIntent: pending choice belongs to ${pc.playerId}`);
    return { type: 'choice', playerId, choice: coreChoice(state, pc, view) };
  }
  if (state.phase !== 'round' || state.currentTurn !== playerId) {
    throw new Error(`coreIntent: not your turn (phase=${state.phase})`);
  }
  const me = state.players.find((p) => p.id === playerId)!;
  const hand = me.hand.map((c) => c.rank);
  if (hand.length === 0) throw new Error(`coreIntent: ${playerId} has no cards`);
  const sortedHand = [...hand].sort((a, b) => a - b);
  // Forced Countess (a {7,5}/{7,6} hand can only arise in constructed
  // states — the engine enforces her at every hand change) — she must go
  // first; playing the royal instead is rejected by the engine.
  if (sortedHand.includes(7) && (sortedHand.includes(5) || sortedHand.includes(6))) {
    const which = me.hand.findIndex((c) => c.rank === 7);
    return { type: 'playCard', playerId, which: (which < 0 ? 0 : which) as 0 | 1 };
  }
  let toPlay: Rank = sortedHand[0]!;
  if (sortedHand.includes(8)) {
    // Never play the Princess while another card is playable.
    const rest = sortedHand.filter((r) => r !== 8);
    toPlay = rest.length > 0 ? rest[0]! : 8;
  }
  // Handmaid protects a strong card (≥5) or the Princess.
  if (toPlay !== 4 && sortedHand.includes(4) && (sortedHand.includes(8) || sortedHand[1]! >= 5)) {
    toPlay = 4;
  }
  const which = me.hand.findIndex((c) => c.rank === toPlay);
  return { type: 'playCard', playerId, which: (which < 0 ? 0 : which) as 0 | 1 };
}

function coreChoice(state: GameState, pc: PendingChoice, view: ReturnType<typeof publicView>): Extract<Intent, { type: 'choice' }>['choice'] {
  const chooserId = pc.playerId;
  const me = state.players.find((p) => p.id === chooserId)!;
  switch (pc.kind) {
    case 'guard': {
      let best: { v: number; t: string; g: Rank } | null = null;
      for (const t of pc.targets) {
        for (const g of pc.namedOptions) {
          const v = marginalHand(view, t, g);
          if (!best || v > best.v) best = { v, t, g };
        }
      }
      if (!best) return { kind: 'guard', targetPlayerId: pc.targets[0]!, namedRank: pc.namedOptions[0]! };
      return { kind: 'guard', targetPlayerId: best.t, namedRank: best.g };
    }
    case 'priest':
      return { kind: 'priest', targetPlayerId: pc.targets[0]! };
    case 'baron': {
      const myMax = Math.max(...me.hand.map((c) => c.rank), 0) as Rank;
      let bestT = pc.targets[0]!;
      let bestV = -Infinity;
      for (const t of pc.targets) {
        const below = marginalHandBelow(view, t, myMax);
        const tie = marginalHand(view, t, myMax);
        const v = below - Math.max(0, 1 - below - tie);
        if (v > bestV) { bestV = v; bestT = t; }
      }
      return { kind: 'baron', targetPlayerId: bestT };
    }
    case 'prince': {
      let bestT: string | null = null;
      let bestV = 0;
      for (const t of pc.targets) {
        if (t === pc.playerId) continue;
        const v = marginalHand(view, t, 8);
        if (v > bestV) { bestV = v; bestT = t; }
      }
      return { kind: 'prince', targetPlayerId: bestT ?? pc.playerId };
    }
    case 'king': {
      const myMax = Math.max(...me.hand.map((c) => c.rank), 0) as Rank;
      let bestT = pc.targets[0]!;
      let bestV = -Infinity;
      for (const t of pc.targets) {
        const below = marginalHandBelow(view, t, myMax);
        const v = (1 - below) - below; // swap unless strongly outranked
        if (v > bestV) { bestV = v; bestT = t; }
      }
      return { kind: 'king', targetPlayerId: bestT };
    }
  }
}

// ---------------------------------------------------------------------------
// Belief-weighted MCTS (3–4 seats, and 2 seats with the exact root)
// ---------------------------------------------------------------------------

export interface StrongOptions {
  /** Seeded rng → the search is deterministic given a fixed iteration count.
   *  Default `Math.random` (production: per-room, unseeded, ADR-0011). */
  rng?: () => number;
  /** Per-turn search budget (ms). Default 150 — well inside the ~4.8s
   *  narration slot (ADR-0011). In this wall-clock mode the iteration count
   *  is machine-dependent, so seed-determinism requires a fixed
   *  `maxIterations` (the harness and tests use that); the wall-clock
   *  variance only ever moves the choice among near-equal moves, which are
   *  seeded-randomized anyway. */
  timeBudgetMs?: number;
  /** Hard iteration cap; tests use this instead of the wall clock. */
  maxIterations?: number;
  /** Minimum iterations run even when the budget expires early. */
  minIterations?: number;
  /** Exhaustive-root world cap at 2 seats (exact where small). */
  exactWorldCap?: number;
  /** TEST-ONLY (peek-delta probe, ADR-0012): search the true hidden world
   *  instead of sampled beliefs. Unreachable via `robotIntent`. */
  clairvoyant?: boolean;
}

interface MctCandidate {
  visits: number;
  sums: number[]; // per-seat accumulated terminal values
}
interface MctNode {
  visits: number;
  candidates: Map<string, MctCandidate>;
}

/** Stable key for a full (determinized) state. */
function stateKey(s: GameState): string {
  const players = s.players.map((p) =>
    `${p.id}:${[...p.hand.map((c) => c.rank)].sort((a, b) => a - b).join('')}:${p.discardPile.map((c) => c.rank).sort().join('')}${p.out ? 'O' : ''}${p.protected ? 'P' : ''}${p.tokens}`,
  ).join('|');
  const deck = s.deck.map((c) => c.rank).join(',');
  const burn = s.burned === null ? '.' : s.burned.rank;
  const pc = s.pendingChoice === null
    ? '.'
    : `${s.pendingChoice.kind}:${s.pendingChoice.playerId}:${s.pendingChoice.targets.join('')}:${'namedOptions' in s.pendingChoice ? s.pendingChoice.namedOptions.join('') : ''}`;
  return `${s.phase}|${s.currentTurn ?? '.'}|${players}|${deck}|${burn}|${pc}`;
}

/** Canonical action keys for a state (the legal set depends only on public
 *  info plus the actor's own hand). */
function legalIntents(s: GameState): string[] {
  const pc = s.pendingChoice;
  if (pc !== null) {
    if (pc.kind === 'guard') {
      return pc.targets.flatMap((t) => pc.namedOptions.map((g) => `choice:${t}:${g}`));
    }
    return pc.targets.map((t) => `choice:${t}`);
  }
  const actor = s.players.find((p) => p.id === s.currentTurn)!;
  return [...new Set(actor.hand.map((c) => c.rank))].map((r) => `play:${r}`);
}

/** An intent's canonical key in the state it will be applied to. */
function intentKeyOf(s: GameState, intent: Intent): string {
  if (intent.type === 'playCard') {
    const actor = s.players.find((p) => p.id === intent.playerId)!;
    const rank = actor.hand[intent.which]!.rank;
    return `play:${rank}`;
  }
  if (intent.type === 'choice') {
    const ch = intent.choice;
    return ch.kind === 'guard' ? `choice:${ch.targetPlayerId}:${ch.namedRank}` : `choice:${ch.targetPlayerId}`;
  }
  return 'other';
}

/** A Guard candidate at 2p is a three-part choice key. */
function isGuardCandidate(key: string): boolean {
  return key.startsWith('choice:') && key.split(':').length === 3;
}

function concreteIntent(s: GameState, actorId: string, key: string): Intent {
  const [kind, a, b] = key.split(':');
  if (kind === 'play') {
    const actor = s.players.find((p) => p.id === actorId)!;
    const rank = Number(a) as Rank;
    const which = actor.hand.findIndex((c) => c.rank === rank);
    return { type: 'playCard', playerId: actorId, which: (which < 0 ? 0 : which) as 0 | 1 };
  }
  if (kind === 'choice') {
    if (b !== undefined && a !== undefined) {
      return { type: 'choice', playerId: actorId, choice: { kind: 'guard', targetPlayerId: a, namedRank: Number(b) as Rank } };
    }
    const pc = s.pendingChoice!;
    return {
      type: 'choice',
      playerId: actorId,
      choice: { kind: pc.kind, targetPlayerId: a ?? pc.targets[0]! } as Extract<Intent, { type: 'choice' }>['choice'],
    };
  }
  throw new Error(`bad action key ${key}`);
}

/** Terminal match-win value per seat at round end: first to the target
 *  wins; the continuation is leader-weighted (closer to the target →
 *  likelier to finish first across future rounds). A round that ends the
 *  match gives the winner 1 and the losers 0. */
function terminalValues(s: GameState, target: number): number[] {
  if (s.phase === 'matchEnded') {
    return s.players.map((p) => (p.id === s.matchWinnerId ? 1 : 0));
  }
  const out = s.players.map((p) => (p.tokens >= target ? 1 : 1 / (target - p.tokens)));
  const sum = out.reduce((a, b) => a + b, 0);
  if (sum <= 0) return s.players.map(() => 0);
  return out.map((v) => v / sum);
}

/** One full playout from a decision state through the shared tree, ending
 *  at round end; returns the path of (node key, action, seat) entries and
 *  the terminal state. All seats pick the tree's best-so-far move (UCB for
 *  exploration while the node is young), falling back to the rule-core
 *  rollout on a fresh node. */
function playout(s: GameState, seats: GameState['players'], tree: Map<string, MctNode>, C: number, rng: () => number): { path: Array<{ key: string; action: string; seatIdx: number }>; terminal: GameState } {
  const path: Array<{ key: string; action: string; seatIdx: number }> = [];
  let cur = s;
  while (cur.phase === 'round') {
    const pc = cur.pendingChoice;
    const actorId = pc !== null ? pc.playerId : cur.currentTurn!;
    const actorIdx = seats.findIndex((p) => p.id === actorId);
    const key = stateKey(cur);
    let node = tree.get(key);
    if (node === undefined) {
      node = { visits: 0, candidates: new Map() };
      tree.set(key, node);
    }
    const candidates = legalIntents(cur);
    let chosen: string | null = null;
    if (node.candidates.size === 0) {
      chosen = null; // fresh node → rollout policy
    } else {
      let bestU = -Infinity;
      for (const cand of candidates) {
        const st = node.candidates.get(cand);
        if (st === undefined) { chosen = cand; break; } // explore an unvisited candidate first
        const u = st.sums[actorIdx]! / st.visits + C * Math.sqrt(Math.log(node.visits + 1) / st.visits);
        if (u > bestU) { bestU = u; chosen = cand; }
      }
    }
    const intent = chosen === null
      ? coreIntent(cur, actorId, rng)
      : concreteIntent(cur, actorId, chosen);
    const intentKey = chosen ?? intentKeyOf(cur, intent);
    const res = apply(cur, intent);
    if (!res.ok) throw new Error(`strong MCTS: legal intent rejected ${JSON.stringify(intent)}: ${res.error}`);
    cur = res.state;
    path.push({ key, action: intentKey, seatIdx: actorIdx });
    if (res.events.some((e) => e.type === 'roundEnded')) break;
  }
  return { path, terminal: cur };
}

/** The exact 2p root: enumerate hidden worlds at their true posterior
 *  weight (capped) and play each root action against every world, so the
 *  root averages are exact over the belief where the enumeration is cheap.
 *  Returns the root actions' stats. */
function exact2pRoot(
  state: GameState,
  meId: string,
  tree: Map<string, MctNode>,
  C: number,
  seats: GameState['players'],
  target: number,
  cap: number,
  rng: () => number,
  clairvoyantWorld: ReturnType<typeof clairvoyantWorldOf> | null,
): Map<string, MctCandidate> {
  const view = publicView(state, meId);
  const meIdx = seats.findIndex((p) => p.id === meId);
  const rootKey = stateKey(state);
  let node = tree.get(rootKey);
  if (node === undefined) {
    node = { visits: 0, candidates: new Map() };
    tree.set(rootKey, node);
  }
  const candidates = legalIntents(state);
  for (const cand of candidates) {
    if (!node.candidates.has(cand)) node.candidates.set(cand, { visits: 0, sums: seats.map(() => 0) });
  }

  const weighted = clairvoyantWorld
    ? [{ world: { hands: clairvoyantWorld.hands, deck: clairvoyantWorld.deck, burned: clairvoyantWorld.burned }, weight: 1 }]
    : enumerateWorlds(view).slice(0, cap === Infinity ? Number.MAX_SAFE_INTEGER : cap);
  const totalWeight = weighted.reduce((s, w) => s + w.weight, 0);

  // Guard guesses are evaluated with the closed form over the exact
  // posterior: P(hit)·1 + (1−P(hit))·V̄, where V̄ is the best continuation
  // value from the same position. The miss continuation differs per guess
  // only through the post-miss belief update (second-order), and the closed
  // form pins the guess choice to the posterior argmax — the "Guard guesses
  // from the posterior" requirement. Everything else plays out per world.
  const guardKeys = candidates.filter(isGuardCandidate);
  const playKeys = candidates.filter((a) => !guardKeys.includes(a));

  // First pass: the non-guard candidates by playout, then V̄.
  for (const a of playKeys) {
    const st = node.candidates.get(a)!;
    for (const w of weighted) {
      const intent = concreteIntent(state, meId, a);
      // Marginalize draw order: content is exhaustive-exact, each ordering
      // of a deck multiset is equally likely, so shuffle with the rng.
      const world: typeof w.world = {
        hands: w.world.hands,
        deck: shuffle(w.world.deck, rng),
        burned: w.world.burned,
      };
      let s = determinizedState(state, meId, world);
      const res = apply(s, intent);
      if (!res.ok) throw new Error(`strong root: legal intent rejected ${JSON.stringify(intent)}: ${res.error}`);
      s = res.state;
      const { path, terminal } = playout(s, seats, tree, C, rng);
      const values = terminalValues(terminal, target);
      const weight = w.weight / totalWeight;
      st.visits += weight;
      for (let i = 0; i < seats.length; i++) st.sums[i]! += weight * values[i]!;
      // Backprop the path (all seats' values — the same convention as the
      // sampled iterations).
      for (const entry of path) {
        const n = tree.get(entry.key)!;
        n.visits += weight;
        let as = n.candidates.get(entry.action);
        if (as === undefined) { as = { visits: 0, sums: seats.map(() => 0) }; n.candidates.set(entry.action, as); }
        as.visits += weight;
        for (let i = 0; i < seats.length; i++) as.sums[i]! += weight * values[i]!;
      }
    }
  }

  // V̄: the best continuation the position offers without this guard.
  let vBar = 0.5;
  for (const a of playKeys) {
    const st = node.candidates.get(a);
    if (st && st.visits > 0) vBar = Math.max(vBar, st.sums[meIdx]! / st.visits);
  }

  // Second pass: the guard guesses by the closed-form formula.
  for (const a of guardKeys) {
    const [,, g] = a.split(':');
    const rank = Number(g) as Rank;
    const st = node.candidates.get(a)!;
    let pHit = 0;
    for (const w of weighted) {
      if ((w.world.hands.get(state.players.find((p) => p.id !== meId)!.id) ?? []).includes(rank)) {
        pHit += w.weight / totalWeight;
      }
    }
    const value = pHit + (1 - pHit) * vBar;
    st.visits += 1;
    for (let i = 0; i < seats.length; i++) st.sums[i]! += (i === meIdx ? value : 1 - value);
  }

  return node.candidates;
}

/** The true hidden world (test-only clairvoyant mode). */
function clairvoyantWorldOf(state: GameState, meId: string) {
  return {
    hands: new Map(state.players.filter((p) => p.id !== meId && !p.out).map((p) => [p.id, p.hand.map((c) => c.rank)])),
    deck: state.deck.map((c) => c.rank),
    burned: state.burned === null ? null : state.burned.rank,
  };
}


/** Belief-weighted MCTS for any seat count, with the exhaustive 2p root. */
function mctsIntent(state: GameState, meId: string, opts: Required<Pick<StrongOptions, 'rng' | 'timeBudgetMs' | 'maxIterations' | 'minIterations' | 'clairvoyant'>> & { exactWorldCap: number }): Intent {
  const view = publicView(state, meId);
  const seats = state.players;
  const meIdx = seats.findIndex((p) => p.id === meId);
  const target = state.tokenTarget;
  const C = 1.2;
  const is2p = seats.length === 2;

  const tree = new Map<string, MctNode>();
  const trueWorld = opts.clairvoyant ? clairvoyantWorldOf(state, meId) : null;

  // 2p: the exhaustive root pass (exact posterior where small).
  if (is2p) {
    exact2pRoot(state, meId, tree, C, seats, target, opts.exactWorldCap, opts.rng, trueWorld);
  }

  const deadline = Date.now() + opts.timeBudgetMs;
  const maxIter = opts.maxIterations;

  const rootKey = stateKey(state);
  for (let iter = 0; iter < maxIter; iter++) {
    const world = trueWorld ?? sampleWorld(view, opts.rng);
    const s0 = determinizedState(state, meId, world);
    const { path, terminal } = playout(s0, seats, tree, C, opts.rng);
    const values = terminalValues(terminal, target);
    // The sampled root's first action shares the true root's public action
    // keys, so the extra budget refines the 2p decision directly. Guard
    // guesses are excluded: their root values are the exact closed form
    // (see `exact2pRoot`) and the sampled noise would dilute the posterior
    // argmax.
    if (is2p && path.length > 0 && !isGuardCandidate(path[0]!.action)) {
      const first = path[0]!;
      const rn = tree.get(rootKey);
      if (rn !== undefined) {
        const st = rn.candidates.get(first.action);
        if (st !== undefined) {
          st.visits += 1;
          for (let i = 0; i < seats.length; i++) st.sums[i]! += values[i]!;
        }
      }
    }
    for (const entry of path) {
      const node = tree.get(entry.key)!;
      node.visits += 1;
      let st = node.candidates.get(entry.action);
      if (st === undefined) {
        st = { visits: 0, sums: seats.map(() => 0) };
        node.candidates.set(entry.action, st);
      }
      st.visits += 1;
      for (let i = 0; i < seats.length; i++) st.sums[i]! += values[i]!;
    }
    if (iter + 1 >= opts.minIterations && Date.now() >= deadline) break;
  }

  const root = tree.get(stateKey(state));
  let best: { key: string; avg: number } | null = null;
  if (root !== undefined) {
    for (const [cand, st] of root.candidates) {
      if (st.visits <= 0) continue;
      const avg = st.sums[meIdx]! / st.visits;
      if (best === null || avg > best.avg) best = { key: cand, avg };
    }
  }
  if (best === null || root === undefined) return coreIntent(state, meId, opts.rng);
  // Anti-exploitation: randomize among near-equal moves (seeded rng).
  const eps = Math.max(2e-3, 2e-2 * best.avg);
  const near = [...root.candidates].filter(([, st]) => st.visits > 0 && st.sums[meIdx]! / st.visits >= best.avg - eps);
  const picked = near[Math.floor(opts.rng() * near.length)]![0]!;
  try {
    const intent = concreteIntent(state, meId, picked);
    // Princess safety is a hard rule: discarding her ends the round with
    // certainty, which is strictly dominated whenever another card can be
    // played — the search's near-equal band must never choose her. Covers
    // both voluntary plays and a self-targeted Prince (whose ruling
    // discards the whole hand).
    if (intent.type === 'playCard') {
      const me = state.players.find((p) => p.id === meId)!;
      const played = me.hand[intent.which];
      if (played && played.rank === 8 && me.hand.some((c) => c.rank !== 8)) {
        const other = me.hand.findIndex((c) => c.rank !== 8);
        return { type: 'playCard', playerId: meId, which: other as 0 | 1 };
      }
    }
    if (intent.type === 'choice' && intent.choice.kind === 'prince' && intent.choice.targetPlayerId === meId) {
      const me = state.players.find((p) => p.id === meId)!;
      const meHoldsPrincess = me.hand.some((c) => c.rank === 8);
      if (meHoldsPrincess) {
        const pc = state.pendingChoice;
        const other = pc?.targets.find((t) => t !== meId);
        if (other !== undefined) {
          return { type: 'choice', playerId: meId, choice: { kind: 'prince', targetPlayerId: other } };
        }
      }
    }
    return intent;
  } catch {
    return coreIntent(state, meId, opts.rng);
  }
}

// ---------------------------------------------------------------------------
// Public driver
// ---------------------------------------------------------------------------

/**
 * Choose a legal `playCard` or `choice` for `playerId` from `state` by
 * searching the belief. One engine at every seat count: belief-weighted
 * MCTS, with an exhaustive exact root at 2 seats. Never returns
 * `nextRound`/`rematch`; never reads the true deck, burned card, or other
 * hands (unless `clairvoyant` — test-only). Falls back to the rule-core
 * baseline rather than throwing.
 */
export function strongIntent(state: GameState, playerId: string, opts: StrongOptions = {}): Intent {
  const rng = opts.rng ?? Math.random;
  if (state.phase === 'round' && state.pendingChoice === null && state.currentTurn === playerId) {
    const me = state.players.find((p) => p.id === playerId);
    if (me && me.hand.length > 0) {
      const has = (r: Rank) => me.hand.some((c) => c.rank === r);
      if (has(7) && (has(5) || has(6))) {
        const which = me.hand.findIndex((c) => c.rank === 7);
        return { type: 'playCard', playerId, which: (which < 0 ? 0 : which) as 0 | 1 };
      }
    }
  }
  const options = {
    rng,
    timeBudgetMs: opts.timeBudgetMs ?? 150,
    maxIterations: opts.maxIterations ?? 100_000,
    minIterations: opts.minIterations ?? 30,
    clairvoyant: opts.clairvoyant ?? false,
    exactWorldCap: opts.exactWorldCap ?? 4000,
  };
  try {
    if (state.phase !== 'round') throw new Error('not in round');
    return mctsIntent(state, playerId, options);
  } catch {
    return coreIntent(state, playerId, rng);
  }
}
