## Audio manager for the Godot client (DESIGN.md G32): one looping medieval
## theme plus short CC0 sound cues mapped to story moments and verdicts.
##
## A plain Node the app shell (`main.gd`) owns and passes to `Game`. On/off
## preferences live on `Session` (persisted in `Prefs`); `bind()` follows
## `session.changed` so toggles in the Settings sheet take effect immediately.
## Cue decisions are pure static lookups (`MOMENT_CUES`, `cue_for_verdict`) so
## headless tests can assert the mapping without an audio device; `play_cue`
## emits `cue_played` (and skips actual playback outside the scene tree).
extends Node

signal cue_played(cue_id: String)

const MUSIC_FILE := "res://assets/audio/music/minstrel-dance.mp3"
const MUSIC_VOLUME_DB := -14.0
const SFX_VOLUME_DB := -4.0
const SFX_VOICES := 6

## Chosen CC0 cue files (auditioned in `prototype/audio_prototype.tscn`).
const CUE_FILES := {
	"draw": "res://assets/audio/sfx/card-slide-1.ogg",
	"play": "res://assets/audio/sfx/card-place-1.ogg",
	"discard": "res://assets/audio/sfx/card-shove-2.ogg",
	"reveal": "res://assets/audio/sfx/bell-ding-1.mp3",
	"out": "res://assets/audio/sfx/heavy-bell-002.ogg",
	"round_win": "res://assets/audio/sfx/jingle-steel-01.ogg",
	"round_lose": "res://assets/audio/sfx/lose-game-short.ogg",
	"match_win": "res://assets/audio/sfx/victory-theme.mp3",
	"match_lose": "res://assets/audio/sfx/defeat-theme.mp3",
}

## Story moment kind -> cue id. Every narrated card beat gets one sound;
## targeting plays accent the reveal, Prince/King remain card plays, and
## `line` moments plus the verdict banners stay silent here (the verdict
## overlays own the round/match stings).
const MOMENT_CUES := {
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

var session = null
## Effective switches (follow the bound Session; default on).
var music_enabled := true
var sfx_enabled := true

var music_player: AudioStreamPlayer
var sfx_players: Array[AudioStreamPlayer] = []

var _stream_cache: Dictionary = {}
var _sfx_next := 0
var _music_wanted := false
var _last_music_on := true
var _last_sfx_on := true

func _ready() -> void:
	_ensure_players()
	_sync_music()

## Follow a Session's music_on / sfx_on flags. Rebinding disconnects the old
## session; passing null leaves the local defaults (on).
func bind(p_session) -> void:
	if session != null and session.changed.is_connected(_on_session_changed):
		session.changed.disconnect(_on_session_changed)
	session = p_session
	if session == null:
		music_enabled = true
		sfx_enabled = true
	else:
		music_enabled = bool(session.music_on)
		sfx_enabled = bool(session.sfx_on)
		session.changed.connect(_on_session_changed)
	_last_music_on = music_enabled
	_last_sfx_on = sfx_enabled
	_sync_music()

func _on_session_changed() -> void:
	if session == null:
		return
	var music_now: bool = bool(session.music_on)
	var sfx_now: bool = bool(session.sfx_on)
	if music_now == _last_music_on and sfx_now == _last_sfx_on:
		return
	_last_music_on = music_now
	_last_sfx_on = sfx_now
	music_enabled = music_now
	sfx_enabled = sfx_now
	_sync_music()

## Begin the looping theme once the app shell is ready.
func start_music() -> void:
	_ensure_players()
	_music_wanted = true
	_sync_music()

func stop_music() -> void:
	_music_wanted = false
	if music_player != null:
		music_player.stop()

## Silence any cue still ringing (e.g. a long verdict sting when the next round
## starts or the room is left).
func stop_cues() -> void:
	for player in sfx_players:
		if player.playing:
			player.stop()

func _sync_music() -> void:
	if music_player == null or not _music_wanted or not is_inside_tree():
		return
	if not music_enabled:
		if music_player.playing and not music_player.stream_paused:
			music_player.stream_paused = true
		return
	if not music_player.playing:
		var stream := _stream(MUSIC_FILE, true)
		if stream == null:
			return
		music_player.stream = stream
		music_player.stream_paused = false
		music_player.play()
	elif music_player.stream_paused:
		music_player.stream_paused = false

## Play one cue by id. Honours `sfx_enabled`; unknown ids and disabled SFX are
## silent no-ops returning false.
func play_cue(cue_id: String) -> bool:
	if not sfx_enabled:
		return false
	var path := str(CUE_FILES.get(cue_id, ""))
	if path == "":
		return false
	var stream := _stream(path, false)
	if stream == null:
		return false
	_ensure_players()
	var chosen: AudioStreamPlayer = null
	for player in sfx_players:
		if not player.playing:
			chosen = player
			break
	if chosen == null:
		chosen = sfx_players[_sfx_next]
		_sfx_next = (_sfx_next + 1) % sfx_players.size()
		chosen.stop()
	chosen.stream = stream
	if chosen.is_inside_tree():
		chosen.play()
	cue_played.emit(cue_id)
	return true

## Play the cue mapped to a story moment kind ("" for silent beats).
func play_moment(kind: String) -> bool:
	return play_cue(str(MOMENT_CUES.get(kind, "")))

## Play the verdict sting for a round or match overlay, relative to the viewer.
func play_verdict(phase: String, self_won: bool) -> bool:
	return play_cue(cue_for_verdict(phase, self_won))

static func cue_for_verdict(phase: String, self_won: bool) -> String:
	match phase:
		"roundEnded":
			return "round_win" if self_won else "round_lose"
		"matchEnded":
			return "match_win" if self_won else "match_lose"
		_:
			return ""

func _ensure_players() -> void:
	if music_player == null:
		music_player = AudioStreamPlayer.new()
		music_player.name = "Music"
		music_player.volume_db = MUSIC_VOLUME_DB
		add_child(music_player)
	if sfx_players.is_empty():
		for i in SFX_VOICES:
			var player := AudioStreamPlayer.new()
			player.name = "Sfx%d" % i
			player.volume_db = SFX_VOLUME_DB
			add_child(player)
			sfx_players.append(player)

func _stream(path: String, loop: bool) -> AudioStream:
	var key := "%s|%s" % [path, str(loop)]
	if not _stream_cache.has(key):
		var stream: AudioStream = null
		if ResourceLoader.exists(path):
			stream = load(path) as AudioStream
		if stream != null:
			if stream is AudioStreamMP3:
				stream.loop = loop
			elif stream is AudioStreamOggVorbis:
				stream.loop = loop
		_stream_cache[key] = stream
	return _stream_cache[key]
