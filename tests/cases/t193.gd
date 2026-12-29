# window locks and size locks of the panels
var ui; var top; var menu = PopupMenu.new()
func n(k): return top.ui_elements.filter(func(e): return e.name == k)[0]
func r(k): return ui._get_panel_of(n(k)).get_full_rect()
func arr(a): var l: Array[Control] = []; l.assign(a); return l
func item(m, text): for i in m.item_count: if m.get_item_text(i) == text: return i
func off(m, text): return m.is_item_disabled(item(m, text))
func fill(k): ui._fill_menu(menu, arr([n(k)]))
func size(x, y): get_window().size = Vector2i(x, y); await w(12)
func near(a: Vector2, b: Vector2): return (a - b).abs() < Vector2(1.1, 1.1)
func inside(): return ui._get_panels().all(func(p): return Rect2(ui.get_global_rect()).grow(1).encloses(p.get_full_rect()))
func overlaps(): var l = ui._get_panels(); for i in l.size(): for j in i: if l[i].get_full_rect().grow(-1).intersects(l[j].get_full_rect().grow(-1)): return true
func _ready():
	await start(); top = Global.top_menu_container; ui = top.main_ui; add_child(menu); ui.make_docked(n("Animation Preview")); ui.set_control_hidden(n("Animation Preview"), true); await fresh(); get_window().mode = Window.MODE_WINDOWED; await size(1600, 1000)
	# a gear on every panel, the toolbars only have the menu of the right button
	for p in ui._get_panels():
		var bar = p.get_contents().all(func(c): return c.name in ui.toolbar_names); var b = p.title._menu_button
		if p.tabs_visible: ok("gear beside tabs", p.get_popup() != null and not b.visible)
		else: ok("gear %s" % p.get_tab_title(0), b.visible != bar and (bar or (is_equal_approx(b.get_global_rect().end.x, p.get_full_rect().end.x) and b.size.x >= 24)))
	var b = ui._get_panel_of(n("Right Tool Options")).title._menu_button; b.pressed.emit(); await w(3); ok("gear opens the menu", ui._menu.visible and ui._menu_contents == arr([n("Right Tool Options")])); ok("inside of the window", ui._menu.position.x + ui._menu.size.x <= get_window().position.x + get_window().size.x + 1); ui._menu.hide()
	fill("Color Picker"); ok("items", range(5).map(func(i): return menu.get_item_text(i)) == ["Hide", "Make Floating", "", "Window lock", "Size lock"]); ok("off at first", not menu.is_item_checked(3) and not menu.is_item_checked(4) and ui.layout.window_locks.is_empty() and ui.layout.size_locks.is_empty())
	ok("japanese", tr("Window lock") == "ウィンドウ固定" and tr("Size lock") == "サイズ固定" and tr("The window is locked, so it cannot be moved.") == "ウィンドウ固定が有効のため動かせません。" and tr("Window locks") == "ウィンドウの固定設定")
	fill("Main Canvas"); ok("canvas has no size lock", off(menu, "Size lock") and not off(menu, "Window lock"))
	b = ui._get_panel_of(n("Tools")).title._menu_button
	for right in [true, false]:
		var from = get_window().get_final_transform() * b.get_global_rect().get_center()
		for down in [true, false]: var e = InputEventMouseButton.new(); e.button_index = 2 if right else 1; e.pressed = down; e.position = from; e.global_position = from; Input.parse_input_event(e); await w(3)
		ok("small gear, right button %s" % right, ui._menu.visible and ui._menu_contents == arr([n("Tools")])); ui._menu.hide(); await w(3)
	# window lock
	var t = ui._get_panel_of(n("Color Picker")).title; ok("can be dragged", not t.is_locked)
	fill("Color Picker"); ui._on_menu_id_pressed(ui.MenuId.WINDOW_LOCK); await w(3); t = ui._get_panel_of(n("Color Picker")).title
	ok("locked", ui.is_window_locked(n("Color Picker")) and not ui.is_window_locked(n("Tools"))); ok("title", t.is_locked and t.tooltip_text == t.LOCKED_TEXT and t._get_drag_data(Vector2.ZERO) == null)
	fill("Color Picker"); ok("menu", menu.is_item_checked(3) and off(menu, "Make Floating") and not off(menu, "Hide"))
	var fm = top.window_menu.get_item_submenu_node(item(top.window_menu, "Panels in their own window")); fm.update_items(); ok("window menu", off(fm, "Color Picker") and not off(fm, "Tools") and off(fm, "Move all panels back"))
	# one tab of two
	ui.set_window_locked([n("Palettes")], true); await w(3); var pp = ui._get_panel_of(n("Palettes")); ok("tab text", pp.get_tab_tooltip(0) == tr(t.LOCKED_TEXT) and pp.get_tab_tooltip(1) == "")
	ok("the dots move the locked tab too", pp.tabs_grip.is_locked)
	ui.set_window_locked([n("Color Picker"), n("Palettes")], false); await w(3)
	ui.make_floating(n("Color Picker"), get_window().position + Vector2i(50, 50)); await w(8); ui.set_window_locked([n("Color Picker")], true); await w(3); var f = ui.get_floating_window(n("Color Picker"))
	ok("grip of the window", f._grip.is_locked and f._grip.tooltip_text == t.LOCKED_TEXT and f._menu_button.visible); fill("Color Picker"); ok("cannot go back", off(menu, "Move back to the main window")); fm.update_items(); ok("all of them", off(fm, "Move all panels back") and off(fm, "Color Picker"))
	fm._on_id_pressed(1000); await w(3); ok("stays", ui.get_floating_window(n("Color Picker")) == f)
	ui.make_floating(n("Tools"), get_window().position + Vector2i(500, 50)); await w(8); fm.update_items(); ok("one can go back", not off(fm, "Move all panels back")); fm._on_id_pressed(1000); await w(6); ok("only the unlocked one", ui.get_floating_window(n("Tools")) == null and ui.get_floating_window(n("Color Picker")) == f)
	ui.set_window_locked([n("Color Picker")], false); await w(2); ok("unlocked", not f._grip.is_locked); ui.make_docked(n("Color Picker")); await w(8)
	# size lock
	var a = r("Palettes"); var c = r("Main Canvas"); fill("Palettes"); ui._on_menu_id_pressed(ui.MenuId.SIZE_LOCK); await w(4); ok("both tabs", ui.is_size_locked(n("Palettes")) and ui.is_size_locked(n("Layer FX"))); ok("nothing moves", r("Palettes") == a and r("Main Canvas") == c)
	var sp = ui._split_container.get_children(); ok("some borders are locked", sp.any(func(s): return s.is_locked()) and not sp.all(func(s): return s.is_locked()))
	for z in [Vector2i(1900, 1000), Vector2i(1500, 900), Vector2i(1700, 1150)]: await size(z.x, z.y); ok("size at %s %s %s" % [z, r("Palettes").size, a.size], near(r("Palettes").size, a.size) and not overlaps() and inside())
	await size(640, 640); ok("too small %s" % r("Palettes"), r("Palettes").size.x < a.size.x - 20 and inside()); await size(1600, 1000); ok("comes back %s" % r("Palettes"), near(r("Palettes").size, a.size) and near(r("Palettes").position, a.position))
	for k in ["Color Picker", "Left Tool Options", "Right Tool Options", "Animation Timeline", "Tools"]: ui.set_size_locked([n(k)], true)
	await w(5); var before = {}; for k in ["Palettes", "Color Picker", "Left Tool Options", "Animation Timeline", "Tools"]: before[k] = r(k).size
	await size(1600, 1100); ok("toolbars stay thin", r("Main toolbar").size.y < 50); ok("the canvas takes the height %s %s" % [r("Main Canvas"), before.keys().filter(func(k): return not near(r(k).size, before[k]))], ["Palettes", "Color Picker", "Left Tool Options", "Animation Timeline"].all(func(k): return near(r(k).size, before[k])) and r("Main Canvas").size.y > c.size.y + 90 and not overlaps()); await size(1600, 1000)
	# hidden and shown again
	ui.set_control_hidden(n("Color Picker"), true); await w(6); ok("neighbor", near(r("Palettes").size, a.size)); ui.set_control_hidden(n("Color Picker"), false); await w(6); ok("same size again", near(r("Color Picker").size, before["Color Picker"]))
	for k in ["Palettes", "Color Picker", "Left Tool Options", "Right Tool Options", "Animation Timeline", "Tools"]: ui.set_size_locked([n(k)], false)
	await w(5); ok("unlocked", ui.layout.size_locks.is_empty() and near(r("Palettes").size, a.size)); await size(1900, 1000); ok("changes again", not near(r("Palettes").size, a.size)); await size(1600, 1000)
	# the menu for all of them
	var lm = top.window_menu.get_item_submenu_node(item(top.window_menu, "Window locks")); ok("below the other one", item(top.window_menu, "Window locks") == item(top.window_menu, "Panels in their own window") + 1); lm.update_items(); var gray = func(): return [0, 1, 2, 3].map(func(i): return lm.is_item_disabled(lm.get_item_index(i)))
	ok("nothing locked", gray.call() == [false, true, false, true]); lm._on_id_pressed(0); await w(3); lm.update_items(); ok("windows on", gray.call() == [true, false, false, true] and top.ui_elements.all(func(e): return ui.is_window_locked(e)))
	lm._on_id_pressed(2); await w(5); lm.update_items(); ok("sizes on %s" % [gray.call()], gray.call() == [true, false, true, false] and not ui.is_size_locked(n("Main Canvas")) and ui.is_size_locked(n("Tools"))); await size(1700, 1050); ok("all locked, larger", not overlaps() and inside()); await size(1600, 1000)
	ok("saved", ResourceLoader.load(ui.layout.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE).size_locks.has("Tools"))
	lm._on_id_pressed(1); lm._on_id_pressed(3); await w(4); lm.update_items(); ok("off", gray.call() == [false, true, false, true] and ui.layout.window_locks.is_empty() and ui.layout.size_locks.is_empty())
	for s in [1.25, 1.5, 2.0]: get_window().content_scale_factor = s; await w(8); ok("gears at %s" % s, ui._get_panels().all(func(p): return not p.title._menu_button.visible or p.get_full_rect().grow(1).encloses(p.title._menu_button.get_global_rect())))
	get_window().content_scale_factor = 1; await w(4); done()
