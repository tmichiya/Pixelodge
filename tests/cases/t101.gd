func demo():
	var pr = await fresh(Vector2i(48, 32)); pr.name = "sample"
	var im = Image.create(48, 32, false, Image.FORMAT_RGBA8); var cs = [Color("5b6ee1"), Color("6abe30"), Color("fbf236"), Color("d95763")]
	for y in 32: for x in 48:
		var d = Vector2(x - 24, y - 16).length()
		if d < 13: im.set_pixel(x, y, cs[int(d / 3.5) % 4])
	paint(im); Global.animation_timeline.add_frame(); await w(); Global.animation_timeline.add_frame(); await w(); Global.animation_timeline.on_add_layer_list_id_pressed(0); await w(3); pr.change_cel(0, 0); await w(5); Global.camera.fit_to_frame(pr.size); await w(5)
var ui; var t; var native
func gr(c): return c.get_global_rect()
func c(n): 
	for x in t.ui_elements: if x.name == n: return x
func panel_of(n):
	for q in ui._get_panels(): if n in q.leaf.names: return q
func ev(pos, btn = null, mask = MOUSE_BUTTON_MASK_LEFT):
	var e
	if btn == null: e = InputEventMouseMotion.new(); e.relative = Vector2(5, 5); e.button_mask = mask
	else: e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = btn; e.button_mask = MOUSE_BUTTON_MASK_LEFT if btn else 0
	e.position = pos * get_window().content_scale_factor; e.global_position = e.position; Input.parse_input_event(e); await w(2)
var tgt
func drag(a: Vector2, b: Vector2, release = true, pic = ""):
	await ev(a, null, 0); await ev(a, true); await ev(a + Vector2(12, 3)); await ev(a + Vector2(24, 6)); await ev(a.lerp(b, .5)); await ev(b - Vector2(3, 3)); await ev(b)
	ok("dragging", get_viewport().gui_is_dragging()); tgt = ui._drag_n_drop_panel
	last = [tgt.visible, tgt._target_rect, tgt._is_window]
	if pic: await shot(pic)
	if release: await ev(b, false); await w(10)
var last
func title(n): var q = panel_of(n); return gr(q.title if q.title.visible else q.tabs_grip).get_center()
func isf(n): return ui.get_floating_window(c(n)) != null
func tabpos(n):
	var q = panel_of(n); var b = q.get_tab_bar()
	for i in b.tab_count: if q.get_tab_title(i) == n: return b.global_position + b.get_tab_rect(i).get_center()
func near(a, b): return absf(a - b) < 1.6
func set_up():
	await start(); await full_layouts(); t = Global.top_menu_container; ui = t.main_ui; native = FloatingWindow.can_be_native()
	get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1600, 1000); get_window().position = Vector2i(5200, 60)
	await w(12); await fresh(Vector2i(48, 32)); await relayout()
func relayout():
	for i in Global.layouts.size(): if Global.layouts[i].resource_path.get_file().get_basename() == "EDGE3": t._layouts_submenu_id_pressed(i); t._layouts_submenu_id_pressed(Global.layouts.size() + 3)
	await w(12)
func is_column(r): return near(r.position.y, panel_of("Main toolbar").get_full_rect().end.y + 2) and near(r.end.y, area().end.y) # from the main toolbar to the bottom
func area(): return gr(ui)
func same_leaf(a, b): return ui.layout.get_leaf_for_node(c(a)) == ui.layout.get_leaf_for_node(c(b))
func check(what): # the layout has to stay consistent
	var bad = []; var names = Array(ui.layout.get_names()); var ps = ui._get_panels()
	for x in t.ui_elements:
		if not is_instance_valid(x) or not (x is Control) or x == ui._panel_container or x == ui._drag_n_drop_panel: continue
		if names.count(x.name) != 1: bad.append("names %s %s" % [x.name, names.count(x.name)])
		var hid = ui.is_control_hidden(x); var fw = ui.get_floating_window(x)
		var inp = ps.filter(func(q): return x in q.get_contents()).size()
		if fw == null and inp != (0 if hid else 1): bad.append("in panels %s %s hidden %s" % [x.name, inp, hid])
		if fw != null and inp != 0: bad.append("floating and docked " + x.name)
		if fw != null and hid == (x in fw.get_visible_contents()): bad.append("window hidden " + x.name)
		if fw == null and x.get_parent() != ui: bad.append("parent " + x.name)
	for i in ps.size():
		var r = ps[i].get_full_rect(); if not area().grow(1).encloses(r) and sum_ok: bad.append("outside %s %s" % [ps[i].get_contents().map(func(x): return x.name), r])
		for k in i: if ps[k].get_full_rect().grow(-1.5).intersects(r.grow(-1.5)) and sum_ok: bad.append("overlap %s %s" % [ps[i].get_contents().map(func(x): return x.name), ps[k].get_contents().map(func(x): return x.name)])
		var cc = ps[i].get_contents()[ps[i].current_tab]; if not cc.is_visible_in_tree() or not ps[i].get_child_rect().grow(1.5).encloses(gr(cc)) and not cc is ScrollContainer or gr(cc).position.distance_to(ps[i].get_child_rect().position) > (18.0 if cc.is_in_group("PaddedPanels") else 1.5): bad.append("content " + cc.name)
	ok("consistent after " + what + " " + str(bad).left(400), bad.is_empty())
var sum_ok = true
func scr(p): return get_window().position + Vector2i(ui._get_screen_transform() * p)
func wdrag(n, p, pic = ""): # drops the window of a panel with its title bar at p
	var f = ui.get_floating_window(c(n)); f.dragged.emit(scr(p)); await w(2); tgt = ui._drag_n_drop_panel; last = [tgt.visible, tgt._target_rect]
	if pic: await shot(pic)
	f.dropped.emit(scr(p), false); await w(10)
func item(m, id): return m.get_item_index(id)
func rclick(p):
	for b in [true, false]:
		var e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_RIGHT; e.pressed = b; e.position = p * get_window().content_scale_factor; e.global_position = e.position; Input.parse_input_event(e); await w(3)
func sub(n): var i = t.ui_elements.find(c(n)); return [t.panels_submenu, i, item(t.panels_submenu, i)]
func _ready():
	await set_up(); var M = DockableContainer.MenuId; var cc = func(): return gr(panel_of("Main Canvas")).get_center()
	# a box becomes a window over the canvas, with its tabs
	await drag(title("Palettes"), cc.call(), true, "dk_to_window"); await check("window"); var f = ui.get_floating_window(c("Palettes")); ok("window of a box", f != null and f == ui.get_floating_window(c("Layer FX")) and f.visible and f._tab_bar.tab_count == 2 and f.is_embedded() != native)
	ok("window shows one panel", c("Palettes").visible != c("Layer FX").visible); f._tab_bar.current_tab = 1 - f._tab_bar.current_tab; await w(3); ok("window tabs", c("Palettes").visible != c("Layer FX").visible and gr(f.window_content).position.y >= 10 and gr(f.window_content).position.x >= 4 and absf(gr(f.window_content).position.x * 2 + gr(f.window_content).size.x - f.size.x) <= 1); await get_tree().create_timer(.2).timeout; f.get_texture().get_image().save_png("user://shot_dk_window.png")
	var saved = ResourceLoader.load(ui.layout.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE); print("DBG saved ", saved.windows)
	t.set_layout(t.selected_layout); ui.restore_windows(); await w(10); await check("restored windows"); f = ui.get_floating_window(c("Palettes")); ok("restored window", f != null and f.contents.size() == 2)
	# from the window to other places
	var r = panel_of("Animation Timeline").get_full_rect(); await wdrag("Palettes", Vector2(r.position.x + 20, r.get_center().y), "dk_window_target"); await check("window to a side"); ok("beside the timeline", not isf("Palettes") and same_leaf("Palettes", "Layer FX") and gr(c("Palettes")).end.x <= gr(panel_of("Animation Timeline")).position.x or gr(c("Layer FX")).end.x <= gr(panel_of("Animation Timeline")).position.x)
	await drag(title("Color Picker"), Vector2(500, -300)); await check("outside"); ok("window outside", isf("Color Picker") and isf("Reference Images")); await wdrag("Color Picker", cc.call()); ok("stays over the canvas", isf("Color Picker"))
	await wdrag("Color Picker", title("Tools") + Vector2(6, 0)); await check("window to a title"); print("DBG ", last, title("Tools")); ok("tabs of tools", same_leaf("Tools", "Color Picker")); await relayout()
	# all outer sides
	for e in [[Vector2(4, 500), "x0"], [Vector2(area().end.x - 4, 500), "x1"], [Vector2(700, area().end.y - 4), "y1"]]:
		ui.make_floating(c("Left Tool Options")); await w(6); await wdrag("Left Tool Options", e[0]); await check("window " + e[1]); var g = panel_of("Left Tool Options").get_full_rect(); ok("outer " + e[1] + str(g), {"x0": near(g.position.x, 0) and is_column(g), "x1": near(g.end.x, area().end.x) and is_column(g), "y1": near(g.end.y, area().end.y) and near(g.size.x, area().size.x)}[e[1]])
	# the menu
	await relayout(); await rclick(title("Color Picker")); await w(3); var m = ui._menu; ok("menu of a box", m.visible and ui._menu_contents.size() == 2 and item(m, M.HIDE) == 0 and item(m, M.MAKE_FLOATING) == 1); await shot("dk_rmenu"); m.id_pressed.emit(M.HIDE); m.hide(); await w(6); await check("hide a box")
	ok("hidden", ui.is_control_hidden(c("Color Picker")) and ui.is_control_hidden(c("Reference Images"))); var s = sub("Color Picker"); ok("unchecked", not s[0].is_item_checked(s[2]))
	s[0].id_pressed.emit(s[1]); await w(10); await check("shown again"); f = ui.get_floating_window(c("Color Picker")); ok("shown as a window %s" % [f.size if f else 0], f != null and f.visible and s[0].is_item_checked(s[2]) and not isf("Reference Images")); if f: f.get_texture().get_image().save_png("user://shot_dk_picker.png")
	f.close_requested.emit(); await w(5); ok("closing hides", ui.is_control_hidden(c("Color Picker")) and not f.visible and not s[0].is_item_checked(s[2])); s[0].id_pressed.emit(s[1]); await w(5); ok("shown after closing", f.visible)
	f.menu_requested.emit(f.get_visible_contents(), Vector2(10, 5)); await w(3); ok("menu of a window", m.visible and item(m, M.MAKE_DOCKED) == 1); m.id_pressed.emit(M.MAKE_DOCKED); m.hide(); await w(8); await check("docked by the menu"); ok("docked", not isf("Color Picker") and gr(panel_of("Color Picker")).position.x > 900)
	await rclick(tabpos("Palettes")); await w(3); ok("menu of a tab", m.visible and ui._menu_contents.size() == 1 and ui._menu_contents[0] == c("Palettes")); m.hide()
	await rclick(title("Main Canvas")); await w(3); ok("canvas cannot be hidden", m.visible and m.is_item_disabled(0)); m.hide(); ui.make_floating(c("Main Canvas")); await w(8); await check("canvas window"); ui.get_floating_window(c("Main Canvas")).close_requested.emit(); await w(8); ok("closing the canvas docks it", not isf("Main Canvas") and not ui.is_control_hidden(c("Main Canvas")))
	await rclick(title("Main toolbar")); await w(3); ok("customize", item(m, Global.WindowMenu.TOOLBARS) > 0); m.id_pressed.emit(Global.WindowMenu.TOOLBARS); m.hide(); await w(5); ok("toolbar dialog", t.toolbar_dialog.visible); t.toolbar_dialog.hide(); await w(3)
	# toolbars in the menu, and the zen mode
	var B = t.Bars; t._toggle_bar(B.DITHERING); await w(5); ok("bar hidden", ui.is_control_hidden(t.dithering_toolbar) and not t._is_bar_enabled(B.DITHERING) and not t.toolbars_submenu.is_item_checked(item(t.toolbars_submenu, B.DITHERING)))
	t._toggle_zen_mode(); await w(8); ok("zen", ui._get_panels().size() == 1); t._toggle_zen_mode(); await w(8); await check("after zen"); ok("zen keeps hidden bars", ui.is_control_hidden(t.dithering_toolbar) and not ui.is_control_hidden(t.brush_size_toolbar) and not ui.is_control_hidden(c("Palettes")))
	t._toggle_bar(B.DITHERING); await w(8); await check("bar window"); ok("bar as a window", isf("Dithering") and t._is_bar_enabled(B.DITHERING)); await wdrag("Dithering", Vector2(700, area().end.y - 4)); ok("bar docked", not isf("Dithering") and panel_of("Dithering").get_full_rect().size.y < 40); done()
