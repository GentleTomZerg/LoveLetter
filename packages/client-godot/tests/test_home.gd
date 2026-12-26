extends "res://tests/test_case.gd"

## Home — the "table before the deal" foyer: rose hero, calling-card name,
## seal-chip capacity, wax-seal Create, live open-table rows, four-slot code
## plaque, and the parchment Settings sheet (server URL, reduced motion,
## language).

const HomeScene = preload("res://screens/home.tscn")
const SessionScript = preload("res://app/session.gd")
const Prefs = preload("res://app/prefs.gd")
const Packets = preload("res://net/packets.gd")
const Messages = preload("res://game/messages.gd")
const StubTransport = preload("res://tests/stub_transport.gd")

func _fresh_prefs(label: String) -> Prefs:
	var path := "user://test_home_%s_%d.cfg" % [label, Time.get_ticks_usec()]
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var prefs := Prefs.new(path)
	prefs.set_locale("en")
	return prefs

func _cleanup(prefs: Prefs) -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prefs.path))

func _mount_home(session) -> Control:
	var home = HomeScene.instantiate()
	home.bind(session)
	return home

func _collect_labels(node: Node, out: Array) -> void:
	if node is Label:
		out.append(node.text)
	for child in node.get_children():
		_collect_labels(child, out)

func _labels(node: Node) -> Array:
	var out: Array = []
	_collect_labels(node, out)
	return out

func _open_session(label: String = "render") -> Array:
	var prefs := _fresh_prefs(label)
	var stub := StubTransport.new()
	var session := SessionScript.new(stub, prefs)
	session.start()
	session.poll()
	session.set_player_name("Alice")
	return [session, stub, prefs]

func test_home_scene_reflects_session_state_and_directory() -> void:
	var parts := _open_session("render")
	var session = parts[0]
	var stub: StubTransport = parts[1]
	var prefs: Prefs = parts[2]
	stub.emit_packet(Packets.decode_server(
		'{"type":"roomList","rooms":[{"code":"ABCD","host":"Bob","names":["Bob"],"seated":1,"capacity":3}]}'
	))
	var home := _mount_home(session)
	assert_eq(home.name_edit.text, "Alice")
	assert_false(home.create_button.disabled)
	assert_eq(home.room_list.get_child_count(), 1)
	var row_labels := _labels(home.room_list.get_child(0))
	assert_true(row_labels.has("ABCD"))
	assert_true(row_labels.has("Bob"))
	assert_true(row_labels.has("1/3"))
	assert_true(home.room_list_scroll.visible)
	assert_false(home.no_rooms_label.visible)
	assert_false(home.error_banner.visible)
	assert_true(home.hero != null, "the rose hero is a drawn control")
	# Live directory updates
	stub.emit_packet(Packets.RoomList.new([]))
	assert_eq(home.room_list.get_child_count(), 0)
	assert_true(home.no_rooms_label.visible)
	assert_eq(home.no_rooms_label.text, Messages.t("en", "home.noOpenRooms"))
	assert_false(home.room_list_scroll.visible)
	# Translated error banner + dismiss
	stub.emit_packet(Packets.ErrorPacket.new("room_not_found", {}))
	assert_true(home.error_banner.visible)
	assert_eq(home.error_banner.text, Messages.t_code("en", "room_not_found", {}))
	home.error_banner.pressed.emit()
	assert_false(home.error_banner.visible)
	home.free()
	_cleanup(prefs)

func test_main_scene_is_configured_and_loads() -> void:
	var main_scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	assert_eq(main_scene, "res://main.tscn")
	assert_true(ResourceLoader.exists(main_scene), "main scene must exist")
	assert_true(load(main_scene) is PackedScene, "main scene must load as a PackedScene")

func test_home_capacity_chips_and_create_send_the_selected_capacity() -> void:
	var parts := _open_session("create")
	var session = parts[0]
	var stub: StubTransport = parts[1]
	var prefs: Prefs = parts[2]
	stub.sent.clear()
	var home := _mount_home(session)
	home.capacity_buttons[3].pressed.emit()
	home.create_button.pressed.emit()
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.CreateRoom)
	assert_eq(stub.sent[0].name, "Alice")
	assert_eq(stub.sent[0].capacity, 3)
	home.free()
	_cleanup(prefs)

func test_home_code_plaque_and_open_table_rows_join() -> void:
	var parts := _open_session("join")
	var session = parts[0]
	var stub: StubTransport = parts[1]
	var prefs: Prefs = parts[2]
	var home := _mount_home(session)
	# Typed/pasted code is uppercased, filtered to 4 alphanumerics.
	home.code_entry.text = " kest! "
	assert_eq(home.code_entry.text, "KEST")
	assert_false(home.join_button.disabled)
	stub.sent.clear()
	home.join_button.pressed.emit()
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.JoinRoom)
	assert_eq(stub.sent[0].room_code, "KEST")
	assert_eq(stub.sent[0].name, "Alice")
	# Enter in the code plaque also joins.
	home.code_entry.set_text("hArt")
	stub.sent.clear()
	home.code_entry.submitted.emit(home.code_entry.text)
	assert_eq(stub.sent.size(), 1)
	assert_eq(stub.sent[0].room_code, "HART")
	# Clicking an open-table place card joins that room directly.
	stub.emit_packet(Packets.decode_server(
		'{"type":"roomList","rooms":[{"code":"MOTH","host":"Priya","names":["Priya","Tom"],"seated":2,"capacity":4}]}'
	))
	stub.sent.clear()
	home.room_list.get_child(0).pressed.emit()
	assert_eq(stub.sent.size(), 1)
	assert_true(stub.sent[0] is Packets.JoinRoom)
	assert_eq(stub.sent[0].room_code, "MOTH")
	home.free()
	_cleanup(prefs)

func test_home_settings_sheet_edits_url_motion_and_language() -> void:
	var parts := _open_session("settings")
	var session = parts[0]
	var stub: StubTransport = parts[1]
	var prefs: Prefs = parts[2]
	var home := _mount_home(session)
	home.settings_button.pressed.emit()
	assert_true(home.settings_sheet.visible)
	# Server URL commits on submit/focus loss and normalizes.
	home.settings_sheet._server_edit.text = " localhost:3002 "
	home.settings_sheet._commit_server_url()
	assert_eq(session.server_url, "ws://localhost:3002/ws")
	assert_eq(prefs.server_url, "ws://localhost:3002/ws")
	# Invalid URL surfaces the translated error and keeps the old URL.
	home.settings_sheet._server_edit.text = "ftp://bad"
	home.settings_sheet._commit_server_url()
	assert_eq(session.server_url, "ws://localhost:3002/ws")
	assert_true(session.connection_error.contains("ftp://bad"))
	assert_true(home.error_banner.visible)
	# Reduce motion toggle
	home.settings_sheet._reduced.checked = true
	home.settings_sheet._reduced.toggled.emit(true)
	assert_true(session.reduced_motion)
	assert_false(home.hero.animate)
	# Language row switches locale and re-renders Home chrome.
	home.settings_sheet._lang_zh.pressed.emit()
	assert_eq(session.locale, "zh")
	assert_eq(prefs.locale, "zh")
	assert_eq(home.lang_button.text, "中文")
	assert_eq(home.settings_button.text, Messages.t("zh", "home.settings"))
	home.lang_button.pressed.emit()
	assert_eq(session.locale, "en")
	assert_eq(home.lang_button.text, "EN")
	home.settings_sheet._close.pressed.emit()
	assert_false(home.settings_sheet.visible)
	home.free()
	_cleanup(prefs)

func test_home_settings_sheet_toggles_music_and_sound_effects() -> void:
	var parts := _open_session("sound")
	var session = parts[0]
	var prefs: Prefs = parts[2]
	var home := _mount_home(session)
	home.settings_button.pressed.emit()
	assert_true(home.settings_sheet._music.checked)
	assert_true(home.settings_sheet._sfx.checked)
	home.settings_sheet._music.checked = false
	home.settings_sheet._music.toggled.emit(false)
	assert_false(session.music_on)
	assert_false(prefs.music_on)
	assert_false(home.settings_sheet._music.checked)
	home.settings_sheet._sfx.checked = false
	home.settings_sheet._sfx.toggled.emit(false)
	assert_false(session.sfx_on)
	assert_false(prefs.sfx_on)
	var reloaded := Prefs.new(prefs.path)
	assert_false(reloaded.music_on)
	assert_false(reloaded.sfx_on)
	home.settings_sheet._music.checked = true
	home.settings_sheet._music.toggled.emit(true)
	assert_true(session.music_on)
	assert_true(prefs.music_on)
	home.free()
	_cleanup(prefs)

func test_home_settings_sheet_sets_narration_speed() -> void:
	var parts := _open_session("speed")
	var session = parts[0]
	var prefs: Prefs = parts[2]
	var home := _mount_home(session)
	home.settings_button.pressed.emit()
	assert_true(home.settings_sheet._speed_normal.active)
	assert_false(home.settings_sheet._speed_slow.active)
	home.settings_sheet._speed_slow.pressed.emit()
	assert_true(is_equal_approx(session.narration_speed, Prefs.SPEED_SLOW))
	assert_true(is_equal_approx(prefs.narration_speed, Prefs.SPEED_SLOW))
	assert_true(home.settings_sheet._speed_slow.active)
	assert_false(home.settings_sheet._speed_normal.active)
	home.settings_sheet._speed_fast.pressed.emit()
	assert_true(is_equal_approx(session.narration_speed, Prefs.SPEED_FAST))
	assert_true(home.settings_sheet._speed_fast.active)
	var reloaded := Prefs.new(prefs.path)
	assert_true(is_equal_approx(reloaded.narration_speed, Prefs.SPEED_FAST))
	home.free()
	_cleanup(prefs)

func test_home_room_closed_notice_and_retry() -> void:
	var parts := _open_session("closed")
	var session = parts[0]
	var stub: StubTransport = parts[1]
	var prefs: Prefs = parts[2]
	var home := _mount_home(session)
	assert_false(home.room_closed_overlay.visible)
	stub.emit_packet(Packets.RoomClosed.new("player_left", {"name": "Bob"}))
	assert_true(home.room_closed_overlay.visible)
	assert_true(home.room_closed_label.text.contains("Bob"))
	home.back_home_button.pressed.emit()
	assert_eq(session.room_closed, null)
	assert_false(home.room_closed_overlay.visible)
	# A closed connection shows the status line + Reconnect inscription.
	session.poll()
	stub.emit_disconnect()
	assert_true(home.retry_button.visible)
	assert_eq(home.status_label.text, Messages.t("en", "app.connectionLostDesktop"))
	var before := stub.connect_calls.size()
	home.retry_button.pressed.emit()
	assert_eq(stub.connect_calls.size(), before + 1)
	home.free()
	_cleanup(prefs)

func test_home_zh_copy_renders_on_the_surface() -> void:
	var parts := _open_session("zh")
	var session = parts[0]
	var prefs: Prefs = parts[2]
	var home := _mount_home(session)
	session.set_locale("zh")
	assert_eq(home.create_button.text, "创建房间")
	assert_eq(home.join_button.text, "加入房间")
	assert_eq(home.no_rooms_label.text, Messages.t("zh", "home.noOpenRooms"))
	home.settings_button.pressed.emit()
	assert_eq(home.settings_sheet.visible, true)
	session.set_locale("en")
	assert_eq(home.create_button.text, "Create room")
	home.free()
	_cleanup(prefs)
