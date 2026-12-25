## Ingests server packets into the typed ViewState using the web client's
## rules: a fresh client takes the first snapshot as its base view; a client
## that kept its view across a reconnect ignores the snapshot and folds the
## replayed events on top; events fold only when their log id is newer than
## the last applied one (so re-delivered events are ignored).
extends RefCounted

const View = preload("res://game/view.gd")
const Packets = preload("res://net/packets.gd")

var self_id: String = ""
var view: View.ViewState = null
var last_event_id: int = -1

## `hello` binds the seat id; it never clears a stored view (a resume sends
## hello before the snapshot/replay so the existing view keeps folding).
func apply_hello(packet: Packets.Hello) -> void:
	self_id = packet.player_id


## Apply a Snapshot packet. Ignored when a view is already stored (resume with
## a kept view relies on replay events folding on top of it).
func apply_snapshot(packet: Packets.Snapshot) -> void:
	if view == null:
		view = View.view_from_dict(packet.view)
		last_event_id = packet.last_event_id


## Apply an EventPacket. Returns true when the event folded; re-delivered or
## stale events (id <= last_event_id) and events before a snapshot are ignored.
func apply_event(packet: Packets.EventPacket) -> bool:
	if view == null or self_id == "" or packet.id <= last_event_id:
		return false
	view = View.reduce_view(view, packet.event, self_id)
	last_event_id = packet.id
	return true
