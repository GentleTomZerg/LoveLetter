## THROWAWAY PROTOTYPE strings for the redesign round, in English and
## Simplified Chinese. Existing copy is lifted from the web `zh` dictionary
## (`packages/client/src/i18n/messages.ts`) so it reads the same in both
## clients; new prototype-only chrome copy is authored here in both languages.
extends RefCounted

const EN := {
	"proto.label": "PROTO",
	"surface.home": "Home",
	"surface.lobby": "Lobby",
	"surface.table": "Table",
	"surface.overlays": "Overlays",
	"variant.home.0": "Foyer",
	"variant.home.1": "Threshold",
	"variant.home.2": "Directory first",
	"variant.lobby.0": "Table set",
	"variant.lobby.1": "Sealed letter",
	"variant.table.0": "Heart hub",
	"variant.table.1": "Rim hub",
	"variant.overlays.0": "Sealed verdict",
	"variant.overlays.1": "Verdict on felt",
	"locale.en": "EN",
	"locale.zh": "中文",
	"hero.0": "Rose",
	"hero.1": "Proposal",
	"hero.2": "Wordmark",

	"tagline": "A game of risk, deduction, and luck for 2–4 players.",
	"yourName": "Your name",
	"selfName": "Alice",
	"players": "Players",
	"createRoom": "Create room",
	"openTables": "Open tables",
	"startTitle": "Start a table",
	"joinTitle": "Join a table",
	"haveCode": "Have a room code?",
	"roomCode": "Room code",
	"joinRoom": "Join room",
	"seatedFraction": "{seated}/{capacity}",

	"name.wren": "Wren",
	"name.priya": "Priya",
	"name.tom": "Tom",

	"card.1": "Guard",
	"card.2": "Priest",
	"card.3": "Baron",
	"card.4": "Handmaid",
	"card.5": "Prince",
	"card.6": "King",
	"card.7": "Countess",
	"card.8": "Princess",

	"settings": "Settings",
	"language": "Language",
	"serverUrl": "Server URL",
	"serverUrlValue": "ws://localhost:3001/ws",
	"reducedMotion": "Reduce motion",
	"close": "Close",

	"lobbyCode": "KEST",
	"lobbyTagline": "Share this code with your friends — the match starts automatically when all seats are full.",
	"copyCode": "Copy code",
	"copyInvite": "Copy invite link",
	"copied": "Copied!",
	"statusWaiting": "{seated}/{capacity} players seated — waiting for the rest…",
	"statusStarting": "{seated}/{capacity} players seated — starting!",
	"startRobots": "Start with robots",
	"waiting": "Waiting…",
	"robot": "robot",
	"selfTag": "you",
	"leave": "Leave game",
	"chat": "Chat",

	"roundLabel": "Round {number}",
	"burned": "burned",
	"faceUp": "removed face-up",
	"captionMock": "Priya played the Handmaid — she is shielded until her next turn.",
	"guardHint": "Name the card you think {name} holds.",
	"guardNote": "Point at a card in the fan to accuse.",

	"chronicle": "Chronicle",
	"chatTitle": "Chat",
	"chatPlaceholder": "Say something…",
	"chatEmpty": "No messages yet.",
	"send": "Send",

	"story.1": "{wren} played the Handmaid — she is shielded",
	"story.2": "You drew the Guard",
	"story.3": "{wren} guessed {priya} has the Priest",
	"story.4": "{priya} revealed the Baron",
	"story.5": "{wren}'s Guard missed — {priya} didn't have the Priest",
	"story.6": "{priya} won the round (highest hand)",
	"story.7": "{wren} joined",
	"story.8": "Room {code} created",

	"chat.1.text": "Good luck!",
	"chat.2.text": "Watch out for the Guard.",
	"chat.3.text": "Ready when you are.",
	"chat.4.text": "That was close.",

	"roundWon": "{names} won the round.",
	"reasonLast": "Last player standing",
	"reasonHighest": "Highest hand",
	"startNextRound": "Start next round",
	"matchWon": "{name} won the match!",
	"matchRematch": "First to {count} tokens — rematch with the same seats?",
	"rematch": "Rematch",
	"leaveConfirm": "Leave the game? Your seat will be freed immediately.",
}

const ZH := {
	"proto.label": "原型",
	"surface.home": "首页",
	"surface.lobby": "等候室",
	"surface.table": "牌桌",
	"surface.overlays": "弹层",
	"variant.home.0": "门厅",
	"variant.home.1": "中庭",
	"variant.home.2": "牌桌优先",
	"variant.lobby.0": "摆好的牌桌",
	"variant.lobby.1": "蜡封请柬",
	"variant.table.0": "桌心牌堆",
	"variant.table.1": "桌边牌堆",
	"variant.overlays.0": "羊皮纸判词",
	"variant.overlays.1": "牌桌判词",
	"locale.en": "EN",
	"locale.zh": "中文",
	"hero.0": "玫瑰",
	"hero.1": "求婚",
	"hero.2": "题字",

	"tagline": "适合 2–4 人的风险、推理与运气游戏。",
	"yourName": "你的名字",
	"selfName": "小明",
	"players": "玩家人数",
	"createRoom": "创建房间",
	"openTables": "开放牌桌",
	"startTitle": "创建牌桌",
	"joinTitle": "加入牌桌",
	"haveCode": "我有房间代码？",
	"roomCode": "房间代码",
	"joinRoom": "加入房间",
	"seatedFraction": "{seated}/{capacity}",

	"name.wren": "小雯",
	"name.priya": "普莉娅",
	"name.tom": "汤姆",

	"card.1": "守卫",
	"card.2": "祭司",
	"card.3": "男爵",
	"card.4": "侍女",
	"card.5": "王子",
	"card.6": "国王",
	"card.7": "伯爵夫人",
	"card.8": "公主",

	"settings": "设置",
	"language": "语言",
	"serverUrl": "服务器地址",
	"serverUrlValue": "ws://localhost:3001/ws",
	"reducedMotion": "减少动态效果",
	"close": "关闭",

	"lobbyCode": "KEST",
	"lobbyTagline": "与好友分享此代码——座位满员后自动开始对局。",
	"copyCode": "复制代码",
	"copyInvite": "复制邀请链接",
	"copied": "已复制！",
	"statusWaiting": "已就座 {seated}/{capacity} 人——等待其余玩家…",
	"statusStarting": "已就座 {seated}/{capacity} 人——开始！",
	"startRobots": "与机器人开局",
	"waiting": "等待中…",
	"robot": "机器人",
	"selfTag": "你",
	"leave": "离开游戏",
	"chat": "聊天",

	"roundLabel": "第 {number} 轮",
	"burned": "暗牌",
	"faceUp": "移除的明牌",
	"captionMock": "普莉娅打出了侍女——在下个回合前她受到保护。",
	"guardHint": "猜一猜 {name} 拿着哪张牌。",
	"guardNote": "指向扇形中的一张牌进行指控。",

	"chronicle": "对局记录",
	"chatTitle": "聊天",
	"chatPlaceholder": "说点什么…",
	"chatEmpty": "暂无消息。",
	"send": "发送",

	"story.1": "{wren} 打出了侍女——她受到保护",
	"story.2": "你抽到了守卫",
	"story.3": "{wren} 猜测 {priya} 持有祭司",
	"story.4": "{priya} 亮出了男爵",
	"story.5": "{wren} 的守卫猜错了——{priya} 没有祭司",
	"story.6": "{priya} 赢得了这一轮（手牌最大）",
	"story.7": "{wren} 加入了",
	"story.8": "房间 {code} 已创建",

	"chat.1.text": "祝你好运！",
	"chat.2.text": "小心守卫。",
	"chat.3.text": "随时开始。",
	"chat.4.text": "好险。",

	"roundWon": "{names} 赢得了这一轮。",
	"reasonLast": "最后存活",
	"reasonHighest": "手牌最大",
	"startNextRound": "开始下一轮",
	"matchWon": "{name} 赢得了比赛！",
	"matchRematch": "先到 {count} 枚徽记者胜——用相同座位再来一局？",
	"rematch": "再来一局",
	"leaveConfirm": "确定要离开游戏吗？你的座位将立即释放。",
}

const MESSAGES := {"en": EN, "zh": ZH}

static func t(locale: String, key: String, params: Dictionary = {}) -> String:
	var dict: Dictionary = MESSAGES.get(locale, EN)
	var template: String = str(dict.get(key, EN.get(key, key)))
	for token in params:
		template = template.replace("{%s}" % token, str(params[token]))
	return template

static func names(locale: String) -> Dictionary:
	return {
		"code": "KEST",
		"wren": t(locale, "name.wren"),
		"priya": t(locale, "name.priya"),
		"tom": t(locale, "name.tom"),
		"self": t(locale, "selfName"),
	}

static func card_name(locale: String, rank: int) -> String:
	return t(locale, "card.%d" % rank)

## Localized mock story entries, newest first.
static func story_lines(locale: String) -> Array:
	var p := names(locale)
	return [
		t(locale, "story.1", p),
		t(locale, "story.2", p),
		t(locale, "story.3", p),
		t(locale, "story.4", p),
		t(locale, "story.5", p),
		t(locale, "story.6", p),
		t(locale, "story.7", p),
		t(locale, "story.8", p),
	]

## Localized mock chat messages: [{who, name, text}].
static func chat_lines(locale: String) -> Array:
	var p := names(locale)
	return [
		{"who": "priya", "name": p.priya, "text": t(locale, "chat.1.text")},
		{"who": "wren", "name": p.wren, "text": t(locale, "chat.2.text")},
		{"who": "self", "name": p.self, "text": t(locale, "chat.3.text")},
		{"who": "priya", "name": p.priya, "text": t(locale, "chat.4.text")},
	]
