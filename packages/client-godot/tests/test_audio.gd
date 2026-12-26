extends "res://tests/test_case.gd"

## Audio (DESIGN.md G32): chosen cue files load, story moments and verdicts map
## to the chosen cues, the Audio manager honours the session's music/SFX
## switches, preferences persist, and Game forwards moments/verdicts to audio.

const AudioScript = preload("res://app/audio.gd")
const SessionScript = preload("res://app/session.gd")
const Prefs = preload("res://app/prefs.gd")
const StubTransport = preload("res://tests/stub_transport.gd")
const Packets = preload("res://net/packets.gd")
const GameScene = preload("res://screens/game.tscn")
const Moments = preload("res://game/moments.gd")
const View = preload("res://game/view.gd")

class FakeAudio:
	var moments: Array[String] = []
	var verdicts: Array[String] = []

	func play_moment(kind: String) -> bool:
		moments.append(kind)
		return true

	func play_verdict(phase: String, self_won: bool) -> bool:
		verdicts.append("%s:%s" % [phase, str(self_won)])
		return true

	func stop_cues() -> void:
		pass

func _fresh_prefs(label: String) -> Prefs:
	var path := "user://test_audio_%s_%d.cfg" % [label, Time.get_ticks_usec()]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var prefs := Prefs.new(path)
	prefs.set_locale("en")
	return prefs

func _cleanup(prefs: Prefs) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs.path))

func _round_view(over: Dictionary = {}) -> Dictionary:
	var d := {
		"phase": "round",
		"roomCode": "ABCD",
		"capacity": 2,
		"tokenTarget": 7,
		"roundNumber": 1,
		"players": [
			{
				"id": "p0", "name": "Alice", "robot": false, "tokens": 2,
				"out": false, "protected": false, "discardPile": [], "handCount": 2,
			},
			{
				"id": "p1", "name": "Bob", "robot": true, "tokens": 1,
				"out": false, "protected": false, "discardPile": [], "handCount": 2,
			},
		],
		"currentTurn": "p0",
		"pendingChoice": null,
		"deckCount": 10,
		"burnedCount": 1,
		"faceUpRemoved": [],
		"roundWinnerIds": [],
		"matchWinnerId": null,
		"hand": [{"rank": 1, "name": "Guard"}, {"rank": 4, "name": "Handmaid"}],
		"log": [],
		"logSeq": 0,
		"roster": {"p0": "Alice", "p1": "Bob"},
	}
	for key in over:
		d[key] = over[key]
	return d

func _mount_game(label: String) -> Array:
	var prefs := _fresh_prefs(label)
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	stub.emit_packet(Packets.Hello.new("p0", "ABCD"))
	stub.emit_packet(Packets.Snapshot.new(_round_view(), 0, []))
	var audio := FakeAudio.new()
	var game = GameScene.instantiate()
	game.bind(session, audio)
	return [game, session, prefs, audio]

func test_chosen_audio_tables_cover_files_that_exist_and_load() -> void:
	assert_true(ResourceLoader.exists(AudioScript.MUSIC_FILE), "missing theme %s" % AudioScript.MUSIC_FILE)
	var music := load(AudioScript.MUSIC_FILE) as AudioStream
	assert_true(music != null, "theme must load as an AudioStream")
	if music != null:
		assert_true(music.get_length() > 30.0, "theme must be a real loop")
	for cue in AudioScript.CUE_FILES:
		var path: String = AudioScript.CUE_FILES[cue]
		assert_true(ResourceLoader.exists(path), "missing cue asset for %s: %s" % [cue, path])
		var stream := load(path) as AudioStream
		assert_true(stream != null, "cue %s must load as an AudioStream" % cue)
		if stream != null:
			assert_true(stream.get_length() > 0.05, "cue %s is silent/empty" % cue)

func test_story_moments_map_to_the_chosen_cues() -> void:
	var expected := {
		"draw": "draw",
		"play": "play",
		"prince": "play",
		"king": "play",
		"discard": "discard",
		"peek": "reveal",
		"guard": "reveal",
		"baron": "reveal",
		"reveal": "reveal",
		"eliminate": "out",
	}
	assert_eq(AudioScript.MOMENT_CUES.size(), expected.size())
	for kind in expected:
		assert_eq(AudioScript.MOMENT_CUES.get(kind, ""), expected[kind], "moment %s" % kind)
		assert_true(AudioScript.CUE_FILES.has(expected[kind]), "cue exists for %s" % kind)
	for silent in ["line", "round", "match"]:
		assert_false(AudioScript.MOMENT_CUES.has(silent), "%s is handled outside moment cues" % silent)

func test_verdict_cues_pick_win_or_lose_relative_to_self() -> void:
	assert_eq(AudioScript.cue_for_verdict("roundEnded", true), "round_win")
	assert_eq(AudioScript.cue_for_verdict("roundEnded", false), "round_lose")
	assert_eq(AudioScript.cue_for_verdict("matchEnded", true), "match_win")
	assert_eq(AudioScript.cue_for_verdict("matchEnded", false), "match_lose")
	assert_eq(AudioScript.cue_for_verdict("round", true), "")
	assert_eq(AudioScript.cue_for_verdict("lobby", false), "")

func test_audio_manager_plays_known_cues_and_honours_the_sfx_switch() -> void:
	var audio = AudioScript.new()
	var heard: Array = []
	audio.cue_played.connect(func(cue_id: String): heard.append(cue_id))
	assert_true(audio.play_moment("draw"))
	assert_true(audio.play_moment("eliminate"))
	assert_false(audio.play_moment("line"), "silent moments ask for no cue")
	assert_false(audio.play_cue("no_such_cue"))
	assert_eq(heard, ["draw", "out"])
	audio.sfx_enabled = false
	assert_false(audio.play_moment("play"))
	assert_false(audio.play_cue("reveal"))
	assert_eq(heard, ["draw", "out"], "disabled SFX stays silent")
	audio.sfx_enabled = true
	assert_true(audio.play_verdict("roundEnded", true))
	assert_true(audio.play_verdict("roundEnded", false))
	assert_true(audio.play_verdict("matchEnded", true))
	assert_true(audio.play_verdict("matchEnded", false))
	assert_eq(heard.slice(2), ["round_win", "round_lose", "match_win", "match_lose"])
	audio.free()

func test_audio_follows_session_toggles_and_persists_preferences() -> void:
	var prefs := _fresh_prefs("toggle")
	var session := SessionScript.new(StubTransport.new(), prefs)
	var audio = AudioScript.new()
	audio.bind(session)
	assert_true(audio.music_enabled)
	assert_true(audio.sfx_enabled)
	var heard: Array = []
	audio.cue_played.connect(func(cue_id: String): heard.append(cue_id))
	session.set_music_on(false)
	assert_false(audio.music_enabled)
	assert_false(prefs.music_on)
	session.set_sfx_on(false)
	assert_false(audio.sfx_enabled)
	assert_false(prefs.sfx_on)
	assert_false(audio.play_moment("draw"))
	assert_eq(heard, [])
	session.set_sfx_on(true)
	assert_true(audio.sfx_enabled)
	assert_true(audio.play_moment("draw"))
	assert_eq(heard, ["draw"])
	var reloaded := Prefs.new(prefs.path)
	assert_false(reloaded.music_on, "music off persisted")
	assert_true(reloaded.sfx_on, "sfx on persisted")
	var session2 := SessionScript.new(StubTransport.new(), reloaded)
	assert_false(session2.music_on)
	assert_true(session2.sfx_on)
	audio.bind(null)
	audio.free()
	_cleanup(prefs)

func test_game_forwards_moments_to_audio_and_silences_actions_under_reduce_motion() -> void:
	var parts := _mount_game("moment")
	var game = parts[0]
	var session = parts[1]
	var prefs: Prefs = parts[2]
	var audio: FakeAudio = parts[3]
	game._on_moment_started(Moments.Moment.new("draw", []))
	game._on_moment_started(Moments.Moment.new("eliminate", []))
	assert_eq(audio.moments, ["draw", "eliminate"])
	session.set_reduced_motion(true)
	game._on_moment_started(Moments.Moment.new("reveal", []))
	assert_eq(audio.moments, ["draw", "eliminate"], "reduce motion suppresses action cues")
	game._refresh_overlays(View.view_from_dict(_round_view({"phase": "roundEnded", "roundWinnerIds": ["p0"]})))
	assert_eq(audio.verdicts, ["roundEnded:true"], "verdict stings still play under reduce motion")
	game.free()
	_cleanup(prefs)

func test_game_plays_round_and_match_verdict_stings_once_per_result() -> void:
	var parts := _mount_game("verdict")
	var game = parts[0]
	var prefs: Prefs = parts[2]
	var audio: FakeAudio = parts[3]
	var round_lost := View.view_from_dict(_round_view({"phase": "roundEnded", "roundWinnerIds": ["p1"]}))
	game._refresh_overlays(round_lost)
	game._refresh_overlays(round_lost)
	assert_eq(audio.verdicts, ["roundEnded:false"], "no replay while the verdict stays up")
	# Next round clears the key, so the next verdict plays again.
	game._refresh_overlays(View.view_from_dict(_round_view({"phase": "round", "roundNumber": 2})))
	game._refresh_overlays(View.view_from_dict(_round_view({
		"phase": "roundEnded", "roundNumber": 2, "roundWinnerIds": ["p0"],
	})))
	assert_eq(audio.verdicts, ["roundEnded:false", "roundEnded:true"])
	var match_won := View.view_from_dict(_round_view({"phase": "matchEnded", "matchWinnerId": "p0"}))
	game._refresh_overlays(match_won)
	game._refresh_overlays(match_won)
	assert_eq(audio.verdicts, ["roundEnded:false", "roundEnded:true", "matchEnded:true"])
	game._refresh_overlays(View.view_from_dict(_round_view({"phase": "lobby"})))
	game._refresh_overlays(View.view_from_dict(_round_view({"phase": "matchEnded", "matchWinnerId": "p1"})))
	assert_eq(audio.verdicts.back(), "matchEnded:false")
	assert_eq(audio.verdicts.count("matchEnded:false"), 1)
	game.free()
	_cleanup(prefs)
