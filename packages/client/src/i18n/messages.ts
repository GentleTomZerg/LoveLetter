/**
 * @love-letter/client — locale dictionaries (ADR-0004).
 *
 * One typed dictionary per language; `zh` is type-checked against the `en`
 * key set so a missing translation is a compile error. Ticket 17 fills the
 * real Simplified Chinese — for now `zh` renders English (plumbing only).
 */

export type Locale = 'en' | 'zh';

export const en = {
  // --- common ---
  'common.you': 'You',
  'common.yourself': 'yourself',
  'common.listAnd': ' and ',
  'common.listComma': ', ',
  'common.leaveConfirm': 'Leave the game? Your seat will be freed immediately.',

  // --- App ---
  'app.connecting': 'Connecting…',
  'app.connectionLost': 'Connection lost — refresh to resume your seat. Your room is held for a minute after the drop.',
  'app.backHome': 'Back to Home',

  // --- Theme (the redesign's dual themes: Parchment light / Night court dark) ---
  'theme.light': 'Switch to light theme',
  'theme.dark': 'Switch to dark theme',

  // --- Home ---
  'home.tagline': 'A game of risk, deduction, and luck for 2–4 players.',
  'home.yourName': 'Your name',
  'home.namePlaceholder': 'e.g. Alice',
  // Ticket 41: two-card entry — the name is shared, the actions are split.
  'home.startCard': 'Start a table',
  'home.joinCard': 'Join a table',
  'home.haveCode': 'I have a code?',
  'home.hideCode': 'Hide code',
  'home.openTables': 'Open tables',
  'home.noOpenRooms': 'No open tables — start one!',
  'home.players': 'Players',
  'home.createRoom': 'Create room',
  'home.roomCode': 'Room code',
  'home.joinRoom': 'Join room',

  // --- Lobby (ticket 41: a shareable waiting room) ---
  'lobby.room': 'Room {code}',
  'lobby.tagline': 'Share this code with your friends — the match starts automatically when all seats are full.',
  'lobby.you': 'you',
  'lobby.reconnecting': 'reconnecting…',
  'lobby.waiting': 'Waiting…',
  'lobby.statusWaiting': '{seated}/{capacity} players seated — waiting for the rest…',
  'lobby.statusStarting': '{seated}/{capacity} players seated — starting!',
  'lobby.leaveGame': 'Leave game',
  'lobby.startRobots': 'Start with robots',
  'lobby.copyCode': 'Copy code',
  'lobby.copyInvite': 'Copy invite link',
  'lobby.copied': 'Copied!',

  // --- Game header ---
  'game.room': 'Room {code}',
  'game.round': 'Round {number}',
  'game.deck': 'Deck: {count}',
  'game.leaveGame': 'Leave game',
  'game.turnBanner': "It's your turn — play a card.",
  'game.playChip': 'Play',
  'game.emptyHand': 'Your hand is empty.',
  // Ticket 33: the 2-player face-up removals moved from a text line to real
  // card thumbs on the center table — this is now a caption, not a list.
  'game.faceUp': 'Removed face-up',
  'game.burned': 'face-down removed card — unknown to all',
  'game.roundWonTail': 'won the round.',
  'game.startNextRound': 'Start next round',
  'game.matchWon': '{name} won the match!',
  'game.matchRematch': 'First to {count} tokens — rematch with the same seats?',
  'game.rematch': 'Rematch',
  'game.protected': 'You are protected by the Handmaid',
  'game.logEmpty': 'No events yet.',
  // Ticket 33: the merged top bar + overlays.
  'game.manual': 'Manual',
  'game.logTitle': 'Game log',
  'game.rotateTitle': 'Rotate your phone',
  'game.rotateHint': 'The game locks to portrait orientation.',

  // --- Rules manual (ticket 34): one popup, three sections ---
  'manual.title': 'Rules manual',
  'manual.quickRules': 'Quick rules',
  'manual.cards': 'The eight cards',
  'manual.rulings': 'Adopted rulings',
  // Quick rules (concise — a manual, not a rulebook).
  'manual.rule.setup': 'Setup: 16 cards, 1 removed face-down; with 2 players, 3 more are removed face-up.',
  'manual.rule.turn': 'On your turn: draw one card, then play one of your two cards face-up.',
  'manual.rule.countess': 'The Countess must be discarded immediately whenever you hold the King or the Prince.',
  'manual.rule.protected': "The Handmaid makes you immune to other players' cards until the start of your next turn.",
  'manual.rule.roundEnd': 'A round ends when only one player is left, or when the deck empties (highest hand wins).',
  'manual.rule.tokens': 'Tokens to win: 7 for 2 players, 5 for 3, 4 for 4 — the first to the target wins the match.',
  'manual.rule.burned': 'The face-down removed card is unknown to all players.',
  // The four adopted rulings (Q17, ADR-0001) — they change how you must play
  // but appear on no card face.
  'manual.ruling.selfGuard': 'The Guard cannot name itself — you always target another player.',
  'manual.ruling.tie': 'A full tie at round end awards a token to every tied player.',
  'manual.ruling.countessTrade': 'The Countess must be discarded immediately after a King trade.',
  'manual.ruling.princeBurned': "With 2 players, the Prince's empty-deck draw takes the face-down burned card.",

  // --- Table panel ---
  'table.title': 'Table',
  'table.robot': 'robot',
  'table.youSuffix': ' (you)',
  'table.tokensTitle': 'hearts (tokens) won',
  'table.turn': 'turn',
  'table.protected': 'protected',
  'table.out': 'out',
  'table.reconnecting': 'reconnecting…',
  'table.discards': 'Discarded: {count}',
  'table.hand': 'hand',
  'table.handTitle': 'Hand: {count}',

  // --- Choice prompts ---
  'choice.priest': 'Your Priest: whose hand do you want to see?',
  'choice.baron': 'Your Baron: who do you challenge?',
  'choice.prince': 'Your Prince: who discards and draws?',
  'choice.king': 'Your King: who do you trade hands with?',
  'choice.guard': 'Your Guard: who do you accuse, and of holding what?',
  'choice.guardRank': 'Your Guard: which card do they hold?',
  'choice.choosing': '{name} is choosing…',
  'choice.someone': 'Someone',

  // --- Chat ---
  'chat.title': 'Chat',
  'chat.close': 'Close',
  'chat.empty': 'No messages yet.',
  'chat.placeholder': 'Say something…',
  'chat.inputLabel': 'Message',
  'chat.send': 'Send',

  // --- Log (ADR-0003: structured entries formatted here) ---
  'log.play': '{name} played {card}',
  'log.fizzle': "{name}'s {card} had no legal target",
  'log.choice.self': 'You must choose a target and a card',
  'log.choice.other': '{name} is choosing…',
  'log.guard': '{name} guessed {target} has {card}',
  'log.baron': '{name} compared hands with {target}',
  // Resolution completions (ticket 26): the two outcomes that used to end
  // silent now write their own line. `.self` avoids the possessive on "You".
  'log.miss': "{name}'s {played} missed — {target} didn't have the {card}",
  'log.miss.self': "Your {played} missed — {target} didn't have the {card}",
  'log.tie': "{name}'s {played} tied {target}",
  'log.tie.self': "Your {played} tied {target}",
  'log.prince': '{name} targeted {target} with the Prince',
  'log.king': '{name} traded hands with {target}',
  // Ticket 38: the draw is a log entry — "Bob drew a card"; the drawer's
  // own stream carries the card (privacy, same as peek), so their line names
  // it. No article, per the log-line convention.
  'log.draw': '{name} drew a card',
  'log.draw.self': 'You drew {card}',
  'log.peek.self': "You looked at {target}'s hand",
  'log.peek.selfCard': "You looked at {target}'s hand: {card}",
  'log.peek.other': "{name} looked at {target}'s hand",
  'log.discard.countess': '{name} discarded the Countess (forced)',
  'log.discard.prince': '{name} discarded {card} (Prince)',
  'log.reveal': '{name} revealed {card}',
  'log.eliminate.out': '{name} is out',
  'log.eliminate.fold': '{name} folded (disconnected)',
  'log.round.last': '{names} won the round (last player standing)',
  'log.round.hand': '{names} won the round (highest hand)',
  'log.match': '{name} won the match!',
  'log.join': '{name} joined',
  'log.leave': '{name} left the game',
  'log.info.roomCreated': 'Room {roomCode} created',
  'log.info.roundStarted': 'Round {roundNumber} begins',
  'log.info.rematchStarted': 'Rematch — a new match begins',
  'log.info.choiceAbandoned': "{name} left — their choice was abandoned",
  'log.info.playerGone': '{name} disconnected — seat held',
  'log.info.playerBack': '{name} reconnected',

  // --- Scene verdicts (ticket 23, ADR-0007: scenes are functional
  // presentation — the animation is the storyteller) ---
  // The `.self` forms cover the viewer as actor/target (“You are protected”
  // vs “Alice is protected”, “Your Guard had no target” vs “Alice's…").
  'scene.guard.accuses': '{actor} accuses {target} of the {card}?',
  'scene.guard.accuses.self': 'You accuse {target} of the {card}?',
  'scene.guard.hit': 'Hit! {target} had the {card}',
  'scene.guard.miss': 'No — {target} didn\'t have the {card}',
  'scene.baron.vs.self': "Your {cardA} vs {target}'s {cardB}",
  'scene.baron.vs.other': "{target}'s {cardB} was lower than {actor}'s",
  'scene.baron.backfire': "{actor}'s {card} backfires",
  'scene.baron.backfire.self': 'Your {card} backfires',
  'scene.baron.tie': '{actor} tied with {target}',
  'scene.baron.tie.self': 'You tied with {target}',
  'scene.king.swapped': 'Hands swapped',
  'scene.peek.self': "You saw {target}'s {card}",
  'scene.peek.other': '{actor} peeked at {target}',
  'scene.handmaid': '{actor} is protected',
  'scene.handmaid.self': 'You are protected',
  'scene.prince': '{target} discards the {card}',
  'scene.prince.self': 'You discard the {card}',
  'scene.countess': '{actor} discards the {card}',
  'scene.countess.forced': '{actor} discards the {card} (forced)',
  'scene.princess': '{actor} is out',
  'scene.princess.self': 'You are out',
  'scene.fizzle': "{actor}'s {card} had no target",
  'scene.fizzle.self': 'Your {card} had no target',

  // --- Errors and room teardown (ADR-0005: codes over the wire) ---
  'error.unknown': 'Something went wrong.',
  // protocol errors (server app.ts)
  'error.invalid_json': 'invalid JSON',
  'error.unknown_packet': 'unknown packet type: {type}',
  'error.already_in_room': 'you are already in a room',
  'error.room_not_found': 'room not found',
  'error.not_in_room': 'you are not in a room',
  'error.invalid_packet': 'invalid packet',
  'error.cannot_leave_room': 'you cannot leave this room',
  'error.invalid_resume_packet': 'invalid resume packet',
  'error.no_seat_found': 'no seat found for this player',
  'error.empty_chat': 'empty chat message',
  // engine errors (packages/core/src/engine.ts)
  'error.room_missing': 'room does not exist',
  'error.room_already_exists': 'a room already exists',
  'error.invalid_room_code': 'invalid room code',
  'error.invalid_capacity': 'capacity must be 2–4 players',
  'error.invalid_player_name': 'invalid player name',
  'error.room_already_started': 'room has already started',
  'error.room_full': 'room is full',
  'error.not_in_round': 'not in a round',
  'error.pending_choice_open': 'a pending choice must be resolved first',
  'error.not_your_turn': 'not your turn',
  'error.out_of_round': 'you are out of the round',
  'error.invalid_hand_index': 'invalid hand index',
  'error.no_card_at_index': 'no card at that hand index',
  'error.countess_forced': 'the Countess must be discarded when you hold the King or Prince',
  'error.no_pending_choice': 'no pending choice',
  'error.not_your_choice': 'not your choice to make',
  'error.choice_mismatch': 'choice does not match the pending choice',
  'error.illegal_target': 'illegal target',
  'error.illegal_named_card': 'illegal named card',
  'error.no_round_to_start': 'no round is waiting to start',
  'error.match_not_over': 'the match is not over',
  'error.no_round_in_progress': 'no round in progress',
  'error.fold_turn_owner_only': 'only the turn owner may be folded',
  'error.player_not_in_round': 'player is not in the round',
  'error.fold_last_player': 'the last player in the round cannot fold',
  'error.player_not_in_room': 'player is not in this room',
  'error.room_needs_two': 'the room cannot continue with one player',
  // roomClosed codes
  'error.roomClosed.player_left': '{name} left the game — match over',
  'error.roomClosed.no_show': "{name} didn't return — the match is over",
} as const;

export type MessageKey = keyof typeof en;

/**
 * Simplified Chinese (zh-Hans), one `zh` key (ADR-0004, ticket 17).
 * Card names follow the official Chinese edition: 守卫/祭司/男爵/侍女/
 * 王子/国王/伯爵夫人/公主.
 */
export const zh: Record<MessageKey, string> = {
  // --- common ---
  'common.you': '你',
  'common.yourself': '自己',
  'common.listAnd': ' 和 ',
  'common.listComma': '、',
  'common.leaveConfirm': '确定要离开游戏吗？你的座位将立即释放。',

  // --- App ---
  'app.connecting': '连接中…',
  'app.connectionLost': '连接已断开——刷新页面以恢复你的座位。掉线后房间会保留一分钟。',
  'app.backHome': '返回首页',

  // --- Theme (浅色「羊皮纸」/ 深色「夜间宫廷」) ---
  'theme.light': '切换到浅色主题',
  'theme.dark': '切换到深色主题',

  // --- Home ---
  'home.tagline': '适合 2–4 人的风险、推理与运气游戏。',
  'home.yourName': '你的名字',
  'home.namePlaceholder': '例如：小明',
  // Ticket 41: 双卡片入口——名字共享，操作分开。
  'home.startCard': '创建牌桌',
  'home.joinCard': '加入牌桌',
  'home.haveCode': '我有房间代码？',
  'home.hideCode': '收起代码',
  'home.openTables': '开放牌桌',
  'home.noOpenRooms': '暂无开放牌桌——创建一个吧！',
  'home.players': '玩家人数',
  'home.createRoom': '创建房间',
  'home.roomCode': '房间代码',
  'home.joinRoom': '加入房间',

  // --- Lobby (ticket 41: 可分享的等候室) ---
  'lobby.room': '房间 {code}',
  'lobby.tagline': '与好友分享此代码——座位满员后自动开始对局。',
  'lobby.you': '你',
  'lobby.reconnecting': '重新连接中…',
  'lobby.waiting': '等待中…',
  'lobby.statusWaiting': '已就座 {seated}/{capacity} 人——等待其余玩家…',
  'lobby.statusStarting': '已就座 {seated}/{capacity} 人——开始！',
  'lobby.leaveGame': '离开游戏',
  'lobby.startRobots': '与机器人开局',
  'lobby.copyCode': '复制代码',
  'lobby.copyInvite': '复制邀请链接',
  'lobby.copied': '已复制！',

  // --- Game header ---
  'game.room': '房间 {code}',
  'game.round': '第 {number} 轮',
  'game.deck': '牌库：{count}',
  'game.leaveGame': '离开游戏',
  'game.turnBanner': '轮到你了——打出一张牌。',
  'game.playChip': '打出',
  'game.emptyHand': '你的手牌为空。',
  'game.faceUp': '移除的明牌',
  'game.burned': '移除的暗牌——所有人都不知道',
  'game.roundWonTail': '赢得了这一轮。',
  'game.startNextRound': '开始下一轮',
  'game.matchWon': '{name} 赢得了比赛！',
  'game.matchRematch': '先到 {count} 枚徽记者胜——用相同座位再来一局？',
  'game.rematch': '再来一局',
  'game.protected': '你受到侍女的保护',
  'game.logEmpty': '还没有事件。',
  'game.manual': '手册',
  'game.logTitle': '对局记录',
  'game.rotateTitle': '请旋转手机',
  'game.rotateHint': '游戏仅支持竖屏显示。',

  // --- Rules manual (ticket 34) ---
  'manual.title': '玩法手册',
  'manual.quickRules': '快速规则',
  'manual.cards': '八张卡牌',
  'manual.rulings': '采用裁定',
  'manual.rule.setup': '开局：16 张牌，移除 1 张暗牌；2 人局再移除 3 张明牌。',
  'manual.rule.turn': '回合：先抽一张牌，再从两张手牌中明置打出一张。',
  'manual.rule.countess': '只要手中同时有国王或王子，就必须立即弃掉伯爵夫人。',
  'manual.rule.protected': '侍女使你在下个回合开始前不受其他玩家卡牌的影响。',
  'manual.rule.roundEnd': '一局结束：只剩一人存活，或牌库耗尽（手牌点数最高者获胜）。',
  'manual.rule.tokens': '获胜徽记：2 人 7 枚、3 人 5 枚、4 人 4 枚——先达到目标者赢得比赛。',
  'manual.rule.burned': '移除的暗牌对所有人都保密。',
  'manual.ruling.selfGuard': '守卫不能选择自己——只能指向其他玩家。',
  'manual.ruling.tie': '一局结束时完全平局，则所有并列玩家各得一枚徽记。',
  'manual.ruling.countessTrade': '国王交换手牌后，伯爵夫人必须立即弃掉。',
  'manual.ruling.princeBurned': '2 人局中，王子在牌库耗尽时抽取暗置的移除牌。',

  // --- Table panel ---
  'table.title': '牌桌',
  'table.robot': '机器人',
  'table.youSuffix': '（你）',
  'table.tokensTitle': '赢得的徽记（爱心）',
  'table.turn': '回合',
  'table.protected': '受保护',
  'table.out': '出局',
  'table.reconnecting': '重新连接中…',
  'table.discards': '弃牌：{count}',
  'table.hand': '手牌',
  'table.handTitle': '手牌：{count}',

  // --- Choice prompts ---
  'choice.priest': '你的祭司：你想查看谁的手牌？',
  'choice.baron': '你的男爵：你要与谁较量？',
  'choice.prince': '你的王子：谁弃牌并抽新牌？',
  'choice.king': '你的国王：你要与谁交换手牌？',
  'choice.guard': '你的守卫：你指控谁，指控其持有哪张牌？',
  'choice.guardRank': '你的守卫：猜他们拿着哪张牌？',
  'choice.choosing': '{name} 正在选择…',
  'choice.someone': '某人',

  // --- Chat ---
  'chat.title': '聊天',
  'chat.close': '关闭',
  'chat.empty': '暂无消息。',
  'chat.placeholder': '说点什么…',
  'chat.inputLabel': '消息',
  'chat.send': '发送',

  // --- Log ---
  'log.play': '{name} 打出了 {card}',
  'log.fizzle': '{name} 的 {card} 没有合法目标',
  'log.choice.self': '你必须选择一名目标玩家和一张卡牌',
  'log.choice.other': '{name} 正在选择…',
  'log.guard': '{name} 猜测 {target} 持有 {card}',
  'log.baron': '{name} 与 {target} 比较了手牌',
  'log.miss': '{name} 的 {played} 猜错了——{target} 没有 {card}',
  'log.miss.self': '你的 {played} 猜错了——{target} 没有 {card}',
  'log.tie': '{name} 的 {played} 与 {target} 打平',
  'log.tie.self': '你的 {played} 与 {target} 打平',
  'log.prince': '{name} 对 {target} 使用了王子',
  'log.king': '{name} 与 {target} 交换了手牌',
  // 抽牌条目："B 抽了一张牌"；只有抽牌者自己的消息流能看见牌名。
  'log.draw': '{name} 抽了一张牌',
  'log.draw.self': '你抽到了{card}',
  'log.peek.self': '你查看了 {target} 的手牌',
  'log.peek.selfCard': '你查看了 {target} 的手牌：{card}',
  'log.peek.other': '{name} 查看了 {target} 的手牌',
  'log.discard.countess': '{name} 弃掉了伯爵夫人（强制）',
  'log.discard.prince': '{name} 弃掉了 {card}（王子）',
  'log.reveal': '{name} 亮出了 {card}',
  'log.eliminate.out': '{name} 出局',
  'log.eliminate.fold': '{name} 掉线，已出局',
  'log.round.last': '{names} 赢得了这一轮（最后存活）',
  'log.round.hand': '{names} 赢得了这一轮（手牌最大）',
  'log.match': '{name} 赢得了比赛！',
  'log.join': '{name} 加入了',
  'log.leave': '{name} 离开了游戏',
  'log.info.roomCreated': '房间 {roomCode} 已创建',
  'log.info.roundStarted': '第 {roundNumber} 轮开始',
  'log.info.rematchStarted': '重新比赛——新的一场对局开始',
  'log.info.choiceAbandoned': '{name} 离开了——其选择被放弃',
  'log.info.playerGone': '{name} 掉线——座位保留',
  'log.info.playerBack': '{name} 重新连接',

  // --- Scene verdicts (ticket 23, ADR-0007) ---
  // 中文无系动词与所有格，`.self` 与基础键共用同一个模板。
  'scene.guard.accuses': '{actor} 指控 {target} 持有{card}？',
  'scene.guard.accuses.self': '你指控 {target} 持有{card}？',
  'scene.guard.hit': '命中！{target} 持有{card}',
  'scene.guard.miss': '没有——{target} 没有{card}',
  'scene.baron.vs.self': '你的{cardA} 对 {target} 的{cardB}',
  'scene.baron.vs.other': '{target} 的{cardB} 比 {actor} 的低',
  'scene.baron.backfire': '{actor} 的{card} 适得其反',
  'scene.baron.backfire.self': '你的{card} 适得其反',
  'scene.baron.tie': '{actor} 与 {target} 打平',
  'scene.baron.tie.self': '你与 {target} 打平',
  'scene.king.swapped': '手牌已交换',
  'scene.peek.self': '你看到了 {target} 的{card}',
  'scene.peek.other': '{actor} 查看了 {target} 的手牌',
  'scene.handmaid': '{actor} 受到保护',
  'scene.handmaid.self': '你受到保护',
  'scene.prince': '{target} 弃掉了{card}',
  'scene.prince.self': '你弃掉了{card}',
  'scene.countess': '{actor} 弃掉了{card}',
  'scene.countess.forced': '{actor} 弃掉了{card}（强制）',
  'scene.princess': '{actor} 出局',
  'scene.princess.self': '你出局',
  'scene.fizzle': '{actor} 的{card} 没有合法目标',
  'scene.fizzle.self': '你的{card} 没有合法目标',

  // --- Errors and room teardown ---
  'error.unknown': '出了点问题。',
  'error.invalid_json': '无法解析请求。',
  'error.unknown_packet': '未知的请求类型：{type}',
  'error.already_in_room': '你已在房间中。',
  'error.room_not_found': '找不到房间。',
  'error.not_in_room': '你不在房间中。',
  'error.invalid_packet': '无效请求。',
  'error.cannot_leave_room': '你无法离开此房间。',
  'error.invalid_resume_packet': '无效的恢复请求。',
  'error.no_seat_found': '找不到该玩家的座位。',
  'error.empty_chat': '消息不能为空。',
  'error.room_missing': '房间不存在。',
  'error.room_already_exists': '房间已存在。',
  'error.invalid_room_code': '无效的房间代码。',
  'error.invalid_capacity': '人数必须为 2–4 人。',
  'error.invalid_player_name': '无效的玩家名。',
  'error.room_already_started': '房间已开始对局。',
  'error.room_full': '房间已满。',
  'error.not_in_round': '当前不在回合中。',
  'error.pending_choice_open': '请先完成待定的选择。',
  'error.not_your_turn': '还没轮到你。',
  'error.out_of_round': '你已出局。',
  'error.invalid_hand_index': '无效的手牌位置。',
  'error.no_card_at_index': '该位置没有牌。',
  'error.countess_forced': '持有国王或王子时必须弃掉伯爵夫人。',
  'error.no_pending_choice': '没有待定的选择。',
  'error.not_your_choice': '这不是你要做的选择。',
  'error.choice_mismatch': '选择与待定选择不匹配。',
  'error.illegal_target': '非法目标。',
  'error.illegal_named_card': '非法指定的卡牌。',
  'error.no_round_to_start': '没有待开始的回合。',
  'error.match_not_over': '比赛尚未结束。',
  'error.no_round_in_progress': '当前没有进行中的回合。',
  'error.fold_turn_owner_only': '只有当前回合玩家可以被弃牌处理。',
  'error.player_not_in_round': '该玩家不在本回合中。',
  'error.fold_last_player': '回合中最后一名玩家不能被弃牌处理。',
  'error.player_not_in_room': '该玩家不在本房间中。',
  'error.room_needs_two': '房间内至少需要两名玩家。',
  'error.roomClosed.player_left': '{name} 离开了游戏——比赛结束',
  'error.roomClosed.no_show': '{name} 未能返回——比赛结束',
};

export const MESSAGES: Record<Locale, Record<MessageKey, string>> = { en, zh };
