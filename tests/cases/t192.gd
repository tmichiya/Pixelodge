var ui; var im: Image
func same(p: Vector2i, c: Color): var q = im.get_pixelv(p); return absf(q.r - c.r) + absf(q.g - c.g) + absf(q.b - c.b) < .02
func snap(): await get_tree().create_timer(.3).timeout; im = get_window().get_texture().get_image()
# the smallest share of a side of the line around the area r that has the color of the line; positions at other scales are rounded
func share(r: Rect2, inset: float, c: Color):
	var s = get_window().content_scale_factor; var a = Vector2i(((r.position + Vector2.ONE * inset) * s).round()); var b = Vector2i(((r.end - Vector2.ONE * inset) * s).round()) - Vector2i.ONE
	var least = 1.0; var shifts = [0] if s == 1 else [0, -1, 1]
	for side in 4:
		var best = 0.0
		for o in shifts:
			var n = 0; var good = 0
			for i in range((a.x if side < 2 else a.y) + shifts.size() - 1, (b.x if side < 2 else b.y) - shifts.size() + 2):
				n += 1; good += int(same([Vector2i(i, a.y + o), Vector2i(i, b.y + o), Vector2i(a.x + o, i), Vector2i(b.x + o, i)][side], c))
			best = maxf(best, good / float(n))
		least = minf(least, best)
	return least
func boxes():
	var d = {}
	for q in ui._panel_container.get_children(): d[q.get_tab_title(0)] = q.get_full_rect()
	var t = Global.top_menu_container; d["files"] = t.window_bar.panel.get_global_rect(); d["status"] = t.status_bar.get_child(0).get_global_rect()
	return d
func lines(n):
	await snap(); var c = DesignColors.get_color(&"line"); var b = boxes(); var bad = []
	for k in b: if share(b[k], 1, c) < 1: bad.append("%s %.3f" % [k, share(b[k], 1, c)])
	ok("%s: %s lines, incomplete: %s" % [n, b.size(), bad], b.size() >= 9 and bad.is_empty())
	bad = []
	for q in ui._panel_container.get_children():
		var x = q.get_contents()[q.current_tab]; if not q.get_full_rect().grow(-3.9).encloses(x.get_global_rect()): bad.append(x.name)
	ok("%s: content inside of the line %s" % [n, bad], bad.is_empty())
func _ready():
	await start(); ui = Global.top_menu_container.main_ui; await fresh(Vector2i(32, 32))
	get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1600, 1000); await w(15)
	var tl = Global.animation_timeline; for i in 3: tl.add_frame()
	await w(5); ui.get_parent().get_node("ActivePanelFrame")._panel = null; await lines("default")
	for q in ui._panel_container.get_children():
		if q.title.visible and q.title.side == SIDE_LEFT:
			var p = Vector2i(q.title.get_global_rect().position) + Vector2i(2, floori(q.title.size.y / 2)); var free = range(20).find_custom(func(i): return not same(p + Vector2i(i, 0), im.get_pixelv(p)))
			ok("6 pixels between the line and the dots of %s: %s" % [q.get_tab_title(0), free], free == 6 and q.get_full_rect().size.y <= 36)
	ok("tools are large", Tools._tool_buttons.get_child(3).size == Vector2(32, 31)); ok("picker does not scroll", not Global.control.find_child("Color Picker", true, false).get_node("ScrollContainer").get_v_scroll_bar().visible)
	# the active panel has both frames
	var f = ui.get_parent().get_node("ActivePanelFrame"); var r = boxes()["Animation Timeline"]; f._set_panel_at(r.position + Vector2(300, 60)); await snap()
	ok("bright frame of the active panel", share(r, 0, DesignColors.get_color(&"selected")) == 1); ok("and its line", share(r, 1, DesignColors.get_color(&"line")) == 1)
	# the timeline does not show the color behind the panels
	tl.motion_bar.add_motion(Global.current_project.get_motions()[-1]); await w(6); await snap(); var m = tl.motion_bar.get_global_rect(); ok("band", same(Vector2i(m.get_center()), DesignColors.get_color(&"band")) and same(Vector2i(m.end) - Vector2i(3, 3), Color("262628")))
	var dark = 0; var g = Rect2i(tl.get_global_rect())
	for y in range(g.position.y, g.end.y): for x in [g.position.x + 1, g.end.x - 30]: dark += int(same(Vector2i(x, y), DesignColors.get_color(&"background")))
	ok("no gaps in the timeline %s" % dark, dark == 0)
	f._panel = null
	for i in Themes.themes.size(): Themes.change_theme(i); await w(4); await lines("theme %s" % Themes.themes[i].name)
	Themes.change_theme(Themes.DEFAULT_THEME_INDEX); await w(4)
	for s in [1.25, 1.5, 2.0]:
		get_window().size = Vector2i(1901, 1001) if s < 2 else Vector2i(2401, 1501); get_window().content_scale_factor = s; await w(15); await lines("scale %s" % s)
		r = boxes()["Animation Timeline"]; f._set_panel_at(r.position + Vector2(300, 60)); await snap(); ok("scale %s: both frames" % s, share(r, 0, DesignColors.get_color(&"selected")) == 1 and share(r, 1, DesignColors.get_color(&"line")) == 1); f._panel = null
		ok("scale %s: whole positions" % s, ui._panel_container.get_children().all(func(q): return q.get_full_rect().position == q.get_full_rect().position.round()))
	get_window().content_scale_factor = 1; get_window().size = Vector2i(1100, 760); await w(15); await lines("small")
	get_window().size = Vector2i(1600, 1000); await w(15)
	# a panel that becomes the only one, and a floating one
	var pal = Global.control.find_child("Palettes", true, false); ui.make_floating(pal, Vector2i(6000, 1300)); await w(8); await lines("floating"); ui.make_docked(pal); await w(8); await lines("docked")
	Global.top_menu_container._toggle_zen_mode(); await w(8); var q = ui._panel_container.get_child(0); await snap(); ok("only the canvas", ui._panel_container.get_child_count() == 1 and share(q.get_full_rect(), 1, DesignColors.get_color(&"line")) == 1 and q.get_global_rect().grow(-3.9).encloses(q.get_contents()[0].get_global_rect()))
	Global.top_menu_container._toggle_zen_mode(); await w(8); done()
