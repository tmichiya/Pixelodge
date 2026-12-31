# menus and small settings open next to their buttons, with every display scale, inside of the window and outside
var ui; var tl
const SHADOW = 6 # the shadow around a popup belongs to its size
func gear(n):
	var f = ui.get_floating_window(n); if f: return f._menu_button
	for p in ui._get_panels(): if p.is_visible_in_tree() and n in p.get_contents(): return p.title._menu_button
func beside(what, p, b): # exactly at the button if it is drawn inside, the screen may move it otherwise
	var win = b.get_window(); var r = b.get_global_rect(); var s = 1.0 if p.is_embedded() else win.content_scale_factor
	ok("%s: scale %s" % [what, p.content_scale_factor], is_equal_approx(p.content_scale_factor, s))
	if not p.is_embedded():
		var at = PopupPlace.get_popup_point(p, win, r.position); ok("%s: %s on the screen" % [what, at], at.distance_to(Vector2(win.position) + r.position * s) < 1); return
	var area = win.get_visible_rect(); var a = Rect2(p.position, p.size); var close = absf(a.position.y - r.end.y) <= SHADOW or absf(a.end.y - r.position.y) <= SHADOW
	ok("%s: %s at %s" % [what, a, r], close and (absf(a.end.x - r.end.x) <= SHADOW or absf(a.position.x) <= SHADOW) and area.grow(SHADOW).encloses(a))
func press_at(p):
	for down in [true, false]: var e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = p; e.global_position = p; get_viewport().push_input(e, true); await w(2)
func at_point(what, p, point): ok("%s: %s at the mouse %s" % [what, p.position, point], p.is_embedded() and Vector2(p.position).distance_to(point) <= SHADOW)
func _ready():
	await start(); get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1500, 950); await full_layouts(); await fresh(); tl = Global.animation_timeline
	ui = Global.control.find_child("DockableContainer", true, false); var root = get_tree().root; var old = [Global.shrink, root.gui_embed_subwindows]
	for embed in [true, false]:
		root.gui_embed_subwindows = embed
		for s in [.9, 1.0, 1.1, 1.4]:
			Global.shrink = s; Global.control.set_display_scale(); s = Global.shrink; await w(10); var n = "%s %s" % ["inside" if embed else "outside", s]
			for c in ["Tools", "Animation Timeline"]:
				var b = gear(ui.get_node(c)); b.pressed.emit(); await w(3); ok("%s: visible" % n, ui._menu.visible and ui._menu.is_embedded() == embed); beside("%s: gear of %s" % [n, c], ui._menu, b); ui._menu.hide(); await w(2)
			var sb = tl.get_node("%TimelineSettingsButton"); sb.pressed.emit(); await w(3); beside(n + ": settings", tl.timeline_settings, sb); tl.timeline_settings.hide(); await w(2)
			if not embed: continue
			# the gear beside tabs is opened by the engine
			var tabs = ui._get_panels().filter(func(p): return p.is_visible_in_tree() and p.get_tab_count() > 1)[0]; var place = tabs.get_global_rect(); await press_at(Vector2(place.end.x - 12, place.position.y + 11)); var m = tabs.get_popup()
			ok("%s: beside tabs %s %s" % [n, m.position, place], m.visible and absf(m.position.x + m.size.x - place.end.x) <= SHADOW * 2 and absf(m.position.y - place.position.y - 22) <= SHADOW); m.hide(); await w(2)
			var panel = ui._get_panels().filter(func(p): return p.is_visible_in_tree() and tl in p.get_contents())[0]; var point = panel.title.get_global_rect().position + Vector2(90, 8)
			panel.title.menu_requested.emit(point); await w(3); at_point(n + ": title", ui._menu, point); ui._menu.hide(); await w(2)
			point = tl.get_global_rect().position + Vector2(200, 20); ui.open_menu([tl] as Array[Control], point); await w(3); at_point(n + ": empty area", ui._menu, point); ui._menu.hide(); await w(2)
			var cel = tl.cel_vbox.get_child(0).get_child(0); PopupPlace.open(cel.popup_menu, cel, Rect2(cel.global_position, Vector2.ONE)); await w(3); at_point(n + ": cel", cel.popup_menu, cel.global_position); cel.popup_menu.hide(); await w(2)
	# a window outside of the main one, whose menus may be larger than it
	root.gui_embed_subwindows = true; ui.make_floating(tl); await w(15); var f = ui.get_floating_window(tl)
	for s in [1.4, 1.0]:
		Global.shrink = s; Global.control.set_display_scale(); await w(8); var n = "floating %s" % s
		gear(tl).pressed.emit(); await w(3); ok(n + ": menu can leave the window", ui._menu.visible and ui._menu.is_embedded() == f.is_embedded()); beside(n + ": gear", ui._menu, gear(tl)); ui._menu.hide(); await w(2)
		tl.get_node("%TimelineSettingsButton").pressed.emit(); await w(3); beside(n + ": settings", tl.timeline_settings, tl.get_node("%TimelineSettingsButton"))
		var list = tl.timeline_settings.find_children("*", "OptionButton", true, false)[0]; ok(n + ": lists too", list.get_popup().is_embedded() == f.is_embedded()); tl.timeline_settings.hide(); await w(2)
	gear(ui.get_node("Tools")).pressed.emit(); await w(3); ok("inside of the main window again", ui._menu.is_embedded()); beside("main window", ui._menu, gear(ui.get_node("Tools"))); ui._menu.hide()
	ui.make_docked(tl); await w(10); tl.get_node("%TimelineSettingsButton").pressed.emit(); await w(3); ok("settings inside again", tl.timeline_settings.is_embedded()); beside("docked", tl.timeline_settings, tl.get_node("%TimelineSettingsButton")); tl.timeline_settings.hide()
	# places without enough space
	var area = Rect2(0, 0, 1000, 600)
	for q in [[Rect2(500, 100, 20, 20), true, Vector2(420, 120)], [Rect2(500, 100, 20, 20), false, Vector2(500, 120)], [Rect2(10, 100, 20, 20), true, Vector2(0, 120)], [Rect2(980, 100, 20, 20), false, Vector2(900, 120)], [Rect2(500, 500, 20, 20), true, Vector2(420, 300)]]:
		var got = PopupPlace.get_rect_beside(q[0], Vector2(100, 200), area, q[1]); ok("place %s %s" % [q[0], got], got == Rect2(q[2], Vector2(100, 200)))
	Global.shrink = old[0]; Global.control.set_display_scale(); root.gui_embed_subwindows = old[1]; await w(5); done()
