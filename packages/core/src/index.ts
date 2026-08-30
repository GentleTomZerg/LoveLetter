/**
 * @love-letter/core — the pure rules engine.
 *
 * Zero dependencies, deterministic, no I/O. All game rules live here so they
 * can be unit-tested exhaustively without a server or browser.
 */

export * from './types.js';
export * from './cards.js';
export { shuffle } from './random.js';
export { apply, defaultTokenTarget, type ApplyResult } from './engine.js';
export { robotIntent, randomIntent, type BotKind } from './bot.js';
export {
  strongIntent,
  coreIntent,
  type StrongOptions,
} from './strong.js';
export {
  publicView,
  unaccounted,
  hiddenSlotCount,
  marginalHand,
  marginalHandBelow,
  sampleWorld,
  enumerateWorlds,
  determinizedState,
  type PublicView,
  type SeatPublic,
  type HiddenWorld,
  type WeightedWorld,
} from './belief.js';
export {
  buildView,
  reduceView,
  type ViewState,
  type PlayerView,
  type LogEntry,
  type LogKind,
  type LogParams,
} from './view.js';
export type { ClientPacket, ServerPacket, ChatMessage, RoomSummary, WireParams } from './protocol.js';
