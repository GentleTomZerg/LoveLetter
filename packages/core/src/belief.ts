/**
 * The shared belief engine for the strong robot brain (ADR-0012, issue 05).
 *
 * The exact posterior over the hidden cards — every other seat's hand, the
 * draw deck, and the face-down burned card — built strictly from public
 * information: the observer's own hand, face-up discards, the deck
 * composition, hand sizes, and play history. Play history enters **exactly**,
 * not heuristically: a card that came and went through a seat (played,
 * forced-discarded, or revealed on elimination) is no longer held there, so
 * the moment it becomes public it is excluded from that seat's possible
 * hand. The unaccounted multiset below is that exclusion: `composition`
 * minus the observer's hand minus every public card, distributed over the
 * remaining hidden slots (hands, deck, burn).
 *
 * The generative model: the round is a uniform shuffle of the deck; the
 * burn, the face-up removals (2p), the deals, and the draws fix who
 * possesses which card when; public reveals pin specific cards. Conditional
 * on every observation the remaining hidden slots are filled by the
 * unaccounted multiset with copies of the same rank distinguishable — the
 * multivariate hypergeometric. This matches the published belief family the
 * tracker checks against (fosskers "Love Letter Tracker"): per-opponent
 * posteriors recomputed from the unexposed cards (hands, deck, "the hole")
 * after every public reveal.
 *
 * Honesty boundary (ADR-0009, ADR-0012): every entry point here derives
 * from a `PublicView` — the state's public projection. The true deck,
 * burned card, and opponents' hands are never read. The single clairvoyant
 * escape hatch lives on the strong brain (`strongIntent`'s test-only
 * `clairvoyant` option) and is unreachable from server config or protocol.
 */

import { CARD_COUNTS, cardOf } from './cards.js';
import type { GameState, Rank } from './types.js';

/** A seat's public projection: everything the rules make visible. */
export interface SeatPublic {
  id: string;
  /** Current hand size (0–2); out seats hold none. Public in LL. */
  handCount: number;
  /** Face-up discards in play order — public. */
  discardPile: Rank[];
  tokens: number;
  protected: boolean;
  out: boolean;
}

/** The public facts a robot may reason from (ADR-0012's belief inputs). */
export interface PublicView {
  observerId: string;
  /** The observer's own hand — exact, the one private fact they own. */
  myHand: Rank[];
  seats: SeatPublic[];
  /** Cards in the draw deck (real count; contents hidden). */
  deckCount: number;
  /** The face-down burn slot is still unclaimed (presence is public). */
  burnedAlive: boolean;
  /** 2p only: the three face-up removed cards — public. */
  removed: Rank[];
  /** Deck composition the belief is computed over (extendable). */
  composition: Record<Rank, number>;
}

/** Derive the public projection of a state for one observer. The hidden
 *  fields of `state` (deck contents, burned card, other hands) are never
 *  touched — the projection reads only hand counts, discards, and presence. */
export function publicView(state: GameState, observerId: string): PublicView {
  const me = state.players.find((p) => p.id === observerId);
  return {
    observerId,
    myHand: me ? me.hand.map((c) => c.rank) : [],
    seats: state.players.map((p) => ({
      id: p.id,
      handCount: p.hand.length,
      discardPile: p.discardPile.map((c) => c.rank),
      tokens: p.tokens,
      protected: p.protected,
      out: p.out,
    })),
    deckCount: state.deck.length,
    burnedAlive: state.burned !== null,
    removed: state.faceUpRemoved.map((c) => c.rank),
    composition: { ...CARD_COUNTS },
  };
}

/** The multiset of cards no one has seen: `composition` minus the
 *  observer's hand minus every public card (all discards + removals).
 *  These cards fill the hidden slots: other seats' hands, the deck, and the
 *  burn. Every revealed card is excluded — the exact form of "a card that
 *  came and went through a seat isn't still held". */
export function unaccounted(view: PublicView): Record<Rank, number> {
  const counts = { ...view.composition } as Record<Rank, number>;
  const take = (r: Rank) => {
    if (counts[r] > 0) counts[r] -= 1;
  };
  for (const r of view.myHand) take(r);
  for (const seat of view.seats) for (const r of seat.discardPile) take(r);
  for (const r of view.removed) take(r);
  return counts;
}

/** Total hidden slots: deck + burn + every *other* in-round hand (the
 *  observer's own hand is known, never a hidden slot). The tests assert
 *  this always equals the size of the unaccounted multiset (conservation). */
export function hiddenSlotCount(view: PublicView): number {
  return view.deckCount + (view.burnedAlive ? 1 : 0)
    + view.seats.filter((s) => !s.out && s.id !== view.observerId)
      .reduce((n, s) => n + s.handCount, 0);
}

function totalCounts(counts: Record<Rank, number>): number {
  return Object.values(counts).reduce((a, b) => a + b, 0);
}

/** P(seat holds rank r | counts) — the multivariate hypergeometric marginal:
 *  one minus the chance none of the seat's `handCount` slots take an `r`
 *  copy. This is the per-card posterior the tracker family exposes. */
export function marginalHand(view: PublicView, seatId: string, rank: Rank): number {
  const counts = unaccounted(view);
  const seat = view.seats.find((s) => s.id === seatId);
  const h = seat && !seat.out ? seat.handCount : 0;
  const N = totalCounts(counts);
  const a = counts[rank] ?? 0;
  if (h <= 0 || N <= 0) return 0;
  // P(none of the h slots is an r copy) = C(N−a, h) / C(N, h), exact for
  // small decks via falling products.
  let none = 1;
  for (let i = 0; i < h; i++) none *= (N - a - i) / (N - i);
  return 1 - none;
}

/** P(seat's whole hand lies below `v`): all h slots take a copy of rank < v,
 *  drawn without replacement — the exact prefix hypergeometric. Used by the
 *  rule-core baseline for Baron/King targeting and by belief tests. */
export function marginalHandBelow(view: PublicView, seatId: string, v: Rank): number {
  const counts = unaccounted(view);
  const seat = view.seats.find((s) => s.id === seatId);
  const h = seat && !seat.out ? seat.handCount : 0;
  const N = totalCounts(counts);
  if (h <= 0) return 1;
  if (N <= 0) return 0;
  let below = 0;
  for (const [r, n] of Object.entries(counts)) if (Number(r) < v) below += n;
  if (below < h) return 0;
  let p = 1;
  for (let i = 0; i < h; i++) p *= (below - i) / (N - i);
  return p;
}

/** One complete hidden arrangement: every other seat's hand, the deck in
 *  draw order (top first), and the burn slot's card (null when claimed). */
export interface HiddenWorld {
  hands: Map<string, Rank[]>;
  deck: Rank[];
  burned: Rank | null;
}

/**
 * Sample a world from the exact posterior. Copies of a rank are
 * distinguishable (they are distinct cards in the deck), so each unaccounted
 * copy picks uniformly among the remaining empty hidden slots; the result is
 * the multivariate hypergeometric over the unaccounted multiset. Deck slots
 * are labeled top-first, so `world.deck` is already in draw order.
 * Deterministic under a seeded rng: the number of rng draws is exactly the
 * number of unaccounted copies, independent of the sampled arrangement.
 */
export function sampleWorld(view: PublicView, rng: () => number): HiddenWorld {
  const counts = unaccounted(view);
  type Slot = { kind: 'hand'; seat: string } | { kind: 'deck'; index: number } | { kind: 'burn' };
  const slots: Slot[] = [];
  for (const seat of view.seats) {
    if (seat.id === view.observerId || seat.out) continue;
    for (let i = 0; i < seat.handCount; i++) slots.push({ kind: 'hand', seat: seat.id });
  }
  for (let i = 0; i < view.deckCount; i++) slots.push({ kind: 'deck', index: i });
  if (view.burnedAlive) slots.push({ kind: 'burn' });

  const deck: (Rank | null)[] = new Array(view.deckCount).fill(null);
  let burned: Rank | null = null;
  const hands = new Map<string, Rank[]>();
  for (const seat of view.seats) {
    if (seat.out || seat.id === view.observerId) continue;
    hands.set(seat.id, []);
  }

  for (const [rankStr, n] of Object.entries(counts)) {
    const r = Number(rankStr) as Rank;
    for (let copy = 0; copy < n; copy++) {
      const idx = Math.floor(rng() * slots.length);
      const slot = slots.splice(idx, 1)[0]!;
      if (slot.kind === 'hand') hands.get(slot.seat)!.push(r);
      else if (slot.kind === 'deck') deck[slot.index] = r;
      else burned = r;
    }
  }
  return { hands, deck: deck as Rank[], burned };
}

/**
 * Enumerate every hidden world at its exact posterior weight, for `n`-seat
 * views (practically 2: the exact solver's world space). Weights are
 * proportional to the number of distinguishable assignments for each world
 * (copies of a rank are distinct cards), i.e. ∏ᵣ ∏ₛ 1/x! over the rank×slot
 * split — the multivariate hypergeometric, matching `sampleWorld`'s
 * distribution. Deck content is a multiset: positions are exchangeable, so
 * ordering matters nowhere an expectation is taken.
 */
export interface WeightedWorld {
  world: HiddenWorld;
  weight: number;
}

export function enumerateWorlds(view: PublicView): WeightedWorld[] {
  const counts = unaccounted(view);
  const rankKeys = (Object.keys(counts) as unknown as Rank[])
    .map(Number)
    .filter((r) => counts[r as Rank] > 0)
    .sort((a, b) => a - b) as Rank[];

  // Slot groups: one per other seat (their hand), then deck, then burn.
  const handSeats: string[] = [];
  const caps: number[] = [];
  for (const seat of view.seats) {
    if (seat.id === view.observerId || seat.out) continue;
    handSeats.push(seat.id);
    caps.push(seat.handCount);
  }
  caps.push(view.deckCount);
  if (view.burnedAlive) caps.push(1);
  const gCount = caps.length;

  const results: WeightedWorld[] = [];
  // assign[rankIdx][groupIdx] = copies of that rank in that slot group.
  const assign: number[][] = rankKeys.map(() => new Array(gCount).fill(0));

  const walkRank = (ri: number): void => {
    if (ri === rankKeys.length) {
      let weight = 1;
      for (const row of assign) for (const x of row) weight /= factorial(x);
      const hands = new Map<string, Rank[]>();
      for (let g = 0; g < handSeats.length; g++) {
        const h: Rank[] = [];
        rankKeys.forEach((r, i) => {
          for (let k = 0; k < assign[i]![g]!; k++) h.push(r);
        });
        hands.set(handSeats[g]!, h.sort((a, b) => a - b));
      }
      const deck: Rank[] = [];
      rankKeys.forEach((r, i) => {
        for (let k = 0; k < assign[i]![handSeats.length]!; k++) deck.push(r);
      });
      const burned: Rank | null = view.burnedAlive
        ? rankKeys.find((_, i) => assign[i]![gCount - 1]! > 0) ?? null
        : null;
      results.push({ world: { hands, deck, burned }, weight });
      return;
    }
    const r = rankKeys[ri]!;
    const total = counts[r];
    const walkGroup = (g: number, left: number): void => {
      if (g === gCount) {
        if (left === 0) walkRank(ri + 1);
        return;
      }
      const hi = Math.min(left, caps[g]!);
      for (let x = 0; x <= hi; x++) {
        assign[ri]![g] = x;
        caps[g]! -= x;
        walkGroup(g + 1, left - x);
        caps[g]! += x;
      }
      assign[ri]![g] = 0;
    };
    walkGroup(0, total);
  };

  walkRank(0);
  return results;
}

/** Factorial for small integers (only used in weights). */
function factorial(n: number): number {
  let f = 1;
  for (let i = 2; i <= n; i++) f *= i;
  return f;
}

/**
 * A hidden world fills the public skeleton of a state: the observer's own
 * hand and every public field are kept from `state`; the hidden fields
 * (other hands, the deck, the burned card) are replaced by the world. This
 * is the *only* place in core that pairs a public state with a hidden world
 * — the strong brain's search runs the rules engine on the result, and the
 * clairvoyant test-only mode substitutes the true world.
 */
export function determinizedState(state: GameState, observerId: string, world: HiddenWorld): GameState {
  const s = structuredClone(state);
  for (const p of s.players) {
    if (p.id === observerId) continue;
    p.hand = (world.hands.get(p.id) ?? []).map(cardOf);
  }
  s.deck = world.deck.map(cardOf);
  s.burned = world.burned === null ? null : cardOf(world.burned);
  return s;
}