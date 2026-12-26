## THROWAWAY PROTOTYPE — audio audition: pick the medieval theme and the table
## sound cues before wiring audio into the real Godot client (DESIGN.md G14).
##
## Not production code. No networking, no game state — just the CC0 candidates
## bundled in `res://prototype/audio/`, one click to hear each, and a copyable
## summary of the current choice.
##
## Run: npm run godot:audio
## Keys: Space play/pause theme · 1–6 pick theme · Enter hear the table
##       C copy choice · Esc quit
## CLI:  --shot=/path/out.png [--at=seconds] [--theme=<id>]
extends Control

const Paint = preload("res://theme/table_paint.gd")
const Palette = preload("res://theme/palette.gd")

const AUDIO_DIR := "res://prototype/audio/"

## Theme candidates: one looping piece for Home, Lobby and the table.
const MUSIC := [
	{
		"id": "minstrel-dance",
		"title": "Minstrel Dance",
		"author": "RandomMind",
		"note": "playful tavern minstrel",
		"file": "music/minstrel-dance.mp3",
	},
	{
		"id": "old-tower-inn",
		"title": "The Old Tower Inn",
		"author": "RandomMind",
		"note": "moodier, candlelit",
		"file": "music/old-tower-inn.mp3",
	},
	{
		"id": "kings-feast",
		"title": "King's Feast",
		"author": "RandomMind",
		"note": "regal court hall",
		"file": "music/kings-feast.mp3",
	},
	{
		"id": "rejoicing",
		"title": "Rejoicing",
		"author": "RandomMind",
		"note": "bright and celebratory",
		"file": "music/rejoicing.mp3",
	},
	{
		"id": "a-new-town",
		"title": "A New Town",
		"author": "cynicmusic",
		"note": "solo harp, minimal",
		"file": "music/a-new-town.mp3",
	},
	{
		"id": "lords-court",
		"title": "The Lord's Court",
		"author": "Umplix",
		"note": "harpsichords + viola",
		"file": "music/lords-court.mp3",
	},
]

## Sound cues: every row is one moment in the table story, with candidate
## files to audition. `default` names the recommended option id.
const CUES := [
	{
		"id": "draw",
		"label": "Draw",
		"note": "card slides to hand",
		"default": "card-slide-1",
		"options": [
			{"id": "card-slide-1", "label": "slide 1", "file": "sfx/card-slide-1.ogg"},
			{"id": "card-slide-3", "label": "slide 3", "file": "sfx/card-slide-3.ogg"},
			{"id": "card-slide-6", "label": "slide 6", "file": "sfx/card-slide-6.ogg"},
			{"id": "card-fan-1", "label": "fan 1", "file": "sfx/card-fan-1.ogg"},
		],
	},
	{
		"id": "play",
		"label": "Play",
		"note": "card laid on the table",
		"default": "card-place-1",
		"options": [
			{"id": "card-place-1", "label": "place 1", "file": "sfx/card-place-1.ogg"},
			{"id": "card-place-2", "label": "place 2", "file": "sfx/card-place-2.ogg"},
			{"id": "card-place-4", "label": "place 4", "file": "sfx/card-place-4.ogg"},
			{"id": "card-shove-1", "label": "shove 1", "file": "sfx/card-shove-1.ogg"},
		],
	},
	{
		"id": "discard",
		"label": "Discard",
		"note": "card tossed to the pile",
		"default": "card-shove-2",
		"options": [
			{"id": "card-shove-2", "label": "shove 2", "file": "sfx/card-shove-2.ogg"},
			{"id": "card-shove-4", "label": "shove 4", "file": "sfx/card-shove-4.ogg"},
			{"id": "card-slide-2", "label": "slide 2", "file": "sfx/card-slide-2.ogg"},
			{"id": "card-slide-5", "label": "slide 5", "file": "sfx/card-slide-5.ogg"},
		],
	},
	{
		"id": "reveal",
		"label": "Reveal",
		"note": "card turns face-up",
		"default": "bell-ding-1",
		"options": [
			{"id": "bell-ding-1", "label": "bell 1", "file": "sfx/bell-ding-1.mp3"},
			{"id": "bell-ding-2", "label": "bell 2", "file": "sfx/bell-ding-2.mp3"},
			{"id": "bell-ding-3", "label": "bell 3", "file": "sfx/bell-ding-3.mp3"},
			{"id": "bell-ding-4", "label": "bell 4", "file": "sfx/bell-ding-4.mp3"},
			{"id": "heavy-bell-000", "label": "toll 000", "file": "sfx/heavy-bell-000.ogg"},
		],
	},
	{
		"id": "out",
		"label": "Eliminated",
		"note": "a player goes out",
		"default": "heavy-bell-002",
		"options": [
			{"id": "heavy-bell-002", "label": "toll 002", "file": "sfx/heavy-bell-002.ogg"},
			{"id": "heavy-bell-004", "label": "toll 004", "file": "sfx/heavy-bell-004.ogg"},
			{"id": "wood-heavy-001", "label": "wood hit", "file": "sfx/wood-heavy-001.ogg"},
			{"id": "soft-heavy-001", "label": "soft thud", "file": "sfx/soft-heavy-001.ogg"},
		],
	},
	{
		"id": "round_win",
		"label": "Round won",
		"note": "you win the round",
		"default": "jingle-steel-01",
		"options": [
			{"id": "jingle-steel-01", "label": "steel 01", "file": "sfx/jingle-steel-01.ogg"},
			{"id": "jingle-steel-03", "label": "steel 03", "file": "sfx/jingle-steel-03.ogg"},
			{"id": "jingle-pizzi-03", "label": "pizzi 03", "file": "sfx/jingle-pizzi-03.ogg"},
			{"id": "victory-fanfare-organ", "label": "organ fanfare", "file": "sfx/victory-fanfare-organ.ogg"},
		],
	},
	{
		"id": "round_lose",
		"label": "Round lost",
		"note": "another player wins the round",
		"default": "lose-game-short",
		"options": [
			{"id": "lose-game-short", "label": "lose clip", "file": "sfx/lose-game-short.ogg"},
			{"id": "jingle-steel-07", "label": "steel 07", "file": "sfx/jingle-steel-07.ogg"},
			{"id": "jingle-pizzi-13", "label": "pizzi 13", "file": "sfx/jingle-pizzi-13.ogg"},
			{"id": "lose-short", "label": "long dirge", "file": "sfx/lose-short.ogg"},
		],
	},
	{
		"id": "match_win",
		"label": "Match won",
		"note": "you win the match",
		"default": "victory-theme",
		"options": [
			{"id": "victory-theme", "label": "victory theme", "file": "sfx/victory-theme.mp3"},
			{"id": "victory-fanfare-short", "label": "fanfare short", "file": "sfx/victory-fanfare-short.mp3"},
			{"id": "win-short", "label": "win clip", "file": "sfx/win-short.ogg"},
		],
	},
	{
		"id": "match_lose",
		"label": "Match lost",
		"note": "another player wins the match",
		"default": "defeat-theme",
		"options": [
			{"id": "defeat-theme", "label": "defeat theme", "file": "sfx/defeat-theme.mp3"},
			{"id": "lose-short", "label": "long dirge", "file": "sfx/lose-short.ogg"},
			{"id": "game-over-jingle", "label": "game over", "file": "sfx/game-over-jingle.ogg"},
		],
	},
]

const W := 1920.0
const H := 1080.0
const LEFT_X := 80.0
const LEFT_W := 620.0
const RIGHT_X := 760.0
const RIGHT_W := 1080.0
const CHIPS_X := 1020.0
const MUSIC_TOP := 242.0
const MUSIC_ROW_H := 88.0
const MUSIC_ROW_GAP := 10.0
const CUE_TOP := 242.0
const CUE_ROW_H := 76.0
const CHIP_H := 36.0

var _music_player: AudioStreamPlayer
var _sfx_players: Array = []
var _sfx_next := 0
var _stream_cache: Dictionary = {}

var _theme_index := 0
var _cue_choice: Dictionary = {} # cue id -> option id
var _theme_durations: Array = []

## Geometry built once in `_layout_ui()`.
var _theme_rects: Array = []
var _chip_rects: Array = [] # {rect, cue, opt, id, label, file}
var _demo_rect := Rect2()
var _copy_rect := Rect2()

var _hover := ""
var _active_chip := "" # "cue_i:opt_i" while its sound plays
var _active_file := ""
var _toast_text := ""
var _toast_until := 0
var _demo_running := false
var _shot_path := ""
var _at_seconds := 0.6

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_parse_args()
	_build_audio()
	_init_choices()
	_layout_ui()
	_play_theme(_theme_index)
	_print_help()
	if _shot_path != "":
		_capture()

func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			_shot_path = arg.split("=")[1]
		elif arg.begins_with("--at="):
			_at_seconds = float(arg.split("=")[1])
		elif arg.begins_with("--theme="):
			var id := arg.split("=")[1]
			for i in MUSIC.size():
				if MUSIC[i]["id"] == id:
					_theme_index = i

func _print_help() -> void:
	print("Audio prototype — click a track or chip to hear it.")
	print("Space play/pause · 1–6 theme · Enter hear the table · C copy choice · Esc quit")

func _build_audio() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPreview"
	_music_player.volume_db = -7.0
	add_child(_music_player)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.name = "SfxPreview%d" % i
		p.volume_db = -2.0
		add_child(p)
		_sfx_players.append(p)

func _init_choices() -> void:
	for cue in CUES:
		_cue_choice[cue["id"]] = cue["default"]

func _layout_ui() -> void:
	_theme_rects.clear()
	for i in MUSIC.size():
		var y := MUSIC_TOP + i * (MUSIC_ROW_H + MUSIC_ROW_GAP)
		_theme_rects.append(Rect2(LEFT_X, y, LEFT_W, MUSIC_ROW_H))
		_theme_durations.append(_fmt_time(_stream(MUSIC[i]["file"], true).get_length()))
	_chip_rects.clear()
	for ci in CUES.size():
		var row_y := CUE_TOP + ci * CUE_ROW_H
		var x := CHIPS_X
		for oi in CUES[ci]["options"].size():
			var opt: Dictionary = CUES[ci]["options"][oi]
			var w := Paint.text_width(opt["label"], 17, "hud") + 30.0
			var rect := Rect2(x, row_y + (CUE_ROW_H - CHIP_H) * 0.5 + 1.0, w, CHIP_H)
			_chip_rects.append({
				"rect": rect,
				"cue": ci,
				"opt": oi,
				"id": opt["id"],
				"label": opt["label"],
				"file": opt["file"],
			})
			x += w + 10.0
	_demo_rect = Rect2(1452, 970, 206, 48)
	_copy_rect = Rect2(1672, 970, 168, 48)

func _stream(file: String, loop: bool) -> AudioStream:
	var key := file + ("|loop" if loop else "")
	if not _stream_cache.has(key):
		var s: AudioStream = load(AUDIO_DIR + file)
		if s != null:
			if s is AudioStreamMP3:
				s.loop = loop
			elif s is AudioStreamOggVorbis:
				s.loop = loop
		_stream_cache[key] = s
	return _stream_cache[key]

func _fmt_time(seconds: float) -> String:
	var total := int(round(seconds))
	return "%d:%02d" % [total / 60, total % 60]

# ---------------------------------------------------------------------------
# Actions
# ---------------------------------------------------------------------------

func _play_theme(index: int) -> void:
	var stream := _stream(MUSIC[index]["file"], true)
	if stream == null:
		return
	_music_player.stop()
	_music_player.stream = stream
	_music_player.stream_paused = false
	_music_player.play()

func _on_theme_clicked(index: int) -> void:
	if index == _theme_index:
		if _music_player.playing:
			_music_player.stream_paused = not _music_player.stream_paused
		else:
			_play_theme(index)
	else:
		_theme_index = index
		_play_theme(index)
	queue_redraw()

func _on_chip_clicked(cue_i: int, opt_i: int) -> void:
	var cue: Dictionary = CUES[cue_i]
	var opt: Dictionary = cue["options"][opt_i]
	_cue_choice[cue["id"]] = opt["id"]
	_active_chip = "%d:%d" % [cue_i, opt_i]
	_active_file = opt["file"]
	_play_sfx(opt["file"])
	queue_redraw()

func _play_sfx(file: String) -> void:
	var stream := _stream(file, false)
	if stream == null:
		return
	var chosen: AudioStreamPlayer = null
	for p in _sfx_players:
		if not p.playing:
			chosen = p
			break
	if chosen == null:
		chosen = _sfx_players[_sfx_next]
		_sfx_next = (_sfx_next + 1) % _sfx_players.size()
		chosen.stop()
	chosen.stream = stream
	chosen.play()

func _hear_table() -> void:
	if _demo_running:
		return
	_demo_running = true
	_active_chip = ""
	_active_file = ""
	var was_playing := _music_player.playing
	var was_paused := _music_player.stream_paused
	if was_playing:
		_music_player.stream_paused = true
	for cue_id in ["draw", "play", "discard", "reveal", "out"]:
		_play_sfx(_selected_file(cue_id))
		await _wait(0.44 if cue_id != "out" else 0.7)
	if was_playing:
		_music_player.stream_paused = was_paused
	_demo_running = false

func _copy_choice() -> void:
	var text := _choice_text()
	DisplayServer.clipboard_set(text)
	_toast("Choice copied — paste it to your assistant")
	print(text)

func _toast(text: String) -> void:
	_toast_text = text
	_toast_until = Time.get_ticks_msec() + 3200
	queue_redraw()

func _choice_text() -> String:
	var lines := PackedStringArray()
	lines.append("Love Letter audio choice (prototype)")
	lines.append("theme: %s" % MUSIC[_theme_index]["id"])
	for cue in CUES:
		lines.append("%s: %s" % [cue["id"], _selected_id(cue["id"])])
	return "\n".join(lines)

func _selected_id(cue_id: String) -> String:
	return str(_cue_choice.get(cue_id, ""))

func _selected_file(cue_id: String) -> String:
	var want := _selected_id(cue_id)
	for cue in CUES:
		if cue["id"] != cue_id:
			continue
		for opt in cue["options"]:
			if opt["id"] == want:
				return opt["file"]
	return ""

func _selected_label(cue_id: String) -> String:
	var want := _selected_id(cue_id)
	for cue in CUES:
		if cue["id"] != cue_id:
			continue
		for opt in cue["options"]:
			if opt["id"] == want:
				return opt["label"]
	return "—"

func _summary_for(cue_ids: Array) -> String:
	var parts := PackedStringArray()
	for cue_id in cue_ids:
		for cue in CUES:
			if cue["id"] == cue_id:
				parts.append("%s %s" % [str(cue["label"]).to_lower(), _selected_label(cue_id)])
				break
	return "  ·  ".join(parts)

# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var hit := _hit_at(event.position)
		if hit != _hover:
			_hover = hit
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if hit != "" else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var hit := _hit_at(event.position)
		if hit != "":
			_activate(hit)
			accept_event()

func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).keycode
	match key:
		KEY_SPACE:
			_on_theme_clicked(_theme_index)
		KEY_ENTER, KEY_KP_ENTER:
			_hear_table()
		KEY_C:
			_copy_choice()
		KEY_ESCAPE:
			get_tree().quit()
		_:
			if key >= KEY_1 and key <= KEY_6:
				var index := key - KEY_1
				if index < MUSIC.size():
					if index == _theme_index:
						_on_theme_clicked(index)
					else:
						_theme_index = index
						_play_theme(index)
						queue_redraw()
			else:
				return
	get_viewport().set_input_as_handled()

func _hit_at(pos: Vector2) -> String:
	for i in _theme_rects.size():
		if _theme_rects[i].has_point(pos):
			return "theme:%d" % i
	for chip in _chip_rects:
		if chip["rect"].has_point(pos):
			return "chip:%d:%d" % [chip["cue"], chip["opt"]]
	if _demo_rect.has_point(pos):
		return "demo"
	if _copy_rect.has_point(pos):
		return "copy"
	return ""

func _activate(hit: String) -> void:
	var parts := hit.split(":")
	if parts[0] == "theme":
		_on_theme_clicked(int(parts[1]))
	elif parts[0] == "chip":
		_on_chip_clicked(int(parts[1]), int(parts[2]))
	elif hit == "demo":
		_hear_table()
	elif hit == "copy":
		_copy_choice()

func _process(_delta: float) -> void:
	var dirty := false
	if _music_player.playing and not _music_player.stream_paused:
		dirty = true
	if _active_chip != "":
		var active_stream := _stream(_active_file, false)
		var still_playing := false
		for p in _sfx_players:
			if p.playing and p.stream == active_stream:
				still_playing = true
				break
		if not still_playing:
			_active_chip = ""
			_active_file = ""
			dirty = true
	if _toast_text != "" and Time.get_ticks_msec() > _toast_until:
		_toast_text = ""
		dirty = true
	if dirty:
		queue_redraw()

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

# ---------------------------------------------------------------------------
# Paint
# ---------------------------------------------------------------------------

func _draw() -> void:
	# Warm court-felt backdrop with a centre pool of light.
	draw_rect(Rect2(0, 0, W, H), Color("#140809"))
	Paint.glow(self, Vector2(960, 480), 1340, 800, Color("#7a231c"), 0.85)
	Paint.glow(self, Vector2(960, 480), 760, 460, Color("#3a1410"), 0.5)
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.10))
	_draw_header()
	_draw_music()
	_draw_transport()
	_draw_cues()
	_draw_bottom()

func _draw_header() -> void:
	Paint.diamond(self, Vector2(66, 82), 5.0, Paint.GOLD)
	Paint.text_l(self, "The Court Musician", Vector2(84, 98), 46, Paint.GOLD_BRIGHT, "display", 6)
	Paint.text_l(self, "Audition the medieval theme and choose the sound cues for the Godot table.",
		Vector2(88, 132), 19, Paint.PARCHMENT_DIM, "hud")
	Paint.text_r(self, "THROWAWAY PROTOTYPE", 1840, 80, 15, Paint.GOLD, "hud")
	Paint.text_r(self, "click a track or a chip to hear it", 1840, 112, 17, Paint.PARCHMENT_DIM, "hud")
	draw_line(Vector2(LEFT_X, 152), Vector2(LEFT_X + LEFT_W + 60 + RIGHT_W, 152), Color(Paint.GOLD, 0.30), 1.0)
	Paint.diamond(self, Vector2(960, 152), 4.0, Color(Paint.GOLD, 0.7))

func _draw_music() -> void:
	Paint.text_l(self, "I · Theme music", Vector2(LEFT_X, 196), 30, Paint.GOLD, "display", 4)
	Paint.text_l(self, "one loop for Home, Lobby and the table", Vector2(LEFT_X + 2, 224), 16, Paint.PARCHMENT_DIM, "hud")
	for i in MUSIC.size():
		var rect: Rect2 = _theme_rects[i]
		var selected := i == _theme_index
		var hovered := _hover == "theme:%d" % i
		var paused := selected and _music_player.playing and _music_player.stream_paused
		var active := selected and _music_player.playing and not _music_player.stream_paused
		_draw_row(rect, selected, hovered, active)
		Paint.text_l(self, "%02d" % (i + 1), Vector2(rect.position.x + 16, rect.position.y + 37),
			16, Color(Paint.GOLD if selected else Paint.GOLD_DIM, 0.9), "hud")
		Paint.text_l(self, MUSIC[i]["title"], Vector2(rect.position.x + 60, rect.position.y + 38),
			26, Paint.GOLD_BRIGHT if selected else Paint.PARCHMENT, "display")
		var sub := "%s  ·  %s  ·  %s" % [MUSIC[i]["author"], _theme_durations[i], MUSIC[i]["note"]]
		Paint.text_l(self, sub, Vector2(rect.position.x + 60, rect.position.y + 65),
			15, Color(Paint.PARCHMENT_DIM, 0.9), "hud")
		var cx := rect.position.x + rect.size.x - 30.0
		var cy := rect.position.y + rect.size.y * 0.5
		if selected:
			var state := "PAUSED" if paused else ("PLAYING" if active else "SELECTED")
			Paint.text_r(self, state, cx - 20.0, cy, 13, Paint.GOLD_BRIGHT, "hud")
		_draw_transport_icon(Vector2(cx, cy), paused or not active, selected)

func _draw_row(rect: Rect2, selected: bool, hovered: bool, active: bool) -> void:
	var fill := Color(Paint.PARCHMENT, 0.035)
	if selected:
		fill = Color(Paint.GOLD, 0.11)
	if hovered:
		fill = Color(fill.r, fill.g, fill.b, minf(fill.a + 0.045, 0.35))
	draw_rect(rect, fill)
	var border := Color(Paint.GOLD, 0.16)
	if selected:
		border = Color(Paint.GOLD_BRIGHT, 0.85 if active else 0.55)
	elif hovered:
		border = Color(Paint.GOLD, 0.48)
	draw_rect(rect, border, false, 1.5 if selected else 1.0)
	if selected:
		draw_rect(Rect2(rect.position.x, rect.position.y, 3, rect.size.y), Paint.GOLD_BRIGHT)

func _draw_transport_icon(c: Vector2, show_play: bool, selected: bool) -> void:
	var col := Paint.GOLD_BRIGHT if selected else Color(Paint.PARCHMENT_DIM, 0.38)
	if show_play:
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(-6, -9), c + Vector2(9, 0), c + Vector2(-6, 9),
		]), col)
	else:
		draw_rect(Rect2(c.x - 8, c.y - 9, 6, 18), col)
		draw_rect(Rect2(c.x + 2, c.y - 9, 6, 18), col)

func _draw_transport() -> void:
	var rect := Rect2(LEFT_X, 842, LEFT_W, 92)
	draw_rect(rect, Color(0, 0, 0, 0.18))
	draw_rect(rect, Color(Paint.GOLD, 0.18), false, 1.0)
	var cur: Dictionary = MUSIC[_theme_index]
	Paint.text_l(self, "NOW PLAYING", Vector2(LEFT_X + 18, 865), 13, Color(Paint.GOLD, 0.8), "hud")
	Paint.text_l(self, cur["title"], Vector2(LEFT_X + 18, 893), 24, Paint.GOLD_BRIGHT, "display")
	Paint.text_r(self, cur["author"], LEFT_X + LEFT_W - 18, 890, 16, Paint.PARCHMENT_DIM, "hud")
	var length := _stream(cur["file"], true).get_length()
	var pos := 0.0
	if _music_player.playing:
		pos = _music_player.get_playback_position()
	var ratio := clampf(pos / maxf(length, 0.001), 0.0, 1.0)
	draw_rect(Rect2(LEFT_X + 18, 908, LEFT_W - 36, 3), Color(Paint.PARCHMENT, 0.16))
	draw_rect(Rect2(LEFT_X + 18, 908, (LEFT_W - 36) * ratio, 3), Color(Paint.GOLD_BRIGHT, 0.9))
	Paint.text_l(self, _fmt_time(pos), Vector2(LEFT_X + 18, 927), 12, Color(Paint.PARCHMENT_DIM, 0.8), "hud")
	Paint.text_r(self, _fmt_time(length), LEFT_X + LEFT_W - 18, 921, 12, Color(Paint.PARCHMENT_DIM, 0.8), "hud")

func _draw_cues() -> void:
	Paint.text_l(self, "II · Sound cues", Vector2(RIGHT_X, 196), 30, Paint.GOLD, "display", 4)
	Paint.text_l(self, "click a chip to hear it and set that cue · the selected chip is lit",
		Vector2(RIGHT_X + 2, 224), 16, Paint.PARCHMENT_DIM, "hud")
	for ci in CUES.size():
		var cue: Dictionary = CUES[ci]
		var row_y := CUE_TOP + ci * CUE_ROW_H
		if ci > 0:
			draw_line(Vector2(RIGHT_X, row_y - 1), Vector2(RIGHT_X + RIGHT_W, row_y - 1),
				Color(Paint.PARCHMENT, 0.07), 1.0)
		Paint.text_l(self, cue["label"], Vector2(RIGHT_X + 20, row_y + 32), 22,
			Paint.PARCHMENT, "display")
		Paint.text_l(self, cue["note"], Vector2(RIGHT_X + 21, row_y + 53), 13,
			Color(Paint.PARCHMENT_DIM, 0.75), "hud")
	for chip in _chip_rects:
		var ci: int = chip["cue"]
		var oi: int = chip["opt"]
		var rect: Rect2 = chip["rect"]
		var selected: bool = _selected_id(CUES[ci]["id"]) == chip["id"]
		var hovered := _hover == "chip:%d:%d" % [ci, oi]
		var playing := _active_chip == "%d:%d" % [ci, oi]
		_draw_chip(rect, chip["label"], selected, hovered, playing)

func _draw_chip(rect: Rect2, label: String, selected: bool, hovered: bool, playing: bool) -> void:
	var fill := Color(Paint.PARCHMENT, 0.05)
	var border := Color(Paint.PARCHMENT_DIM, 0.22)
	var col := Color(Paint.PARCHMENT_DIM, 0.92)
	if selected:
		fill = Color(Paint.GOLD, 0.14)
		border = Color(Paint.GOLD, 0.72)
		col = Paint.GOLD_BRIGHT
	if hovered:
		fill = Color(fill.r, fill.g, fill.b, minf(fill.a + 0.07, 0.4))
		border = Color(Paint.GOLD_BRIGHT, maxf(border.a, 0.65))
	if playing:
		fill = Color(Paint.GOLD, 0.26)
		border = Color(Paint.GOLD_BRIGHT, 1.0)
		col = Color("#fff2cf")
	draw_rect(rect, fill)
	draw_rect(rect, border, false, 2.0 if playing else (1.5 if selected else 1.0))
	var tw := Paint.text_width(label, 17, "hud")
	Paint.text_l(self, label, Vector2(rect.position.x + (rect.size.x - tw) * 0.5, rect.position.y + 23),
		17, col, "hud")

func _draw_bottom() -> void:
	draw_line(Vector2(LEFT_X, 950), Vector2(1840, 950), Color(Paint.GOLD, 0.25), 1.0)
	var cur: Dictionary = MUSIC[_theme_index]
	Paint.text_l(self, "Theme — %s" % cur["title"], Vector2(LEFT_X, 982), 18,
		Paint.GOLD_BRIGHT, "hud")
	Paint.text_l(self, "Action — %s" % _summary_for(["draw", "play", "discard", "reveal", "out"]),
		Vector2(LEFT_X, 1005), 14, Color(Paint.PARCHMENT_DIM, 0.85), "hud")
	Paint.text_l(self,
		"Round — %s   ·   Match — %s" % [
			_summary_for(["round_win", "round_lose"]),
			_summary_for(["match_win", "match_lose"]),
		],
		Vector2(LEFT_X, 1026), 14, Color(Paint.PARCHMENT_DIM, 0.85), "hud")
	_draw_button(_demo_rect, "Hear the table", true, _hover == "demo")
	_draw_button(_copy_rect, "Copy choice", false, _hover == "copy")
	var hint := "Space play / pause  ·  1–6 pick theme  ·  Enter hear the table  ·  C copy choice  ·  Esc quit"
	var hint_col := Color(Paint.PARCHMENT_DIM, 0.65)
	if _toast_text != "":
		hint = _toast_text
		hint_col = Paint.GOLD_BRIGHT
	Paint.text_l(self, hint, Vector2(LEFT_X, 1058), 14, hint_col, "hud")

func _draw_button(rect: Rect2, label: String, primary: bool, hovered: bool) -> void:
	var fill := Color(Palette.WAX_SEAL, 0.92) if primary else Color(Paint.PARCHMENT, 0.04)
	if hovered:
		fill = fill.lightened(0.14) if primary else Color(Paint.PARCHMENT, 0.10)
	draw_rect(rect, fill)
	var border := Color(Paint.GOLD_BRIGHT, 0.9) if primary else Color(Paint.GOLD, 0.45)
	draw_rect(rect, border, false, 1.5)
	var col := Paint.PARCHMENT if primary else Paint.GOLD_BRIGHT
	var tw := Paint.text_width(label, 18, "hud")
	Paint.text_l(self, label,
		Vector2(rect.position.x + (rect.size.x - tw) * 0.5, rect.position.y + rect.size.y * 0.5 + 6),
		18, col, "hud")

# ---------------------------------------------------------------------------
# Screenshot capture (dev check)
# ---------------------------------------------------------------------------

func _capture() -> void:
	await _wait(_at_seconds)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_shot_path)
	print("shot saved: %s %s" % [_shot_path, str(img.get_size())])
	get_tree().quit()
