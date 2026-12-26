## THROWAWAY PROTOTYPE — Home / Lobby / Table topology / Chat drawer / Overlays
## redesign, with English and Simplified Chinese on every surface.
##
## Run:
##   godot --path packages/client-godot res://prototype/redesign_prototype.tscn
## Keys:
##   1-4 surfaces (Home / Lobby / Table / Overlays)   ←/→ variant
##   L locale EN/中文     P players 2/3/4 (Home: capacity)   H hero art (Home)
##   C drawer (closed → Chronicle → Chat)   T drawer tab
##   G Guard fan (Table)  R overlay kind (Overlays)
##   S settings sheet (Home)   Esc close
## Mouse: click tabs/chips/rooms/controls; click a seat to move the turn light.
extends Control

const Backdrop = preload("res://theme/court_backdrop.gd")
const Chrome = preload("res://prototype/redesign_chrome.gd")
const Home = preload("res://prototype/redesign_home.gd")
const Lobby = preload("res://prototype/redesign_lobby.gd")
const Table = preload("res://prototype/redesign_table.gd")
const Overlays = preload("res://prototype/redesign_overlays.gd")

const SURFACES := ["home", "lobby", "table", "overlays"]
const VARIANT_COUNTS := {"home": 3, "lobby": 2, "table": 2, "overlays": 2}

var locale := "en"
var surface := "home"
var surface_variants := {"home": 0, "lobby": 0, "table": 0, "overlays": 0}
var players := 2
var capacity := 2
var drawer := 0
var guard := false
var overlay_kind := "round"
var turn_id := "wren"
var hover := Vector2(-99999, -99999)
var settings_open := false
var code_input := "KEST"
var hero := 0

var _screens: Dictionary = {}
var _chrome: Control = null
var _shot_path := ""
var _shot_window := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := Backdrop.new()
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scripts := {"home": Home, "lobby": Lobby, "table": Table, "overlays": Overlays}
	for key in SURFACES:
		var screen: Control = scripts[key].new()
		screen.app = self
		add_child(screen)
		screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_screens[key] = screen
	_chrome = Chrome.new()
	_chrome.app = self
	add_child(_chrome)
	_chrome.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parse_args()
	_apply_visibility()
	call_deferred("_capture_if_requested")
	print("Redesign prototype ready — 1-4 surface · ←/→ variant · L 中文/EN · P players · C drawer · G guard · R overlay · S settings · H hero")

func _parse_args() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--surface="):
			surface = arg.split("=")[1].to_lower()
	for arg in args:
		if arg.begins_with("--variant="):
			surface_variants[surface] = int(arg.split("=")[1])
		elif arg.begins_with("--players="):
			players = int(arg.split("=")[1])
		elif arg.begins_with("--capacity="):
			capacity = int(arg.split("=")[1])
		elif arg.begins_with("--locale="):
			locale = arg.split("=")[1].to_lower()
		elif arg.begins_with("--drawer="):
			drawer = int(arg.split("=")[1])
		elif arg == "--guard":
			guard = true
		elif arg.begins_with("--overlay="):
			overlay_kind = arg.split("=")[1].to_lower()
		elif arg.begins_with("--turn="):
			turn_id = arg.split("=")[1]
		elif arg.begins_with("--hero="):
			hero = int(arg.split("=")[1])
		elif arg.begins_with("--hover="):
			var xy := arg.split("=")[1].split(",")
			if xy.size() == 2:
				hover = Vector2(float(xy[0]), float(xy[1]))
		elif arg.begins_with("--shot="):
			_shot_path = arg.split("=")[1]
		elif arg == "--shot-1080":
			_shot_window = true
		elif arg == "--settings":
			settings_open = true

func _capture_if_requested() -> void:
	if _shot_path == "":
		return
	if _shot_window:
		get_window().size = Vector2i(1920, 1080)
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_shot_path)
	print("shot saved: %s %s" % [_shot_path, str(img.get_size())])
	get_tree().quit()

func variant() -> int:
	return int(surface_variants[surface])

func variant_of(key: String) -> int:
	return int(surface_variants.get(key, 0))

func variant_count() -> int:
	return int(VARIANT_COUNTS.get(surface, 1))

func toggle_locale() -> void:
	locale = "zh" if locale == "en" else "en"

func _apply_visibility() -> void:
	for key in SURFACES:
		var screen: Control = _screens[key]
		screen.visible = key == surface
		screen.queue_redraw()
	if _chrome != null:
		_chrome.queue_redraw()

func _set_surface(s: String) -> void:
	surface = s
	drawer = 0
	settings_open = false
	_apply_visibility()

func _cycle_variant(step: int) -> void:
	var n := variant_count()
	surface_variants[surface] = posmod(int(surface_variants[surface]) + step, n)
	drawer = 0
	settings_open = false
	_apply_visibility()

func _cycle_drawer() -> void:
	if surface == "lobby":
		drawer = 0 if drawer > 0 else 2
	elif surface == "table":
		if drawer == 0:
			drawer = 1
		elif drawer == 1:
			drawer = 2
		else:
			drawer = 0
	else:
		return
	settings_open = false

func _switch_tab() -> void:
	if surface == "table" and drawer > 0:
		drawer = 1 if drawer == 2 else 2

func _cycle_overlay() -> void:
	var kinds := ["round", "match", "leave"]
	overlay_kind = kinds[posmod(kinds.find(overlay_kind) + 1, kinds.size())]

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key: InputEventKey = event
	if not key.pressed or key.echo:
		return
	var handled := true
	match key.keycode:
		KEY_1:
			_set_surface("home")
		KEY_2:
			_set_surface("lobby")
		KEY_3:
			_set_surface("table")
		KEY_4:
			_set_surface("overlays")
		KEY_LEFT:
			_cycle_variant(-1)
		KEY_RIGHT:
			_cycle_variant(1)
		KEY_H:
			if surface == "home":
				hero = posmod(hero + 1, 3)
		KEY_L:
			toggle_locale()
		KEY_P:
			if surface == "home":
				capacity = 2 + posmod(capacity - 2 + 1, 3)
			else:
				players = 2 + posmod(players - 2 + 1, 3)
		KEY_C:
			if surface == "lobby" or surface == "table":
				_cycle_drawer()
		KEY_T:
			_switch_tab()
		KEY_G:
			if surface == "table":
				guard = not guard
		KEY_R:
			if surface == "overlays":
				_cycle_overlay()
		KEY_S:
			if surface == "home":
				settings_open = not settings_open
		KEY_ESCAPE:
			if settings_open:
				settings_open = false
			elif drawer > 0:
				drawer = 0
		_:
			handled = false
	if handled:
		queue_redraw()
		if _chrome != null:
			_chrome.queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		hover = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		hover = event.position
		_handle_click(event.position)

func _handle_click(pos: Vector2) -> bool:
	var screen: Control = _screens[surface]
	if settings_open:
		return screen.handle_click(pos)
	if _chrome != null and _chrome.hits is Dictionary:
		for key in _chrome.hits.keys():
			if (_chrome.hits[key] as Rect2).has_point(pos):
				var action: String = str(key)
				if action.begins_with("surface:"):
					_set_surface(action.substr(8))
				elif action == "variant":
					_cycle_variant(1)
				elif action == "hero":
					hero = posmod(hero + 1, 3)
				elif action == "lang":
					toggle_locale()
				return true
	return screen.handle_click(pos)
