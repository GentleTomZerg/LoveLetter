## App shell: owns the Session, polls it every frame, and shows Home (or the
## room placeholder until ticket 08 adds the Lobby screen).
extends Control

const SessionScript = preload("res://app/session.gd")
const HomeScene = preload("res://screens/home.tscn")
const LobbyScene = preload("res://screens/lobby.tscn")
const Messages = preload("res://game/messages.gd")

var session
var _home: Control
var _lobby: Control

@onready var _room_label: Label = %RoomLabel

func _ready() -> void:
	session = SessionScript.new()
	_home = HomeScene.instantiate()
	add_child(_home)
	_home.bind(session)
	_lobby = LobbyScene.instantiate()
	add_child(_lobby)
	_lobby.bind(session)
	session.changed.connect(_refresh)
	session.start()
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
	_room_label.visible = in_game
	if in_game:
		_room_label.text = Messages.t("en", "game.room", {"code": session.view.room_code})
