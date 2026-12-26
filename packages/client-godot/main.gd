## App shell: owns the Session, polls it every frame, and routes Home →
## Lobby → Game from the folded view phase.
extends Control

const SessionScript = preload("res://app/session.gd")
const AudioScript = preload("res://app/audio.gd")
const HomeScene = preload("res://screens/home.tscn")
const LobbyScene = preload("res://screens/lobby.tscn")
const GameScene = preload("res://screens/game.tscn")

var session
var audio
var _home: Control
var _lobby: Control
var _game: Control

func _ready() -> void:
	if not Engine.is_editor_hint():
		get_window().title = "Love Letter"
		get_window().min_size = Vector2i(960, 540)
	session = SessionScript.new()
	audio = AudioScript.new()
	audio.name = "Audio"
	add_child(audio)
	audio.bind(session)
	_home = HomeScene.instantiate()
	add_child(_home)
	_home.bind(session)
	_lobby = LobbyScene.instantiate()
	add_child(_lobby)
	_lobby.bind(session)
	_game = GameScene.instantiate()
	add_child(_game)
	_game.bind(session, audio)
	session.changed.connect(_refresh)
	session.start()
	audio.start_music()
	_refresh()

func _process(_delta: float) -> void:
	if session != null:
		session.poll()

func _refresh() -> void:
	if session == null or _home == null:
		return
	var has_view: bool = session.view != null
	var in_lobby: bool = has_view and session.view.phase == "lobby"
	var in_game: bool = has_view and not in_lobby
	_home.visible = not has_view
	_lobby.visible = in_lobby
	_game.visible = in_game
