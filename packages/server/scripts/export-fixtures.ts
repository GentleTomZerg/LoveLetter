/**
 * Protocol fixtures for the Godot client (love-letter-godot/02).
 *
 * Drives the *real* server with real WebSocket clients through deterministic
 * scripted scenarios and writes the packets each client received into
 * `packages/client-godot/tests/fixtures/`. The Godot test suite parses those
 * files with its hand-written packet classes; the TS drift test
 * (`test/fixtures.test.ts`) re-runs this capture and fails when the server's
 * wire output no longer matches the committed fixtures.
 *
 * Determinism: `Math.random` is replaced by a seeded LCG while a scenario
 * runs (the engine's shuffle and room codes draw from it), and volatile
 * identifiers (random playerIds, 4-letter room codes) are replaced by stable
 * aliases (`p0`, `p1`, ...; `AAAA`, `BBBB`, ...). Everything else — cards,
 * events, ids, text — is exactly what the server emitted.
 *
 * Run: npm run protocol:fixtures --workspace @love-letter/server
 */

import { once } from 'node:events';
import { mkdir, writeFile } from 'node:fs/promises';
import { fileURLToPath, pathToFileURL } from 'node:url';
import { join, resolve } from 'node:path';
import WebSocket from 'ws';
import { reduceView, CARD_INFO } from '@love-letter/core';
import type { Choice, ClientPacket, ServerPacket, ViewState } from '@love-letter/core';
import { createApp } from '../src/app.js';
import { en as EN_MESSAGES, zh as ZH_MESSAGES } from '../../client/src/i18n/messages.js';
import { CARD_TEXT } from '../../client/src/i18n/cards.js';

export const FIXTURE_DIR = fileURLToPath(new URL('../../client-godot/tests/fixtures/', import.meta.url));

export interface FixtureFile {
  fileName: string;
  /** Parsed fixture document (committed as pretty JSON). */
  data: {
    name: string;
    description: string;
    clients: Record<string, ServerPacket[]>;
    /** Expected final ViewState per client, folded by the TS reducer — the
     *  Godot fold-parity oracle. `null` when the client never got a snapshot. */
    views: Record<string, ViewState | null>;
    /** Present only on the messages fixtures: the TypeScript dictionary
     *  as the exact-string parity oracle for the Godot messages module. */
    messages?: Record<string, string>;
    /** Present only on the messages fixtures: localized card names (rank -> name),
     *  the Godot card-names oracle. */
    cards?: Record<string, Record<string, string>>;
  };
  /** Exact file contents; the TS drift test compares byte for byte. */
  serialized: string;
}

type HelloPacket = Extract<ServerPacket, { type: 'hello' }>;
type ErrorPacket = Extract<ServerPacket, { type: 'error' }>;
type RoomClosedPacket = Extract<ServerPacket, { type: 'roomClosed' }>;
type RoomListPacket = Extract<ServerPacket, { type: 'roomList' }>;

const sleep = (ms: number): Promise<void> => new Promise((r) => setTimeout(r, ms));

/** Small deterministic LCG used in place of Math.random during a capture. */
function seededRandom(seed: number): () => number {
  let state = seed >>> 0;
  return () => {
    state = (Math.imul(state, 1664525) + 1013904223) >>> 0;
    return state / 0x100000000;
  };
}

/** Replaces volatile identifiers with stable aliases, in first-seen order. */
class Normalizer {
  private players = new Map<string, string>();
  private rooms = new Map<string, string>();

  observe(packet: ServerPacket): void {
    switch (packet.type) {
      case 'hello':
        this.addPlayer(packet.playerId);
        this.addRoom(packet.roomCode);
        break;
      case 'snapshot':
        this.addRoom(packet.view.roomCode);
        for (const p of packet.view.players) this.addPlayer(p.id);
        for (const id of Object.keys(packet.view.roster)) this.addPlayer(id);
        for (const id of packet.away) this.addPlayer(id);
        break;
      case 'chat':
        this.addPlayer(packet.message.from);
        break;
      case 'chatLog':
        for (const m of packet.messages) this.addPlayer(m.from);
        break;
      case 'roomList':
        for (const room of packet.rooms) this.addRoom(room.code);
        break;
      case 'playerGone':
      case 'playerBack':
        this.addPlayer(packet.playerId);
        break;
      default:
        break;
    }
  }

  normalize<T>(value: T): T {
    return this.normalizeValue(value) as T;
  }

  private addPlayer(id: string): void {
    if (!this.players.has(id)) this.players.set(id, `p${this.players.size}`);
  }

  private addRoom(code: string): void {
    if (!this.rooms.has(code)) {
      const letter = String.fromCharCode(65 + (this.rooms.size % 26));
      this.rooms.set(code, letter.repeat(4));
    }
  }

  private normalizeValue(value: unknown): unknown {
    if (typeof value === 'string') {
      return this.players.get(value) ?? this.rooms.get(value) ?? value;
    }
    if (Array.isArray(value)) {
      return value.map((v) => this.normalizeValue(v));
    }
    if (value !== null && typeof value === 'object') {
      const out: Record<string, unknown> = {};
      for (const [k, v] of Object.entries(value)) {
        const key = this.players.get(k) ?? this.rooms.get(k) ?? k;
        out[key] = this.normalizeValue(v);
      }
      return out;
    }
    return value;
  }
}

/** Live fold state per capture client. */
interface FoldState {
  selfId: string | null;
  view: ViewState | null;
  lastEventId: number;
}

/** The web client's packet-ingestion rule, shared by the live capture client
 *  and the expected-view oracle: hello binds the seat; the first snapshot sets
 *  the base view; events fold only when newer than lastEventId. */
function foldPacket(state: FoldState, packet: ServerPacket): void {
  if (packet.type === 'hello') {
    state.selfId = packet.playerId;
  } else if (packet.type === 'snapshot' && state.view === null) {
    state.view = packet.view;
    state.lastEventId = packet.lastEventId;
  } else if (packet.type === 'event' && state.view !== null && state.selfId !== null && packet.id > state.lastEventId) {
    state.view = reduceView(state.view, packet.event, state.selfId);
    state.lastEventId = packet.id;
  }
}

/** One real WS client that captures every server packet it receives. */
class CaptureClient {
  readonly packets: ServerPacket[] = [];
  private foldState: FoldState = { selfId: null, view: null, lastEventId: -1 };
  private waiters: Array<{
    pred: (p: ServerPacket) => boolean;
    resolve: (p: ServerPacket) => void;
    timer: NodeJS.Timeout;
  }> = [];

  constructor(
    readonly ws: WebSocket,
    private readonly normalizer: Normalizer,
  ) {
    ws.on('message', (raw) => this.onPacket(JSON.parse(raw.toString()) as ServerPacket));
  }

  get selfId(): string | null {
    return this.foldState.selfId;
  }

  get view(): ViewState | null {
    return this.foldState.view;
  }

  get lastEventId(): number {
    return this.foldState.lastEventId;
  }

  private onPacket(packet: ServerPacket): void {
    this.packets.push(packet);
    this.normalizer.observe(packet);
    foldPacket(this.foldState, packet);
    for (const waiter of [...this.waiters]) {
      if (waiter.pred(packet)) {
        clearTimeout(waiter.timer);
        this.waiters = this.waiters.filter((w) => w !== waiter);
        waiter.resolve(packet);
      }
    }
  }

  send(packet: ClientPacket): void {
    this.ws.send(JSON.stringify(packet));
  }

  sendRaw(text: string): void {
    this.ws.send(text);
  }

  waitFor(pred: (p: ServerPacket) => boolean, timeoutMs = 5000): Promise<ServerPacket> {
    const hit = this.packets.find(pred);
    if (hit !== undefined) return Promise.resolve(hit);
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        this.waiters = this.waiters.filter((w) => w.resolve !== resolve);
        reject(new Error(`timeout waiting for packet (received ${this.packets.length} so far)`));
      }, timeoutMs);
      this.waiters.push({ pred, resolve, timer });
    });
  }

  async close(): Promise<void> {
    if (this.ws.readyState === WebSocket.CLOSED) return;
    const closed = once(this.ws, 'close');
    this.ws.close();
    await closed;
  }
}

async function connect(port: number, normalizer: Normalizer): Promise<CaptureClient> {
  const ws = new WebSocket(`ws://localhost:${port}/ws`);
  await once(ws, 'open');
  return new CaptureClient(ws, normalizer);
}

/** Wait until every client's packet count stays unchanged for a quiet beat. */
async function settle(clients: CaptureClient[], quietMs = 20): Promise<void> {
  let lastCounts = '';
  let quietSince = Date.now();
  const deadline = Date.now() + 5000;
  while (Date.now() < deadline) {
    const counts = clients.map((c) => c.packets.length).join(',');
    if (counts !== lastCounts) {
      lastCounts = counts;
      quietSince = Date.now();
    } else if (Date.now() - quietSince >= quietMs) {
      return;
    }
    await sleep(4);
  }
  throw new Error('clients did not settle');
}

async function waitForCount(
  client: CaptureClient,
  pred: (p: ServerPacket) => boolean,
  count: number,
  timeoutMs = 5000,
): Promise<void> {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    if (client.packets.filter(pred).length >= count) return;
    await sleep(5);
  }
  throw new Error(`timeout waiting for ${count} matching packets`);
}

/** Run one capture against a fresh server with a seeded random source. */
async function withServer<T>(seed: number, fn: (port: number) => Promise<T>): Promise<T> {
  const originalRandom = Math.random;
  Math.random = seededRandom(seed);
  const app = await createApp({ port: 0, staticRoot: null });
  try {
    return await fn(app.port);
  } finally {
    await app.close();
    Math.random = originalRandom;
  }
}

async function closeAll(clients: CaptureClient[]): Promise<void> {
  for (const c of clients) await c.close();
}

interface RoomHandles {
  clients: CaptureClient[];
  roomCode: string;
}

/** Create a room and fill it to capacity (the final join auto-starts). */
async function openRoom(
  port: number,
  normalizer: Normalizer,
  capacity: 2 | 3 | 4,
  names: string[],
): Promise<RoomHandles> {
  const first = await connect(port, normalizer);
  first.send({ type: 'createRoom', name: names[0]!, capacity });
  const hello = (await first.waitFor((p) => p.type === 'hello')) as HelloPacket;
  await first.waitFor((p) => p.type === 'snapshot');
  const clients = [first];
  for (let i = 1; i < capacity; i++) {
    const client = await connect(port, normalizer);
    client.send({ type: 'joinRoom', roomCode: hello.roomCode, name: names[i]! });
    await client.waitFor((p) => p.type === 'snapshot');
    clients.push(client);
    await settle(clients);
  }
  await settle(clients);
  return { clients, roomCode: hello.roomCode };
}

/**
 * Play deterministic legal moves (always `which: 0`, first target, first
 * named rank) until `stopWhen()` is true. Round ends are advanced with
 * `nextRound`; match ends stop the loop.
 */
async function playMoves(
  clients: CaptureClient[],
  stopWhen: () => boolean,
  maxSteps = 4000,
): Promise<void> {
  for (let step = 0; step < maxSteps; step++) {
    if (stopWhen()) return;
    let acted = false;
    for (const client of clients) {
      const v = client.view;
      if (v === null) continue;
      if (v.phase === 'roundEnded') {
        client.send({ type: 'nextRound' });
        await settle(clients);
        acted = true;
        break;
      }
      if (v.phase === 'matchEnded') {
        acted = true;
        break;
      }
      if (v.phase === 'round' && v.pendingChoice !== null && v.pendingChoice.playerId === client.selfId) {
        const pc = v.pendingChoice;
        const choice: Choice = pc.kind === 'guard'
          ? { kind: 'guard', targetPlayerId: pc.targets[0]!, namedRank: pc.namedOptions[0]! }
          : { kind: pc.kind, targetPlayerId: pc.targets[0]! };
        client.send({ type: 'choice', choice });
        await settle(clients);
        acted = true;
        break;
      }
      if (v.phase === 'round' && v.pendingChoice === null && v.currentTurn === client.selfId) {
        client.send({ type: 'playCard', which: 0 });
        await settle(clients);
        acted = true;
        break;
      }
    }
    if (!acted) await sleep(5);
  }
  if (!stopWhen()) throw new Error('playMoves exceeded max steps');
}

function eventTypesSeen(packets: ServerPacket[]): Set<string> {
  const types = new Set<string>();
  for (const p of packets) {
    if (p.type === 'event') types.add(p.event.type);
  }
  return types;
}

function normalizeClients(
  normalizer: Normalizer,
  clients: Record<string, CaptureClient>,
): Record<string, ServerPacket[]> {
  const out: Record<string, ServerPacket[]> = {};
  for (const [label, client] of Object.entries(clients)) {
    out[label] = client.packets.map((p) => normalizer.normalize(p));
  }
  return out;
}

function fixture(name: string, description: string, clients: Record<string, ServerPacket[]>): FixtureFile {
  const data = { name, description, clients, views: expectedViews(clients) };
  return { fileName: `${name}.json`, data, serialized: JSON.stringify(data, null, 2) + '\n' };
}

/** Fold each client's normalized packet stream with the TS reducer: the view
 *  the Godot client must reproduce. Mirrors the web client's ingestion rule
 *  (fresh snapshot sets the view; events fold only when id > lastEventId). */
function expectedViews(clients: Record<string, ServerPacket[]>): Record<string, ViewState | null> {
  const views: Record<string, ViewState | null> = {};
  for (const [label, packets] of Object.entries(clients)) {
    const state: FoldState = { selfId: null, view: null, lastEventId: -1 };
    for (const packet of packets) foldPacket(state, packet);
    views[label] = state.view;
  }
  return views;
}

// ---------------------------------------------------------------------------
// Scenarios
// ---------------------------------------------------------------------------

/** The TypeScript en message dictionary as a fixture — the Godot messages
 *  module must match these strings exactly (locale-keyed, en only in v1). */
function captureMessagesEn(): FixtureFile {
  const cardNames: Record<string, string> = {};
  for (const rank of [1, 2, 3, 4, 5, 6, 7, 8] as const) {
    cardNames[String(rank)] = CARD_INFO[rank].name;
  }
  const data = {
    name: 'messages-en',
    description: 'The TypeScript en locale dictionary and core card names — exact-string parity oracles for the Godot messages/cards modules.',
    clients: {},
    views: {},
    messages: { ...EN_MESSAGES } as Record<string, string>,
    cards: { en: cardNames },
  };
  return { fileName: 'messages-en.json', data, serialized: JSON.stringify(data, null, 2) + '\n' };
}

/** The TypeScript zh (Simplified Chinese) dictionary and zh card names as a
 *  fixture — exact-string parity oracle for the Godot messages/cards modules. */
function captureMessagesZh(): FixtureFile {
  const cardNames: Record<string, string> = {};
  for (const rank of [1, 2, 3, 4, 5, 6, 7, 8] as const) {
    cardNames[String(rank)] = CARD_TEXT.zh.name[rank];
  }
  const data = {
    name: 'messages-zh',
    description: 'The TypeScript zh locale dictionary and zh card names — exact-string parity oracles for the Godot messages/cards modules.',
    clients: {},
    views: {},
    messages: { ...ZH_MESSAGES } as Record<string, string>,
    cards: { zh: cardNames },
  };
  return { fileName: 'messages-zh.json', data, serialized: JSON.stringify(data, null, 2) + '\n' };
}

/** 2-seat room: hello, snapshot, full match event streams (private payloads
 *  per seat), chat; rematches if a needed private event did not surface. */
async function captureTwoPlayer(): Promise<FixtureFile> {
  return withServer(0x2b1e, async (port) => {
    const normalizer = new Normalizer();
    const { clients } = await openRoom(port, normalizer, 2, ['Alice', 'Bob']);
    const [alice] = clients;
    try {
      alice!.send({ type: 'chat', text: 'good luck' });
      await settle(clients);
      const wanted = ['cardDealt', 'cardDrawn', 'handPeeked', 'handTraded'];
      for (let match = 0; match < 5; match++) {
        await playMoves(clients, () => clients.some((c) => c.view?.phase === 'matchEnded'));
        const seen = eventTypesSeen(clients.flatMap((c) => c.packets));
        if (wanted.every((t) => seen.has(t))) break;
        if (match === 4) throw new Error(`2p fixture never saw: ${wanted.filter((t) => !seen.has(t)).join(', ')}`);
        alice!.send({ type: 'rematch' });
        await settle(clients);
      }
      await settle(clients);
      return fixture(
        'two-player-room',
        'Two-seat room: hello, private-hand snapshots, chat, and full-match event streams with per-seat private payloads (deal, draw, peek, trade).',
        normalizeClients(normalizer, { seat0: clients[0]!, seat1: clients[1]! }),
      );
    } finally {
      await closeAll(clients);
    }
  });
}

/** 3- and 4-seat rooms: snapshot + event stream through one complete round. */
async function captureMultiPlayer(capacity: 3 | 4): Promise<FixtureFile> {
  const names = capacity === 3 ? ['Alice', 'Bob', 'Carol'] : ['Alice', 'Bob', 'Carol', 'Dave'];
  return withServer(0x3000 + capacity, async (port) => {
    const normalizer = new Normalizer();
    const { clients } = await openRoom(port, normalizer, capacity, names);
    try {
      await playMoves(clients, () => clients.some((c) => c.view?.phase === 'roundEnded' || c.view?.phase === 'matchEnded'));
      await settle(clients);
      const clientsMap: Record<string, CaptureClient> = {};
      clients.forEach((c, i) => { clientsMap[`seat${i}`] = c; });
      return fixture(
        `${capacity === 3 ? 'three' : 'four'}-player-room`,
        `${capacity}-seat room: private-hand snapshots and one complete round of event streams for every seat.`,
        normalizeClients(normalizer, clientsMap),
      );
    } finally {
      await closeAll(clients);
    }
  });
}

/** The room directory pushes and request responses a Home browser receives. */
async function captureRoomDirectory(): Promise<FixtureFile> {
  return withServer(0xd1ec, async (port) => {
    const normalizer = new Normalizer();
    const browser = await connect(port, normalizer);
    const others: CaptureClient[] = [];
    try {
      browser.send({ type: 'roomList' });
      await waitForCount(browser, (p) => p.type === 'roomList', 1);
      await settle([browser]);

      const host = await connect(port, normalizer);
      others.push(host);
      host.send({ type: 'createRoom', name: 'Alice', capacity: 3 });
      const hello = (await host.waitFor((p) => p.type === 'hello')) as HelloPacket;
      await host.waitFor((p) => p.type === 'snapshot');
      await waitForCount(browser, (p) => p.type === 'roomList', 2);
      await settle([browser, host]);

      const joinGuest = async (name: string, expectedRoomLists: number): Promise<void> => {
        const guest = await connect(port, normalizer);
        others.push(guest);
        guest.send({ type: 'joinRoom', roomCode: hello.roomCode, name });
        await guest.waitFor((p) => p.type === 'snapshot');
        await waitForCount(browser, (p) => p.type === 'roomList', expectedRoomLists);
        await settle([browser, ...others]);
      };

      await joinGuest('Bob', 3);

      browser.send({ type: 'roomList' });
      await waitForCount(browser, (p) => p.type === 'roomList', 4);
      await settle([browser, ...others]);

      await joinGuest('Carol', 5);

      const lists = browser.packets.filter((p): p is RoomListPacket => p.type === 'roomList');
      const seated = lists.map((l) => l.rooms[0]?.seated ?? 0);
      if (seated.join(',') !== '0,1,2,2,0') {
        throw new Error(`unexpected room directory sequence: ${seated.join(',')}`);
      }

      return fixture(
        'room-directory',
        'A browsing Home socket: roomList request/response and pushes as an open room fills (create, join, re-request, auto-start removal).',
        normalizeClients(normalizer, { browser }),
      );
    } finally {
      await browser.close();
      await closeAll(others);
    }
  });
}

/** Drop, resume keeping the stale view, then fresh resume — replay + chatLog. */
async function captureReconnectResume(): Promise<FixtureFile> {
  return withServer(0x7e51, async (port) => {
    const normalizer = new Normalizer();
    const { clients } = await openRoom(port, normalizer, 2, ['Alice', 'Bob']);
    const [alice, bob] = clients as [CaptureClient, CaptureClient];
    let resumed: CaptureClient | null = null;
    let fresh: CaptureClient | null = null;
    let whileAway: CaptureClient | null = null;
    try {
      alice.send({ type: 'chat', text: 'before drop' });
      await settle(clients);
      // Play until Alice has finished a turn and the turn sits with Bob.
      await playMoves(
        clients,
        () => bob.view?.phase === 'round' && bob.view.pendingChoice === null && bob.view.currentTurn === bob.selfId,
      );

      await alice.close();
      await bob.waitFor((p) => p.type === 'playerGone');
      await settle([bob]);

      // Bob plays one turn while Alice is gone.
      await playMoves(
        [bob],
        () => bob.view?.pendingChoice === null && (bob.view?.phase !== 'round' || bob.view?.currentTurn !== bob.selfId),
      );
      await settle([bob]);

      const aliceId = alice.selfId!;
      const aliceLastEventId = alice.lastEventId;

      // Resume keeping the stale view: replay events after lastEventId + chatLog.
      resumed = await connect(port, normalizer);
      resumed.send({ type: 'resume', playerId: aliceId, lastEventId: aliceLastEventId });
      await resumed.waitFor((p) => p.type === 'chatLog');
      await settle([bob, resumed]);

      // Drop again, then resume with lastEventId -1 (fresh client path).
      await resumed.close();
      await waitForCount(bob, (p) => p.type === 'playerGone', 2);
      await settle([bob]);

      fresh = await connect(port, normalizer);
      fresh.send({ type: 'resume', playerId: aliceId, lastEventId: -1 });
      await fresh.waitFor((p) => p.type === 'chatLog');
      await settle([bob, fresh]);

      // Bob drops; a fresh resume of Alice receives a snapshot whose `away`
      // array lists Bob's seat (room-layer away state on the snapshot packet).
      await bob.close();
      await waitForCount(fresh, (p) => p.type === 'playerGone', 1);
      await settle([fresh]);
      whileAway = await connect(port, normalizer);
      whileAway.send({ type: 'resume', playerId: aliceId, lastEventId: -1 });
      await whileAway.waitFor((p) => p.type === 'chatLog');
      await settle([fresh, whileAway]);

      return fixture(
        'reconnect-resume',
        'Mid-round drop: playerGone, a keep-view resume (events after lastEventId + chatLog), a fresh resume (snapshot + full replay), and a snapshot listing an away seat.',
        normalizeClients(normalizer, {
          'alice-initial': alice,
          bob,
          'alice-resumed': resumed,
          'alice-resumed-fresh': fresh,
          'alice-resumed-bob-away': whileAway,
        }),
      );
    } finally {
      await closeAll([alice, bob]);
      if (resumed !== null) await resumed.close();
      if (fresh !== null) await fresh.close();
      if (whileAway !== null) await whileAway.close();
    }
  });
}

/** Error packets (with and without params) and the roomClosed teardown. */
async function captureErrorsAndClose(): Promise<FixtureFile> {
  return withServer(0xe220, async (port) => {
    const normalizer = new Normalizer();
    const errors = await connect(port, normalizer);
    const otherClients: CaptureClient[] = [];
    try {
      const expectError = async (client: CaptureClient, send: () => void, code: string): Promise<void> => {
        send();
        await client.waitFor((p) => p.type === 'error' && (p as ErrorPacket).code === code);
      };

      await expectError(errors, () => errors.send({ type: 'joinRoom', roomCode: 'ZZZZ', name: 'Lost' }), 'room_not_found');
      await expectError(errors, () => errors.sendRaw('not json'), 'invalid_json');
      await expectError(errors, () => errors.send({ type: 'playCard', which: 0 }), 'not_in_room');
      await expectError(errors, () => errors.sendRaw(JSON.stringify({ type: 'bogus' })), 'unknown_packet');
      await expectError(errors, () => errors.sendRaw(JSON.stringify({ type: 'resume', playerId: 123, lastEventId: 'x' })), 'invalid_resume_packet');
      await settle([errors]);

      // roomClosed: the other player deliberately leaves a 2-seat match.
      const { clients } = await openRoom(port, normalizer, 2, ['Alice', 'Bob']);
      const [alice, bob] = clients as [CaptureClient, CaptureClient];
      otherClients.push(alice, bob);
      await expectError(bob, () => bob.send({ type: 'chat', text: '   ' }), 'empty_chat');
      await settle(clients);

      alice.send({ type: 'leave' });
      await bob.waitFor((p) => p.type === 'roomClosed');
      const closed = bob.packets.find((p): p is RoomClosedPacket => p.type === 'roomClosed')!;
      if (closed.code !== 'player_left') throw new Error(`unexpected roomClosed code ${closed.code}`);
      await settle([bob]);

      return fixture(
        'errors-and-close',
        'Wire error codes (room_not_found, invalid_json, not_in_room, unknown_packet with params, invalid_resume_packet, empty_chat) and a 2-seat player_left roomClosed notice.',
        normalizeClients(normalizer, { errors, bob }),
      );
    } finally {
      await errors.close();
      await closeAll(otherClients);
    }
  });
}

/** Build and normalize every committed fixture (no disk writes). */
export async function buildFixtures(): Promise<FixtureFile[]> {
  return [
    captureMessagesEn(),
    captureMessagesZh(),
    await captureTwoPlayer(),
    await captureMultiPlayer(3),
    await captureMultiPlayer(4),
    await captureRoomDirectory(),
    await captureReconnectResume(),
    await captureErrorsAndClose(),
  ];
}

async function main(): Promise<void> {
  const fixtures = await buildFixtures();
  await mkdir(FIXTURE_DIR, { recursive: true });
  for (const f of fixtures) {
    await writeFile(join(FIXTURE_DIR, f.fileName), f.serialized, 'utf8');
    const packetCount = Object.values(f.data.clients).reduce((n, list) => n + list.length, 0);
    const messageCount = f.data.messages ? `, ${Object.keys(f.data.messages).length} messages` : '';
    console.log(`wrote ${f.fileName} (${packetCount} packets${messageCount})`);
  }
}

const isMain = process.argv[1] !== undefined && pathToFileURL(resolve(process.argv[1])).href === import.meta.url;
if (isMain) {
  main().catch((err) => {
    console.error(err);
    process.exitCode = 1;
  });
}
