extends SceneTree

const SessionScript = preload("res://app/session.gd")
const Prefs = preload("res://app/prefs.gd")
const Packets = preload("res://net/packets.gd")
const View = preload("res://game/view.gd")

var session
var started_ms := 0
var sent_choice_key := ""
var reconnect_done := false
var saw_round_end := false
var saw_chat := false
var rounds_seen := 0
var last_phase := ""
var last_action_at := 0

func _initialize() -> void:
	_run()

func _log(msg: String) -> void:
	print("[playtest] ", msg)

func _run() -> void:
	started_ms = Time.get_ticks_msec()
	var prefs_path := "user://playtest_%d.cfg" % Time.get_ticks_usec()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs_path))
	var prefs := Prefs.new(prefs_path)
	prefs.set_server_url("ws://localhost:3001/ws")
	session = SessionScript.new(null, prefs)
	session.start()
	if not await _wait_until(func(): return session.status == "open", 10000, "connect open"):
		return
	_log("connected")
	session.set_player_name("GodotPlaytest")
	# Room directory request should have returned (possibly empty).
	_log("rooms=%d" % session.rooms.size())
	if not session.create_room(2):
		_log("FAIL create_room send")
		_quit(1)
		return
	if not await _wait_until(func(): return session.view != null and session.view.phase == "lobby", 10000, "lobby"):
		return
	_log("created room %s" % session.view.room_code)
	if not session.start_with_robots():
		_log("FAIL start_with_robots")
		_quit(1)
		return
	if not await _wait_until(func(): return session.view != null and session.view.phase == "round", 10000, "round start"):
		return
	_log("round 1 started; hand=%d deck=%d" % [session.view.hand.size(), session.view.deck_count])
	session.send_chat("hello from godot playtest")
	var last_tick := Time.get_ticks_msec()
	var drop_planned := false
	while Time.get_ticks_msec() - started_ms < 600000:
		session.poll()
		if session.chat.size() > 0:
			saw_chat = true
		var view = session.view
		if view != null:
			if view.phase != last_phase:
				last_phase = view.phase
				_log("phase=%s round=%d tokens=%s" % [view.phase, view.round_number, str(_tokens(view))])
			if view.phase == "round":
				rounds_seen = maxi(rounds_seen, view.round_number)
				if view.pending_choice != null and view.pending_choice.player_id == session.self_id:
					var key := "%s|%s|%s" % [view.pending_choice.kind, str(view.pending_choice.targets), str(view.pending_choice.named_options)]
					if key != sent_choice_key:
						sent_choice_key = key
						var target: String = str(view.pending_choice.targets[0])
						var choice := {"kind": view.pending_choice.kind, "targetPlayerId": target}
						if view.pending_choice.kind == "guard":
							choice["namedRank"] = view.pending_choice.named_options[0]
						session.send_choice(choice)
				elif view.pending_choice == null and view.current_turn == session.self_id:
					sent_choice_key = ""
					if view.hand.size() > 0 and Time.get_ticks_msec() - last_tick > 120:
						last_tick = Time.get_ticks_msec()
						var which := _choose_card(view.hand)
						session.play_card(which)
				else:
					sent_choice_key = ""
				# Plan one mid-match grace reconnect after the first human play.
				if not reconnect_done and view.round_number >= 1 and view.deck_count <= 12 and view.log.size() > 4:
					reconnect_done = true
					_log("simulating socket drop for grace reconnect")
					if session._transport._ws != null:
						session._transport._ws.close(1001)
			elif view.phase == "roundEnded":
				saw_round_end = true
				if Time.get_ticks_msec() - last_tick > 200:
					last_tick = Time.get_ticks_msec()
					session.next_round()
			elif view.phase == "matchEnded":
				_log("MATCH ENDED winner=%s tokens=%s" % [str(view.match_winner_id), str(_tokens(view))])
				_log("chat_ok=%s round_ends=%s reconnect_done=%s rounds=%d" % [str(saw_chat), str(saw_round_end), str(reconnect_done), rounds_seen])
				if not saw_chat or not saw_round_end or not reconnect_done:
					_log("FAIL missing playtest coverage")
					_quit(1)
					return
				# Leave clears identity and returns Home.
				session.leave()
				if not await _wait_until(func(): return session.view == null and session.status == "open", 10000, "leave home"):
					return
				_log("left match cleanly; identity cleared=%s" % str(session._prefs.player_id == ""))
				if session._prefs.player_id != "":
					_quit(1)
					return
				_log("PASS full match vs robots, chat, reconnect, leave")
				_quit(0)
				return
		if session.reconnecting:
			pass
		await process_frame
	_log("FAIL timeout at phase=%s round=%d" % [last_phase, rounds_seen])
	_quit(1)

func _choose_card(hand: Array) -> int:
	# Forced Countess rule: if holding Countess + King/Prince, play Countess.
	var countess := -1
	var has_forced_partner := false
	for i in hand.size():
		var rank: int = hand[i].rank
		if rank == 7:
			countess = i
		if rank == 5 or rank == 6:
			has_forced_partner = true
	if countess != -1 and has_forced_partner:
		return countess
	return 0

func _tokens(view) -> Array:
	var out: Array = []
	for p in view.players:
		out.append("%s:%d" % [p.name, p.tokens])
	return out

func _wait_until(cond: Callable, timeout_ms: int, label: String) -> bool:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < timeout_ms:
		if session != null:
			session.poll()
		if cond.call():
			return true
		await process_frame
	_log("timeout waiting for %s" % label)
	_quit(1)
	return false

func _quit(code: int) -> void:
	quit(code)
