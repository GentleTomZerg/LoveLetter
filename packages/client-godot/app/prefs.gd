## Persistent client preferences in `user://` (DESIGN.md G11/G13).
##
## One small ConfigFile holds everything that must survive a restart: the
## player's shared display name, the last-used server URL, the server-issued
## playerId that auto-resumes the last seat, the reduced-motion toggle, the
## music / sound-effects switches, and the narration-speed choice.
## `Session` owns an instance; tests inject a temporary path so they never
## touch the real settings file.
extends RefCounted

const DEFAULT_PATH := "user://settings.cfg"

## Narration-speed presets (playback multiplier: >1 faster, <1 slower).
const SPEED_SLOW := 0.6
const SPEED_NORMAL := 1.0
const SPEED_FAST := 1.4
const SPEED_OPTIONS := [SPEED_SLOW, SPEED_NORMAL, SPEED_FAST]

var path: String
var player_name: String = ""
var server_url: String = ""
var player_id: String = ""
var reduced_motion: bool = false
var music_on: bool = true
var sfx_on: bool = true
## Playback multiplier for narrated card moments (see SPEED_OPTIONS).
var narration_speed: float = SPEED_NORMAL
## Manual language override ("en" or "zh"); empty means auto-detect from the OS.
var locale: String = ""

func _init(p_path: String = DEFAULT_PATH) -> void:
	path = p_path
	load_file()

## Read the stored values, keeping defaults when the file is missing or
## unreadable (a first launch simply has no preferences yet).
func load_file() -> void:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return
	player_name = str(config.get_value("client", "player_name", ""))
	server_url = str(config.get_value("client", "server_url", ""))
	player_id = str(config.get_value("client", "player_id", ""))
	reduced_motion = bool(config.get_value("client", "reduced_motion", false))
	music_on = bool(config.get_value("client", "music_on", true))
	sfx_on = bool(config.get_value("client", "sfx_on", true))
	var stored_speed := float(config.get_value("client", "narration_speed", SPEED_NORMAL))
	narration_speed = stored_speed if is_valid_speed(stored_speed) else SPEED_NORMAL
	var stored_locale := str(config.get_value("client", "locale", ""))
	locale = stored_locale if stored_locale == "en" or stored_locale == "zh" else ""

func save() -> void:
	var config := ConfigFile.new()
	config.set_value("client", "player_name", player_name)
	config.set_value("client", "server_url", server_url)
	config.set_value("client", "player_id", player_id)
	config.set_value("client", "reduced_motion", reduced_motion)
	config.set_value("client", "music_on", music_on)
	config.set_value("client", "sfx_on", sfx_on)
	config.set_value("client", "narration_speed", narration_speed)
	config.set_value("client", "locale", locale)
	config.save(path)

func set_player_name(value: String) -> void:
	if player_name == value:
		return
	player_name = value
	save()

func set_server_url(value: String) -> void:
	if server_url == value:
		return
	server_url = value
	save()

func set_player_id(value: String) -> void:
	if player_id == value:
		return
	player_id = value
	save()

## Intentional leave / dead room: forget the seat so the next launch opens Home.
func clear_player_id() -> void:
	if player_id == "":
		return
	player_id = ""
	save()

func set_reduced_motion(value: bool) -> void:
	if reduced_motion == value:
		return
	reduced_motion = value
	save()

func set_music_on(value: bool) -> void:
	if music_on == value:
		return
	music_on = value
	save()

func set_sfx_on(value: bool) -> void:
	if sfx_on == value:
		return
	sfx_on = value
	save()

## Whether `value` is one of the three preset narration speeds.
static func is_valid_speed(value: float) -> bool:
	for option in SPEED_OPTIONS:
		if is_equal_approx(value, option):
			return true
	return false

func set_narration_speed(value: float) -> void:
	if not is_valid_speed(value):
		return
	if is_equal_approx(narration_speed, value):
		return
	narration_speed = value
	save()

func set_locale(value: String) -> void:
	if value != "en" and value != "zh":
		return
	if locale == value:
		return
	locale = value
	save()
