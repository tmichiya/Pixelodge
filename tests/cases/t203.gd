# the lines of sliders that are below each other start and end at the same places, on all of the screens
var seen := {}; var bad := []; var columns := 0
func scope(n):
	while n.get_parent() and not n is Window and not n.get_parent() is DockableContainer: n = n.get_parent()
	return n
func sliders(root): return root.find_children("*", "", true, false).filter(func(x): return x is ValueSlider and x.show_progress and x.is_visible_in_tree())
## Returns the start and the end of the line on the screen.
func ends(s):
	var r = s.get_band_rect() if s is ColorSlider else s._get_line_rect(); var g = s.get_global_rect()
	if s.is_layout_rtl() and not s is ColorSlider: r.position.x = s.size.x - r.end.x
	return Vector2(g.position.x + r.position.x, g.position.x + r.end.x)
func same(a, b):
	var p = a.get_global_rect(); var q = b.get_global_rect(); return minf(p.end.x, q.end.x) - maxf(p.position.x, q.position.x) >= .6 * maxf(p.size.x, q.size.x)
func check(where, root):
	var all = sliders(root)
	for s in all:
		seen[str(s.get_path()).get_slice("/root/", 1)] = true; var e = ends(s); var form = s._line_form; var r = s.get_global_rect()
		if form != 0 and (e.x < r.position.x - .1 or e.y > r.end.x + .1 or e.y - e.x < (32 if form == 1 and not s is ColorSlider else 1)): bad.append("%s: %s has the line %s in %s" % [where, s.name, e, r])
		if form == 1 and not s is ColorSlider:
			var own = s.get_own_line_bounds(); var l = s._get_line_rect(); if l.position.x < own.x - .1 or l.end.x > own.y + .1: bad.append("%s: %s covers the text" % [where, s.name])
		for o in all:
			if o == s: break
			if scope(o) != scope(s) or not same(o, s): continue
			columns += 1
			if o._line_form != form and not (o is ColorSlider or s is ColorSlider): bad.append("%s: %s and %s have different forms %s %s" % [where, s.prefix, o.prefix, form, o._line_form])
			elif form != 0 and not ends(o).is_equal_approx(e) and ends(o).distance_to(e) > .1: bad.append("%s: %s %s and %s %s" % [where, s.prefix if s.prefix else s.name, e, o.prefix if o.prefix else o.name, ends(o)])
func result(n): ok("%s: %s pairs, not aligned: %s" % [n, columns, bad], bad.is_empty() and columns > 0); columns = 0; bad.clear()
func dialogs():
	var tm = Global.top_menu_container
	for p in tm.get_property_list():
		var d = tm.get(p.name)
		if not d is TopMenuContainer.Dialog or p.name in ["about_dialog", "preferences_dialog"]: continue
		d.instantiate_scene(); await w(1); d.node.popup_centered(); await w(3); check(p.name, d.node); await reveal(p.name, d.node)
		d.node.hide(); await w(1)
	for x in get_tree().root.find_children("*", "Window", true, false):
		if x.visible or x is PopupMenu or x is FileDialog or x == tm.preferences_dialog.node or not (x is AcceptDialog or x is PopupPanel) or str(x.get_path()).contains("ZzT") or sliders_in(x) == 0: continue
		if "selected_tileset" in x: x.selected_tileset = TileSetCustom.new(Vector2i(8, 8))
		x.popup_centered(); await w(3); check(x.name, x); await reveal("win_" + x.name.validate_filename(), x); x.hide(); await w(1)
func sliders_in(x): return x.find_children("*", "", true, false).filter(func(s): return s is ValueSlider).size()
func pages():
	Global.top_menu_container.preferences_dialog.instantiate_scene(); await w(1); var pd = Global.top_menu_container.preferences_dialog.node; pd.popup_centered(); await w(3)
	for i in pd.list.item_count: pd.list.select(i); pd.list.item_selected.emit(i); await w(3); check("preferences %s" % i, pd)
	pd.hide(); await w(1)
func tools(names):
	for t in names: Tools.assign_tool(t, MOUSE_BUTTON_LEFT); await w(3); check(t, get_tree().root); await reveal("tool_" + t, Tools._slots[MOUSE_BUTTON_LEFT].tool_node)
	Tools.assign_tool("Pencil", MOUSE_BUTTON_LEFT); await w(2)
## also checks the options that are hidden now, all at once
func reveal(where, root):
	var shown = []
	for s in root.find_children("*", "", true, false):
		if not s is ValueSlider or s.is_visible_in_tree(): continue
		var n = s
		while n != root and n is CanvasItem:
			if not n.visible: shown.append(n); n.visible = true
			n = n.get_parent()
	if shown.is_empty(): return
	await w(3); check(where + " all", root); for n in shown: n.visible = false
	await w(1)
func extra():
	var img = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for d in [AssetExportDialog.new(), CelOpacityFadeDialog.new(), ScaleDialog.new(), SpriteExportDialog.new(), SpriteTagDialog.new(), PartSourceDialog.new(), ClipSizeDialog.new(), PaletteShadesDialog.new(), load("res://src/UI/Dialogs/ImportPreviewDialog.tscn").instantiate()]:
		var n = d.get_script().get_global_name(); if d is ImportPreviewDialog: d.image = img; d.path = "a.png"
		d.set_process(false); Global.control.add_child(d); await w(1); d.popup_centered(); await w(3); check(n, d); await reveal(n, d); d.hide(); await w(1); if is_instance_valid(d): d.queue_free()
	var menu = Global.control.find_children("*", "PopupMenu", true, false).filter(func(x): return x is PixelAspectRatioMenu)
	if menu: menu[0]._open_custom_dialog(); await w(3); var d = menu[0].get_child(-1); check("ratio", d); d.hide(); await w(1)
	ok("the ratio of pixels", not menu.is_empty())
func _ready():
	await start(); var locale = TranslationServer.get_locale()
	# one column, also while it changes
	var win = Window.new(); win.size = Vector2i(300, 300); var box = VBoxContainer.new(); box.set_anchors_preset(Control.PRESET_FULL_RECT); var inner = MarginContainer.new(); var list = []
	for i in 3: var s = ValueSlider.new(); s.max_value = [100, 5, 99999][i]; s.prefix = ["A", "Something", "Long name"][i]; list.append(s); (inner if i == 2 else box).add_child(s)
	box.add_child(inner); win.add_child(box); Global.control.add_child(win); win.popup_centered(Vector2i(300, 300)); await w(4); var a = list[0]; var b = list[1]; var c = list[2]
	var eq = func(n): var e = list.filter(func(s): return s.is_visible_in_tree()).map(ends); ok("%s %s" % [n, e], e.all(func(x): return x.distance_to(e[0]) < .1)); return e[0]
	var all = eq.call("three sliders"); var own = [a, b, c].map(func(s): return s.get_own_line_bounds()); ok("the longest texts decide %s" % [own], is_equal_approx(all.x, range(3).map(func(i): return own[i].x + list[i].global_position.x).max()) and is_equal_approx(all.y, range(3).map(func(i): return own[i].y + list[i].global_position.x).min()))
	c.hide(); await w(2); var two = eq.call("one is hidden"); ok("only visible ones count", two.y > all.y); c.show(); await w(2); ok("shown again", eq.call("shown") == all)
	a.prefix = "A much longer name"; await w(2); ok("longer name", eq.call("name").x > all.x); a.prefix = "A"; await w(2); a.max_value = 1e9; await w(2); ok("longer number", eq.call("range").y < all.y); a.max_value = 100; await w(2); ok("back", eq.call("back") == all)
	inner.add_theme_constant_override(&"margin_left", 40); await w(3); ok("indented", eq.call("indented").x > all.x); inner.remove_theme_constant_override(&"margin_left"); await w(3); eq.call("not indented")
	win.size.x = 170; await w(4); eq.call("narrow"); ok("all of them are below the text", list.all(func(s): return s._line_form == 2 and s._get_line_rect().position.y > s.size.y / 2)); win.size.x = 90; await w(4); ok("only numbers %s" % [list.map(func(s): return [s.size.x, s._line_form])], list.all(func(s): return s._line_form == (0 if list.any(func(q): return not q.has_space_for_line()) else 2))); win.size.x = 300; await w(4); ok("wide again", eq.call("wide") == all)
	for s in list: s.layout_direction = Control.LAYOUT_DIRECTION_RTL
	await w(3); var rtl = eq.call("right to left"); ok("mirrored", absf(rtl.x - a.global_position.x - (a.global_position.x + a.size.x - all.y)) < .1)
	for s in list: s.layout_direction = Control.LAYOUT_DIRECTION_INHERITED
	var band = ColorSlider.new(); band.colors = [Color.RED, Color.BLUE]; band.max_value = 255; box.add_child(band); list.append(band); await w(3); eq.call("with a band of colors"); band.queue_free(); list.pop_back(); await w(2); ok("the band is gone", eq.call("without") == all)
	# the line that is dragged stays below the mouse
	var l = a._get_line_rect(); ok("the length of a drag", a._get_drag_length() in [l.size.x, a.size.x]); win.queue_free(); await w(2)
	await fresh(Vector2i(16, 16)); await everywhere(); TranslationServer.set_locale(locale); done()
func everywhere():
	for lang in ["ja_JP", "en"]:
		Global.set_locale(lang); await w(4); check("main", get_tree().root); await dialogs(); await extra(); result("%s dialogs" % lang); await pages(); result("%s preferences" % lang)
		await tools(Tools.tools if lang == "ja_JP" else ["Pencil", "Text", "Gradient"]); result("%s tools" % lang)
	ok("%s sliders" % seen.size(), seen.size() > 150)
