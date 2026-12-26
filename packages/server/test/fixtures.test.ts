import { describe, expect, it } from 'vitest';
import { readFile, readdir } from 'node:fs/promises';
import { join } from 'node:path';
import type { Event, ServerPacket } from '@love-letter/core';
import { buildFixtures, FIXTURE_DIR } from '../scripts/export-fixtures.js';
import { en, zh } from '../../client/src/i18n/messages.js';
import { CARD_TEXT } from '../../client/src/i18n/cards.js';

type CardEvent = Extract<Event, { type: 'cardDealt' | 'cardDrawn' | 'handPeeked' }>;

const SERVER_PACKET_TYPES = [
  'hello', 'snapshot', 'event', 'chat', 'chatLog',
  'roomList', 'playerGone', 'playerBack', 'roomClosed', 'error',
];

describe('protocol fixtures (Godot client contract)', () => {
  it('match what the real server emits today', async () => {
    const fresh = await buildFixtures();
    expect(fresh.map((f) => f.fileName).sort()).toEqual([
      'errors-and-close.json',
      'four-player-room.json',
      'messages-en.json',
      'messages-zh.json',
      'reconnect-resume.json',
      'room-directory.json',
      'three-player-room.json',
      'two-player-room.json',
    ]);
    for (const fixture of fresh) {
      const committed = await readFile(join(FIXTURE_DIR, fixture.fileName), 'utf8');
      expect(committed, `${fixture.fileName} drifted — regenerate with npm run protocol:fixtures`).toBe(fixture.serialized);
    }
  }, 60_000);

  it('carries the en message dictionary verbatim from messages.ts', async () => {
    const data = JSON.parse(await readFile(join(FIXTURE_DIR, 'messages-en.json'), 'utf8')) as {
      messages: Record<string, string>;
    };
    expect(data.messages).toEqual(en);
  });

  it('carries the zh message dictionary and card names verbatim from messages.ts / cards.ts', async () => {
    const data = JSON.parse(await readFile(join(FIXTURE_DIR, 'messages-zh.json'), 'utf8')) as {
      messages: Record<string, string>;
      cards: Record<string, Record<string, string>>;
    };
    expect(data.messages).toEqual(zh);
    expect(data.cards.zh).toEqual(CARD_TEXT.zh.name);
  });

  it('cover every server packet type, private payloads, and normalized ids', async () => {
    const files = (await readdir(FIXTURE_DIR)).filter((f) => f.endsWith('.json')).sort();
    expect(files).toEqual([
      'errors-and-close.json',
      'four-player-room.json',
      'messages-en.json',
      'messages-zh.json',
      'reconnect-resume.json',
      'room-directory.json',
      'three-player-room.json',
      'two-player-room.json',
    ]);

    const packets: ServerPacket[] = [];
    for (const file of files) {
      const text = await readFile(join(FIXTURE_DIR, file), 'utf8');
      // Volatile ids are normalized (no UUIDs in committed fixtures).
      expect(text, file).not.toMatch(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/);
      const data = JSON.parse(text) as { clients: Record<string, ServerPacket[]> };
      for (const list of Object.values(data.clients)) packets.push(...list);
    }

    const packetTypes = new Set(packets.map((p) => p.type));
    for (const type of SERVER_PACKET_TYPES) {
      expect(packetTypes.has(type as ServerPacket['type']), `missing packet type ${type}`).toBe(true);
    }

    const events = packets.filter((p): p is Extract<ServerPacket, { type: 'event' }> => p.type === 'event')
      .map((p) => p.event);
    const cardEvents = events.filter(
      (e): e is CardEvent => e.type === 'cardDealt' || e.type === 'cardDrawn' || e.type === 'handPeeked',
    );
    for (const type of ['cardDealt', 'cardDrawn', 'handPeeked'] as const) {
      const matching = cardEvents.filter((e) => e.type === type);
      expect(matching.some((e) => e.card !== null), `${type} owner payload missing`).toBe(true);
      expect(matching.some((e) => e.card === null), `${type} private payload not nulled for others`).toBe(true);
    }
    const trades = events.filter((e) => e.type === 'handTraded');
    expect(trades.some((e) => e.cards !== null), 'handTraded owner payload missing').toBe(true);
    expect(trades.some((e) => e.cards === null), 'handTraded private payload not nulled for others').toBe(true);
  });
});
