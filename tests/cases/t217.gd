# smaller margins of the panels, their titles, the row of the menus and that of the files; nothing covers the lines
var ui
func n(x): return Global.top_menu_container.ui_elements.filter(func(e): return e.name == x)[0]
func near(a: Color, b: Color): return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < .02
func panels(): return get_tree().root.find_children("*", "TabContainer", true, false).filter(func(c): return c.is_visible_in_tree() and c.has_method("get_full_rect"))
func scale(s): get_window().content_scale_factor = s; await w(10); await get_tree().create_timer(.35).timeout; return get_viewport().get_texture().get_image()
func check(name, img, s):
	# the line of the row with the files has one color, also at the selected tab
	var row = Global.tabs.get_parent(); while not row is PanelContainer: row = row.get_parent()
	var q = row.get_global_rect(); var tab = Global.tabs.get_tab_rect(Global.tabs.current_tab); var x = (Global.tabs.global_position.x + tab.get_center().x) * s; var free = (q.end.x - 40) * s
	for y in [q.position.y, q.end.y - 2]:
		var same = true
		for i in range(ceili(y * s), floori((y + 2) * s)): same = same and near(img.get_pixel(int(x), i), img.get_pixel(int(free), i))
		ok("%s: line of the files %s" % [name, y], same)
	for p in panels():
		var c = p.get_contents()[p.current_tab]; if not c.is_visible_in_tree(): continue
		var r = p.get_full_rect(); r.position += p.get_parent().global_position; var g = c.get_global_rect(); var left = g.position.x - r.position.x
		if c.is_in_group("PaddedPanels") and c.get_combined_minimum_size().x <= r.size.x - 8: ok("%s: sides of %s %s %s" % [name, c.name, r, g], absf(left - 4) < .6 and absf(r.end.x - g.end.x - 4) < .6)
func _ready():
	await start(); ui = Global.top_menu_container.main_ui; await full_layouts(); await fresh(Vector2i(32, 32)); get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1700, 1000); await w(15)
	for x in ["Tiles", "Layer FX", "Sprite Clips", "Reference Images", "Left Tool Options", "Recorder", "Assets"]: ui.set_control_hidden(n(x), false); if ui.get_floating_window(n(x)): ui.make_docked(n(x))
	await w(15)
	for s in [1.0, 1.1, 1.4]: var img = await scale(s); await check("scale %s" % s, img, s)
	await scale(1.0)
	# the menus
	var top = Global.top_menu_container; var bar = top.menu_bar if "menu_bar" in top else top.find_child("MenuBar", true, false); ok("row of the menus %s" % top.size, top.size.y == 24 and bar.get_global_rect().position.y >= 0 and bar.get_global_rect().end.y <= 24)
	# titles and tabs
	var Title = load("res://addons/dockable_container/panel_title.gd"); var titles = get_tree().root.find_children("*", "Control", true, false).filter(func(q): return q.get_script() == Title and q.is_visible_in_tree() and q.side == SIDE_TOP and not q.is_beside_tabs)
	var h = Title.get_tab_height(titles[0]); ok("titles %s" % h, titles.size() > 2 and h == titles[0].get_theme_font("font", "TabBar").get_height(titles[0].get_theme_font_size("font_size", "TabBar")) + 3 and titles.all(func(q): return q.size.y == h))
	var tabbed = panels().filter(func(p): return p.tabs_visible); ok("tabs are as high %s" % [tabbed.map(func(p): return [p.name, p.get_tab_bar().size, h, p.theme_type_variation])], tabbed.size() > 0 and tabbed.all(func(p): return p.get_tab_bar().size.y == h))
	ok("text next to the dots", Title.get_text_position(titles[0]) == 28); ok("gear can be pressed as before", tabbed[0].get_theme_icon("menu").get_width() == 16)
	var panel = tabbed[0]; ok("top of the content", panel.get_theme_stylebox("tab_selected").content_margin_top == 1)
	# dialogs
	for d in ["ExportDialog", "AboutDialog"]:
		var bars = get_tree().root.find_children("*", "TabBar", true, false).filter(func(b): return b.theme_type_variation == &"DialogTabBar")
		ok("tabs of the dialogs %s" % bars.size(), bars.size() > 0 and bars.all(func(b): return b.get_theme_stylebox("tab_selected").content_margin_left == 12 and b.get_theme_stylebox("tab_selected").content_margin_top == 4))
	# the tabs of the files are pressed in the whole row
	var row = Global.tabs.get_parent(); while not row is PanelContainer: row = row.get_parent()
	ok("whole row %s %s" % [Global.tabs.get_global_rect(), row.get_global_rect()], Global.tabs.get_global_rect().position.y == row.get_global_rect().position.y and Global.tabs.get_global_rect().end.y == row.get_global_rect().end.y)
	# another window
	for x in ["Palettes", "Tiles", "Color Picker"]:
		var c = n(x); ui.make_floating(c); await w(12); var win = ui.get_floating_window(c); win.position = Vector2i(5000, 100)
		for size in [Vector2i(520, 420), Vector2i(130, 420)]:
			win.size = size; await w(8); var r = c.get_global_rect(); ok("window %s %s %s" % [x, win.size, r], r.position.x == 4 and win.size.x - r.end.x == 4 and r.end.y <= win.size.y - 4 and r.position.y == win._get_header_height() + 2); if r.position.y != win._get_header_height() + 2: print("DBG ", win._get_header_height(), c.get_combined_minimum_size())
		ui.make_docked(c); await w(10)
	# panels that have been locked by an older version have no empty space below their content
	var layout = ui.layout; ok("new sizes", layout.has_small_margins)
	layout.size_locks = {"Palettes": Vector2(300, 300), "Animation Timeline": Vector2(900, 250), "Main toolbar": Vector2(900, 40), "Tiles": Vector2.ZERO}; layout.has_small_margins = false
	ui._layout.remove_old_margins(ui._get_old_margin); var l = layout.size_locks; ok("locked heights %s" % l, l["Palettes"] == Vector2(300, 288) and l["Animation Timeline"] == Vector2(900, 244) and l["Main toolbar"] == Vector2(900, 40) and l["Tiles"] == Vector2.ZERO)
	ui._layout.remove_old_margins(ui._get_old_margin); ok("only once", l["Palettes"].y == 288)
	var file = LayoutFiles.from_text(LayoutFiles.to_text(layout), layout.get_names()); ok("files", file.layout.has_small_margins and file.layout.size_locks["Palettes"].y == 288); layout.size_locks = {}
	done()
