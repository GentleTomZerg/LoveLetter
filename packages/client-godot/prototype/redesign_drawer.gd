## THROWAWAY PROTOTYPE — the unified right-hand table drawer (Chronicle | Chat).
## One parchment ledger sheet over the felt, no dim, no modal: the table stays
## live behind it. Chat input stays pinned at the bottom of the sheet.
extends RefCounted

const Paint = preload("res://prototype/redesign_paint.gd")
const Strings = preload("res://prototype/redesign_strings.gd")

const RECT := Rect2(1352, 24, 536, 1032)

static func paint(ci: CanvasItem, app, tabs: Array, active: String, hits: Dictionary) -> void:
	var loc: String = app.locale
	var x0 := RECT.position.x
	var y0 := RECT.position.y
	var x1 := RECT.position.x + RECT.size.x
	var y1 := RECT.position.y + RECT.size.y
	var left := x0 + 38.0
	var right := x1 - 38.0
	Paint.parchment(ci, RECT.position + RECT.size * 0.5, RECT.size, 0.0, true)
	# Header: tabs + close
	var tab_x := left
	for tab in tabs:
		var label: String = Strings.t(loc, "chronicle" if tab == "story" else "chatTitle")
		var w := Paint.width(label, 30, "display")
		var rect := Rect2(tab_x - 10, y0 + 30, w + 20, 56)
		var hov: bool = rect.has_point(app.hover)
		var is_active: bool = tab == active
		var col: Color = Paint.INK_RED if is_active else (Paint.INK if hov else Color(Paint.INK, 0.5))
		Paint.text_l(ci, label, Vector2(tab_x, y0 + 66), 30, col, "display")
		if is_active:
			ci.draw_line(Vector2(tab_x, y0 + 78), Vector2(tab_x + w, y0 + 78), Color(Paint.INK_RED, 0.85), 2.5, true)
		hits["tab:" + str(tab)] = rect
		tab_x += w + 42
	var close_label: String = Strings.t(loc, "close")
	var cw := Paint.width(close_label, 22, "hud")
	var close_rect := Rect2(right - cw - 12, y0 + 32, cw + 24, 46)
	var close_hov: bool = close_rect.has_point(app.hover)
	Paint.text_r(ci, close_label, right, y0 + 55, 22, Paint.INK_RED if close_hov else Paint.INK_SEPIA, "hud")
	hits["drawerClose"] = close_rect
	ci.draw_line(Vector2(left, y0 + 96), Vector2(right, y0 + 96), Color(Paint.INK_SEPIA, 0.35), 1.0)
	# Body
	var body_top := y0 + 118.0
	var body_bottom := y1 - (112.0 if active == "chat" else 44.0)
	if active == "story":
		var lines: Array = Strings.story_lines(loc)
		var y := body_top
		for i in lines.size():
			var size := 22
			var col: Color = Paint.INK_RED if i == 0 else Color(Paint.INK, 0.92 if i < 3 else 0.72)
			var used := Paint.wrapped(ci, str(lines[i]), left, y, right - left, size, col, "hud", "left", 1.35)
			y += used + 16.0
			if y > body_bottom - 20.0:
				break
	elif active == "chat":
		var msgs: Array = Strings.chat_lines(loc)
		var y2 := body_top
		for msg in msgs:
			var is_self: bool = msg.who == "self"
			Paint.text_l(ci, str(msg.name), Vector2(left, y2 + 18), 17, Paint.INK_SEPIA, "hud")
			var used2 := Paint.wrapped(ci, str(msg.text), left, y2 + 26, right - left, 23, Paint.INK_RED if is_self else Paint.INK, "hud", "left", 1.35)
			y2 += 26.0 + used2 + 20.0
		# Pinned input row
		var input_rect := Rect2(left - 12, y1 - 92, right - left - 86, 58)
		var send_rect := Rect2(right - 78, y1 - 92, 86, 58)
		var ph: String = Strings.t(loc, "chatPlaceholder")
		Paint.text_l(ci, ph, Vector2(left, y1 - 54), 22, Color(Paint.INK, 0.45 if not input_rect.has_point(app.hover) else 0.7), "hud")
		ci.draw_line(Vector2(left, y1 - 34), Vector2(right - 96, y1 - 34), Color(Paint.INK_SEPIA, 0.55), 1.5)
		var send_label: String = Strings.t(loc, "send")
		var send_hov: bool = send_rect.has_point(app.hover)
		Paint.text_r(ci, send_label, right, y1 - 52, 26, Paint.INK_RED if not send_hov else Color("#a11d1d"), "display")
		if send_hov:
			Paint.glow(ci, Vector2(right - 34, y1 - 52), 70, 42, Color(Paint.WAX, 0.5), 0.35)
			Paint.text_r(ci, send_label, right, y1 - 52, 26, Paint.INK_RED, "display")
		hits["drawerInput"] = input_rect
		hits["drawerSend"] = send_rect
