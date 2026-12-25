## App shell: owns the Session, polls it every frame, and shows Home (or the
## room placeholder until ticket 08 adds the Lobby screen).
extends Control

const SessionScript = preload("res://app/session.gd")
const HomeScene = preload("res://screens/home.tscn")
const Messages = preload("res://game/messages.gd")

var session
var _home: Control

@onready var _room_label: Label = %RoomLabel

func _ready() -> void:
	session = SessionScript.new()
	_home = HomeScene.instantiate()
	add_child(_home)
	_home.bind(session)
	session.changed.connect(_refresh)
	session.start()
	_refresh()

func _process(_delta: float) -> void:
	if session != null:
		session.poll()

func _refresh() -> void:
	if session == null or _home == null:
		return
	var in_room: bool = session.view != null
	_home.visible = not in_room
	_room_label.visible = in_room
	if in_room:
		_room_label.text = Messages.t("en", "lobby.room", {"code": session.view.room_code})
