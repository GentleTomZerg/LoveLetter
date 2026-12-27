extends SceneTree
## Demo autopilot for the Love Letter Godot client.
##
## Drives the real Home → Lobby → Game UI with synthetic mouse/keyboard
## events against a live server. Waits for a trigger file (so the screen
## recorder can start first), then runs a scripted tour of Home and Settings,
## creates a 4-seat room, starts with robots, and plays a real match to the
## end. Writes timestamped markers to /tmp/loveletter_demo_markers.json for
## the video edit.
##
## Run:
##   godot --path packages/client-godot --fullscreen \
##     --script "$PWD/scripts/demo/godot_demo_autopilot.gd"

const TRIGGER_DEFAULT := "/tmp/loveletter_demo_go"
const MARKERS_PATH := "/tmp/loveletter_demo_markers.json"
const STOP_DEFAULT := "/tmp/loveletter_demo_stop"

const DECK_COMPOSITION := {1: 5, 2: 2, 3: 2, 4: 2, 5: 2, 6: 1, 7: 1, 8: 1}

var main: Control
var home: Control
var lobby: Control
var game: Control
var session

var _scale := Vector2(2.0, 2.0)
var _cursor := Vector2(960.0, 540.0)
var _t0_ms := 0
var _start_unix := 0.0
var _marks: Array = []

var _known_hands: Dictionary = {}
var _last_log_id := 0
var _plays_done := 0
var _drawer_done := false
var _last_round_seen := -1
var _last_round_ended := -1
var _match_end_logged := false

func _initialize() -> void:
	call_deferred("_run")

# ---------------------------------------------------------------------------
# Markers
# ---------------------------------------------------------------------------

func _mark(name: String) -> void:
	var elapsed := float(Time.get_ticks_msec() - _t0_ms) / 1000.0
	_marks.append({
		"name": name,
		"t": elapsed,
		"unix": Time.get_unix_time_from_system(),
	})
	_write_markers()
	print("[demo] %6.2f  %s" % [elapsed, name])

func _write_markers() -> void:
	var data := {"start_unix": _start_unix, "marks": _marks}
	var file := FileAccess.open(MARKERS_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data, "  "))
		file.close()

# ---------------------------------------------------------------------------
# Main scripted run
# ---------------------------------------------------------------------------

func _run() -> void:
	var trigger := OS.get_environment("DEMO_TRIGGER")
	if trigger == "":
		trigger = TRIGGER_DEFAULT

	var scene: PackedScene = load("res://main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await create_timer(0.25).timeout
	home = main._home
	lobby = main._lobby
	game = main._game
	session = main.session

	_scale = Vector2(DisplayServer.window_get_size()) / Vector2(1920.0, 1080.0)
	if _scale.x <= 0.0 or _scale.y <= 0.0:
		_scale = Vector2.ONE
	_cursor = root.get_mouse_position()

	while session.status != "open":
		await create_timer(0.1).timeout
	while not FileAccess.file_exists(trigger):
		await create_timer(0.1).timeout

	_t0_ms = Time.get_ticks_msec()
	_start_unix = Time.get_unix_time_from_system()
	_write_markers()
	_mark("start")

	# --- Home -----------------------------------------------------------
	await _wait(2.6)
	_mark("home_tour")
	await _home_tour()

	# --- Settings sheet -------------------------------------------------
	_mark("settings_open")
	await _settings_tour()

	# --- Create room + lobby -------------------------------------------
	await _enter_lobby()

	# --- Real match -----------------------------------------------------
	await _game_loop()

	# --- Hold the final frame until the recorder signals stop ----------
	_mark("demo_end")
	await _hold_until_stop()
	_write_markers()
	quit()

func _hold_until_stop() -> void:
	var stop_path := OS.get_environment("DEMO_STOP")
	if stop_path == "":
		stop_path = STOP_DEFAULT
	var guard := 0
	while not FileAccess.file_exists(stop_path) and guard < 36000:
		await create_timer(0.25).timeout
		guard += 1

func _home_tour() -> void:
	# Name calling card: click, clear any persisted name, type "Tom".
	var name_rect: Rect2 = home.name_edit.get_global_rect()
	await _click_at(name_rect.get_center(), 0.45)
	await _wait(0.25)
	await _clear_field()
	await _type_text("Tom", 0.11)
	await _wait(0.55)

	# Capacity seal chips: hover 3, pick 4.
	await _move_to(home.capacity_buttons[3].get_global_rect().get_center(), 0.32)
	await _wait(0.55)
	await _click_control(home.capacity_buttons[4], 0.28)
	await _wait(0.5)

	# Open tables directory: sweep the live room row if present.
	if home.room_list.get_child_count() > 0:
		var row: Control = home.room_list.get_child(0)
		await _move_to(row.get_global_rect().get_center(), 0.5)
		await _wait(1.4)

	# Room-code plaque (join path) — hover only.
	await _move_to(home.code_entry.get_global_rect().get_center(), 0.45)
	await _wait(0.8)

	# Language chip then Settings.
	await _move_to(home.lang_button.get_global_rect().get_center(), 0.32)
	await _wait(0.4)
	await _click_control(home.settings_button, 0.42)
	await _wait(0.45)

func _settings_tour() -> void:
	var sheet = home.settings_sheet
	await _wait(1.3)
	# Reduced motion checkbox.
	await _move_to(sheet._reduced.get_global_rect().get_center(), 0.45)
	await _wait(0.5)
	# Narration speed: switch to Slow and keep it for the whole match so
	# every card moment plays at 0.6x and reads clearly on camera.
	await _move_to(sheet._speed_normal.get_global_rect().get_center(), 0.35)
	await _wait(0.45)
	await _click_control(sheet._speed_slow, 0.28)
	await _wait(0.9)
	_mark("speed_slow")
	# Language → 中文 → EN.
	await _click_control(sheet._lang_zh, 0.45)
	await _wait(1.7)
	_mark("locale_zh")
	await _click_control(sheet._lang_en, 0.45)
	await _wait(1.15)
	# Music / Sound effects hover.
	await _move_to(sheet._music.get_global_rect().get_center(), 0.35)
	await _wait(0.45)
	await _move_to(sheet._sfx.get_global_rect().get_center(), 0.3)
	await _wait(0.45)
	await _click_control(sheet._close, 0.4)
	await _wait(0.65)
	_mark("settings_closed")

func _enter_lobby() -> void:
	await _click_control(home.create_button, 0.45)
	_mark("create_clicked")
	var guard := 0
	while guard < 120 and (session.view == null or session.view.phase != "lobby" or not lobby.visible):
		await _wait(0.1)
		guard += 1
	_mark("lobby")
	await _wait(1.6)
	# Room code plaque at the centre of the table.
	await _move_to(Vector2(960.0, 458.0), 0.5)
	await _wait(0.9)
	await _click_control(lobby.copy_code_button, 0.38)
	await _wait(0.75)
	await _click_control(lobby.copy_invite_button, 0.38)
	await _wait(1.25)
	_mark("invite_copied")
	# Sweep the empty seat then press "Start with robots".
	await _move_to(Vector2(620.0, 470.0), 0.45)
	await _wait(0.7)
	await _click_control(lobby.start_robots_button, 0.42)
	_mark("start_robots_clicked")
	guard = 0
	while guard < 150 and (session.view == null or session.view.phase != "round" or not game.visible):
		await _wait(0.1)
		guard += 1
	_mark("game_start")
	await _wait(1.3)

# ---------------------------------------------------------------------------
# Real match loop
# ---------------------------------------------------------------------------

func _game_loop() -> void:
	while true:
		await _wait(0.1)
		var view = session.view
		if view == null:
			continue
		_track_log(view)
		if view.round_number != _last_round_seen:
			_last_round_seen = view.round_number
			_mark("round_%d" % _last_round_seen)

		if view.phase == "matchEnded":
			if not _match_end_logged and not game.director.is_busy() and game._match_overlay.visible:
				_match_end_logged = true
				_mark("match_end")
				await _wait(3.2)
				await _move_to(game._rematch_button.get_global_rect().get_center(), 0.55)
				await _wait(1.5)
				await _move_to(Vector2(1420.0, 860.0), 0.45)
				await _wait(1.0)
				break
			continue

		if view.phase == "roundEnded":
			if game._round_overlay.visible and not game.director.is_busy() and _last_round_ended != view.round_number:
				_last_round_ended = view.round_number
				_mark("roundEnded_%d" % view.round_number)
			continue

		if view.phase != "round":
			continue
		if game._round_overlay.visible or game._match_overlay.visible:
			continue
		if game.director.is_busy():
			continue
		if session.status != "open":
			continue

		var pending = view.pending_choice
		if pending != null:
			if pending.player_id == session.self_id and game.interaction.is_my_choice():
				await _handle_choice(pending)
			continue

		if view.current_turn == session.self_id:
			var shown = game.interaction.view
			if game.interaction.can_play() and view.hand.size() >= 2 and shown != null and shown.hand.size() >= 2:
				var idx := _pick_card_index(view)
				var rank: int = view.hand[idx].rank
				_mark("playing_rank_%d" % rank)
				await _play_card(idx)
				_plays_done += 1
				_mark("played_rank_%d" % rank)
				await _wait(0.35)
			continue

		# Robot's turn, nothing for us to do: demo the Chronicle | Chat drawer
		# once while the table waits.
		if not _drawer_done and _plays_done >= 1:
			await _drawer_demo()
			continue

func _play_card(index: int) -> void:
	if index < 0 or index >= game._hand_slots.size():
		return
	var slot: Control = game._hand_slots[index]
	var pos: Vector2 = slot.get_global_rect().get_center()
	await _move_to(pos + Vector2(0.0, 8.0), 0.36)
	await _wait(0.3)   # hover lift
	await _click_at(pos + Vector2(0.0, 8.0), 0.16)   # select
	await _wait(0.45)  # card lifts
	if index >= game._hand_slots.size():
		return
	slot = game._hand_slots[index]
	var lifted: Vector2 = slot.get_global_rect().get_center()
	await _move_to(lifted + Vector2(0.0, -10.0), 0.18)
	await _wait(0.16)
	await _click_at(lifted + Vector2(0.0, -10.0), 0.12)  # commit play
	await _wait(0.2)

func _handle_choice(pending) -> void:
	var kind: String = pending.kind
	_mark("choice_%s" % kind)
	await _wait(0.95)  # show the prompt
	var target := _pick_target(pending)
	var node: Control = game._seat_nodes.get(target, null)
	if node == null:
		node = game._own_dock
	var cpos: Vector2 = node.get_global_rect().get_center()
	await _move_to(cpos, 0.42)
	await _wait(0.4)
	await _click_at(cpos, 0.14)
	await _wait(0.5)
	if kind == "guard":
		var rank := _guard_guess(target)
		var card: Control = game._guard_fan.card_node(rank)
		if card == null:
			for option in pending.named_options:
				card = game._guard_fan.card_node(int(option))
				if card != null:
					rank = int(option)
					break
		if card != null:
			var cp: Vector2 = card.get_global_transform() * (card.size * 0.5)
			await _move_to(cp, 0.45)
			await _wait(0.55)  # fan hover lift
			await _click_at(cp, 0.14)
			_mark("guard_guess_%d" % rank)
	await _wait(0.35)

func _drawer_demo() -> void:
	_drawer_done = true
	_mark("drawer_start")
	await _click_control(game._log_strip, 0.38)
	await _wait(1.15)
	_mark("drawer_story")
	var chat_btn: Control = game._drawer._tab_buttons.get("chat", null)
	if chat_btn != null:
		await _click_control(chat_btn, 0.3)
		await _wait(0.55)
		await _type_text("Good luck!", 0.075)
		await _wait(0.3)
		await _click_control(game._drawer._send, 0.3)
		await _wait(1.0)
		_mark("chat_sent")
	await _click_control(game._drawer._close_button, 0.3)
	await _wait(0.5)
	if game._drawer.visible:
		await _click_control(game._drawer._close_button, 0.2)
		await _wait(0.3)
	if game._drawer.visible:
		var esc := InputEventKey.new()
		esc.pressed = true
		esc.keycode = KEY_ESCAPE
		root.push_input(esc, true)
		await _wait(0.25)
	_mark("drawer_closed")

# ---------------------------------------------------------------------------
# Strategy: legal, sensible play driven only by the public view
# ---------------------------------------------------------------------------

func _track_log(view) -> void:
	for entry in view.log:
		if entry.id <= _last_log_id:
			continue
		_last_log_id = entry.id
		# Timeline markers for the video edit: every meaningful log beat.
		if entry.kind in ["guard", "baron", "prince", "king", "peek", "reveal", "eliminate", "miss", "tie", "round", "match", "discard"]:
			var detail := ""
			if entry.params.has("rank") and entry.params.get("rank") != null:
				detail = "_r%d" % int(entry.params.get("rank", 0))
			_mark("log_%s%s" % [entry.kind, detail])
		if entry.kind == "peek" and entry.params.has("rank") and entry.params.get("rank") != null:
			var target_id := str(entry.params.get("targetId", ""))
			if target_id != "":
				_known_hands[target_id] = int(entry.params.get("rank", 0))
		elif entry.kind == "draw":
			var drawer_id := str(entry.params.get("playerId", ""))
			if drawer_id != "" and _known_hands.has(drawer_id):
				_known_hands.erase(drawer_id)

func _pick_card_index(view) -> int:
	var hand = view.hand
	if hand.size() < 2:
		return 0
	var r0: int = hand[0].rank
	var r1: int = hand[1].rank
	# Forced Countess rule.
	if r0 == 7 and (r1 == 6 or r1 == 5):
		return 0
	if r1 == 7 and (r0 == 6 or r0 == 5):
		return 1
	# Never open with the Princess when there is another legal card.
	if r0 == 8:
		return 1
	if r1 == 8:
		return 0
	var s0 := _card_score(r0, r1)
	var s1 := _card_score(r1, r0)
	return 0 if s0 >= s1 else 1

func _card_score(rank: int, other: int) -> float:
	match rank:
		1:
			return 5.0
		2:
			return 4.2
		3:
			return 6.0 if other >= 5 else 1.5
		4:
			return 4.6
		5:
			return 3.4
		6:
			return 5.2 if other <= 4 else 2.0
		7:
			return 2.5
		8:
			return 0.0
	return 1.0

func _pick_target(pending) -> String:
	var best := ""
	var best_score := -9999.0
	for pid in pending.targets:
		var tokens := 0
		for player in session.view.players:
			if player.id == pid:
				tokens = player.tokens
		var score := float(tokens)
		if pid == session.self_id:
			score -= 100.0
		if pending.kind == "guard" and _known_hands.has(pid):
			score += 50.0
		if score > best_score:
			best_score = score
			best = pid
	if best == "" and pending.targets.size() > 0:
		best = pending.targets[0]
	return best

func _guard_guess(target: String) -> int:
	var pending = session.view.pending_choice
	if pending == null or pending.named_options.size() == 0:
		return 1
	if _known_hands.has(target) and pending.named_options.has(int(_known_hands[target])):
		return int(_known_hands[target])
	var counts := _remaining_counts()
	var best_rank := int(pending.named_options[0])
	var best_count := -999
	for option in pending.named_options:
		var count := int(counts.get(int(option), 0))
		if count > best_count:
			best_count = count
			best_rank = int(option)
	return best_rank

func _remaining_counts() -> Dictionary:
	var counts := DECK_COMPOSITION.duplicate()
	var view = session.view
	for card in view.hand:
		counts[card.rank] = int(counts.get(card.rank, 0)) - 1
	for player in view.players:
		for card in player.discard_pile:
			counts[card.rank] = int(counts.get(card.rank, 0)) - 1
	for card in view.face_up_removed:
		counts[card.rank] = int(counts.get(card.rank, 0)) - 1
	return counts

# ---------------------------------------------------------------------------
# Synthetic input helpers
# ---------------------------------------------------------------------------

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _push_motion(pos: Vector2, relative: Vector2 = Vector2.ZERO) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = pos
	motion.global_position = pos
	motion.relative = relative
	root.push_input(motion, true)

func _move_to(target: Vector2, duration: float = 0.35) -> void:
	var start := _cursor
	if start.distance_to(target) < 0.5:
		await _wait(0.06)
		return
	var steps := maxi(2, int(duration / 0.016))
	var prev := start
	for i in range(1, steps + 1):
		var t := float(i) / float(steps)
		var eased := 1.0 - pow(1.0 - t, 3.0)
		_cursor = start.lerp(target, eased)
		Input.warp_mouse(_cursor * _scale)
		_push_motion(_cursor, _cursor - prev)
		prev = _cursor
		await create_timer(duration / float(steps)).timeout
	_cursor = target
	Input.warp_mouse(_cursor * _scale)
	_push_motion(_cursor, target - prev)
	await process_frame

func _click_at(pos: Vector2, move_duration: float = 0.35) -> void:
	await _move_to(pos, move_duration)
	await _wait(0.07)
	_push_motion(pos)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = pos
	down.global_position = pos
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(down, true)
	await _wait(0.07)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	root.push_input(up, true)
	await _wait(0.12)

func _click_control(control: Control, move_duration: float = 0.35) -> void:
	if control == null:
		return
	await _click_at(control.get_global_rect().get_center(), move_duration)

func _clear_field() -> void:
	var sel_down := InputEventKey.new()
	sel_down.pressed = true
	sel_down.keycode = KEY_A
	sel_down.meta_pressed = true
	root.push_input(sel_down, true)
	await process_frame
	var sel_up := InputEventKey.new()
	sel_up.pressed = false
	sel_up.keycode = KEY_A
	sel_up.meta_pressed = true
	root.push_input(sel_up, true)
	await process_frame
	var back_down := InputEventKey.new()
	back_down.pressed = true
	back_down.keycode = KEY_BACKSPACE
	root.push_input(back_down, true)
	await process_frame
	var back_up := InputEventKey.new()
	back_up.pressed = false
	back_up.keycode = KEY_BACKSPACE
	root.push_input(back_up, true)
	await process_frame

func _type_text(text: String, per_char: float = 0.1) -> void:
	for i in text.length():
		var ch := text.substr(i, 1)
		var unicode := ch.unicode_at(0)
		var keycode := 0
		if ch == " ":
			keycode = KEY_SPACE
		elif ch == "!":
			keycode = KEY_1
		else:
			keycode = OS.find_keycode_from_string(ch.to_upper())
		var down := InputEventKey.new()
		down.pressed = true
		down.keycode = keycode
		down.unicode = unicode
		root.push_input(down, true)
		await process_frame
		var up := InputEventKey.new()
		up.pressed = false
		up.keycode = keycode
		root.push_input(up, true)
		await create_timer(per_char).timeout
