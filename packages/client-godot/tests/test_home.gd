extends "res://tests/test_case.gd"

## Ticket 07: the Home scene instantiates, binds to a Session, and reflects its
## state (name, directory, error banner, create action).

const HomeScene = preload("res://screens/home.tscn")
const SessionScript = preload("res://app/session.gd")
const Prefs = preload("res://app/prefs.gd")
const Packets = preload("res://net/packets.gd")
const Messages = preload("res://game/messages.gd")
const StubTransport = preload("res://tests/stub_transport.gd")

func _fresh_prefs(label: String) -> Prefs:
	var path := "user://test_home_%s_%d.cfg" % [label, Time.get_ticks_usec()]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return Prefs.new(path)

func _cleanup(prefs: Prefs) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs.path))

func _mount_home(session) -> Control:
	var home = HomeScene.instantiate()
	home.bind(session)
	return home

func _unmount_home(home: Control) -> void:
	home.free()

func test_home_scene_reflects_session_state_and_directory() -> void:
	var prefs := _fresh_prefs("render")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	session.set_player_name("Alice")
	stub.emit_packet(Packets.decode_server(
		'{"type":"roomList","rooms":[{"code":"ABCD","host":"Bob","names":["Bob"],"seated":1,"capacity":3}]}'
	))
	var home := _mount_home(session)
	assert_eq(home.get_node("%NameEdit").text, "Alice")
	assert_eq(home.get_node("%ServerUrlEdit").text, session.server_url)
	assert_false(home.get_node("%CreateButton").disabled)
	assert_eq(home.get_node("%RoomList").get_child_count(), 1)
	assert_true(home.get_node("%RoomListScroll").visible)
	assert_false(home.get_node("%NoRoomsLabel").visible)
	assert_false(home.get_node("%ErrorBanner").visible)
	stub.emit_packet(Packets.RoomList.new([]))
	assert_eq(home.get_node("%RoomList").get_child_count(), 0)
	assert_true(home.get_node("%NoRoomsLabel").visible)
	assert_false(home.get_node("%RoomListScroll").visible)
	stub.emit_packet(Packets.ErrorPacket.new("room_not_found", {}))
	assert_true(home.get_node("%ErrorBanner").visible)
	assert_eq(home.get_node("%ErrorBanner").text, Messages.t_code("en", "room_not_found", {}))
	_unmount_home(home)
	_cleanup(prefs)

func test_main_scene_is_configured_and_loads() -> void:
	var main_scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	assert_eq(main_scene, "res://main.tscn")
	assert_true(ResourceLoader.exists(main_scene), "main scene must exist")
	assert_true(load(main_scene) is PackedScene, "main scene must load as a PackedScene")

func test_home_create_button_sends_the_selected_capacity() -> void:
	var prefs := _fresh_prefs("create")
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	session.set_player_name("Alice")
	stub.sent.clear()
	var home := _mount_home(session)
	var capacity: OptionButton = home.get_node("%CapacityOption")
	capacity.select(1) # "3"
	home.get_node("%CreateButton").pressed.emit()
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.CreateRoom)
	assert_eq(stub.sent[0].name, "Alice")
	assert_eq(stub.sent[0].capacity, 3)
	_unmount_home(home)
	_cleanup(prefs)
