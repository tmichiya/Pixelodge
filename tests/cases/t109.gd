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
	await start(); t = Global.top_menu_container; ui = t.main_ui; native = FloatingWindow.can_be_native()
	get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1600, 1000); get_window().position = Vector2i(5200, 60)
	await w(12); await fresh(Vector2i(48, 32)); await relayout()
func relayout():
	for i in Global.layouts.size(): if Global.layouts[i].resource_path.get_file().get_basename() == "EDGE3": t._layouts_submenu_id_pressed(i); t._layouts_submenu_id_pressed(Global.layouts.size() + 3)
	await w(12)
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
func _ready(): # panels of extensions
	await set_up(); var api = get_node("/root/ExtensionsApi"); var x = Label.new(); x.text = "extension"; x.name = "MyExt"; api.panel.add_node_as_tab(x); await w(8); await check("added"); t = Global.top_menu_container
	ok("not in a toolbar %s" % panel_of("MyExt").leaf.names, not "Main toolbar" in panel_of("MyExt").leaf.names); ok("in the panels", x in t.ui_elements and x.get_parent() == ui and panel_of("MyExt") != null)
	await drag(tabpos("MyExt") if panel_of("MyExt").tabs_visible else title("MyExt"), gr(panel_of("Main Canvas")).get_center()); await check("ext window"); ok("floats", isf("MyExt"))
	ui.hide_by_user(x); await w(5); ok("hidden", ui.is_control_hidden(x)); t.panels_submenu.id_pressed.emit(t.ui_elements.find(x)); await w(8); ok("shown", isf("MyExt"))
	ui.make_docked(x); await w(8); await check("ext docked"); ok("docked", not isf("MyExt"))
	api.panel.remove_node_from_tab(x); await w(8); await check("removed"); ok("removed", not "MyExt" in ui.layout.get_names() and not x in t.ui_elements)
	x = Label.new(); x.name = "MyExt2"; api.panel.add_node_as_tab(x); await w(8); ui.make_floating(x); await w(8); api.panel.remove_node_from_tab(x); await w(8); await check("removed window"); ok("no window left", fws().is_empty()); ok("removed from its window", not "MyExt2" in ui.layout.get_names()); done()
# the hidden window of the animation preview always exists
func fws(): return ui._get_floating_windows().filter(func(f): return f.visible or not f.contents.any(func(c): return c.name in ["Animation Preview", "Layer Properties"]))
func dws(l): return l.windows.keys().filter(func(k): return k not in ["Animation Preview", "Layer Properties"])
