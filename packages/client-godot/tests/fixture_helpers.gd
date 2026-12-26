## Shared fixture-loading helpers for the Godot test suites (not a test file).
extends RefCounted

const FIXTURE_DIR := "res://tests/fixtures"

const PROTOCOL_FIXTURE_FILES := [
	"errors-and-close.json",
	"four-player-room.json",
	"reconnect-resume.json",
	"room-directory.json",
	"three-player-room.json",
	"two-player-room.json",
]

const ALL_FIXTURE_FILES := [
	"errors-and-close.json",
	"four-player-room.json",
	"messages-en.json",
	"messages-zh.json",
	"reconnect-resume.json",
	"room-directory.json",
	"three-player-room.json",
	"two-player-room.json",
]


static func load_fixture(file_name: String) -> Dictionary:
	var text := FileAccess.get_file_as_string("%s/%s" % [FIXTURE_DIR, file_name])
	return JSON.parse_string(text) as Dictionary
