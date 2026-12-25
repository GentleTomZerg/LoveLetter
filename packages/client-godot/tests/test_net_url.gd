extends "res://tests/test_case.gd"

## Ticket 02: Net URL normalization/validation and its closed-socket error
## behaviour (the WebSocket round-trip itself is covered end-to-end by the
## real-server fixture capture).

const NetScript = preload("res://net/net.gd")
const Packets = preload("res://net/packets.gd")

func test_blank_url_defaults_to_the_local_server() -> void:
	assert_eq(NetScript.DEFAULT_URL, "ws://localhost:3001/ws")
	assert_eq(NetScript.normalize_url(""), "ws://localhost:3001/ws")
	assert_eq(NetScript.normalize_url("   "), "ws://localhost:3001/ws")

func test_bare_hosts_get_ws_and_the_ws_path() -> void:
	assert_eq(NetScript.normalize_url("localhost:3001"), "ws://localhost:3001/ws")
	assert_eq(NetScript.normalize_url("127.0.0.1:3001/ws"), "ws://127.0.0.1:3001/ws")
	assert_eq(NetScript.normalize_url("ws://localhost:3001"), "ws://localhost:3001/ws")
	assert_eq(NetScript.normalize_url("ws://localhost:3001/"), "ws://localhost:3001/ws")
	assert_eq(NetScript.normalize_url("  ws://localhost:3001/ws  "), "ws://localhost:3001/ws")

func test_wss_and_pasted_http_tunnel_links_are_accepted() -> void:
	assert_eq(NetScript.normalize_url("wss://example.trycloudflare.com/ws"), "wss://example.trycloudflare.com/ws")
	assert_eq(NetScript.normalize_url("https://example.trycloudflare.com"), "wss://example.trycloudflare.com/ws")
	assert_eq(NetScript.normalize_url("http://127.0.0.1:3001"), "ws://127.0.0.1:3001/ws")
	assert_eq(NetScript.normalize_url("[::1]:3001"), "ws://[::1]:3001/ws")
	assert_eq(NetScript.normalize_url("wss://[2001:db8::1]/ws"), "wss://[2001:db8::1]/ws")

func test_unusable_urls_are_rejected() -> void:
	var bad_urls := [
		"ftp://example.com",
		"ws://",
		"ws://host:abc",
		"ws://host:99999",
		"ws://host with space",
		"just some text",
		"://host",
		"ws://:3001",
		"ws://[::1",
		"ws://[::1]:abc",
		"ws://[::1]:70000",
		"ws://[::1]junk",
	]
	for bad in bad_urls:
		assert_eq(NetScript.normalize_url(bad), "", "expected invalid: %s" % bad)

func test_closed_net_refuses_to_send_and_reports_an_error() -> void:
	var net := NetScript.new()
	var errors: Array[String] = []
	net.error_occurred.connect(func(message: String) -> void: errors.append(message))
	assert_false(net.is_open())
	assert_false(net.send(Packets.NextRound.new()))
	assert_eq(errors.size(), 1)
	assert_contains(errors[0], "not open")
	net.poll() # no socket — a safe no-op
	assert_false(net.is_open())

func test_invalid_url_emits_error_and_does_not_connect() -> void:
	var net := NetScript.new()
	var errors: Array[String] = []
	net.error_occurred.connect(func(message: String) -> void: errors.append(message))
	assert_false(net.connect_to("ftp://bad"))
	assert_eq(errors.size(), 1)
	assert_contains(errors[0], "Invalid server URL")
	assert_eq(net.get_url(), "")

func test_connect_to_normalizes_the_url_and_local_close_is_quiet() -> void:
	var net := NetScript.new()
	var disconnects := [0]
	net.disconnected.connect(func(_code: int, _reason: String) -> void: disconnects[0] += 1)
	assert_true(net.connect_to("localhost:3001"))
	assert_eq(net.get_url(), "ws://localhost:3001/ws")
	# connect_to_url only starts the handshake; a local close detaches quietly.
	net.close()
	assert_false(net.is_open())
	assert_eq(net.get_url(), "")
	net.poll()
	assert_eq(disconnects[0], 0)
