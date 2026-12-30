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
	for i in b.tab_count: if q.get_tab_title(i) == n: print("DBG tab ", b.get_global_rect(), b.get_tab_rect(i), b.get_global_transform(), q.get_global_rect(), b.tab_offset if "tab_offset" in b else 0); return b.global_position + b.get_tab_rect(i).get_center()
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
func _ready():
	await set_up(); await check("start"); var all = ["Tools", "Animation Timeline", "Palettes", "Color Picker", "Main toolbar", "Dithering", "Brush size", "Left Tool Options", "Right Tool Options", "Main Canvas"]
	for n in all:
		var q = panel_of(n); var g = q.title if q.title.visible else q.tabs_grip; ok("grip " + n, g.is_visible_in_tree() and gr(g).has_area() and gr(g).size.x >= 9)
	# a whole box to the left side
	var old = panel_of("Palettes").get_full_rect().size; await drag(title("Palettes"), area().position + Vector2(4, 400), true); await check("left")
	ok("palettes left %s %s" % [gr(panel_of("Palettes")), old], near(panel_of("Palettes").get_full_rect().position.x, 0) and same_leaf("Palettes", "Layer FX") and absf(panel_of("Palettes").get_full_rect().size.x - old.x) < 5); ok("full height", is_column(panel_of("Palettes").get_full_rect())); await shot("dk_left")
	# beside the canvas
	var r = gr(panel_of("Main Canvas")); await drag(title("Animation Timeline"), Vector2(r.end.x - 8, r.get_center().y)); await check("canvas right")
	ok("timeline right of the canvas", near(gr(panel_of("Animation Timeline")).position.x, gr(panel_of("Main Canvas")).end.x + 2))
	r = gr(panel_of("Main Canvas")); await drag(title("Color Picker"), Vector2(r.get_center().x, r.end.y - 8)); await check("canvas below"); ok("below the canvas", panel_of("Color Picker").get_full_rect().position.y > gr(panel_of("Main Canvas")).end.y and near(panel_of("Color Picker").get_full_rect().position.x, gr(panel_of("Main Canvas")).position.x))
	# the top and the bottom of a box, and a tab
	r = panel_of("Left Tool Options").get_full_rect(); await drag(title("Right Tool Options"), Vector2(r.get_center().x, r.end.y - 6)); await check("below a box"); ok("below", panel_of("Right Tool Options").get_full_rect().position.y > gr(panel_of("Left Tool Options")).end.y)
	r = gr(c("Left Tool Options")); await drag(title("Right Tool Options"), r.get_center()); await check("tab"); ok("tab", same_leaf("Right Tool Options", "Left Tool Options")); ok("shown tab", c("Right Tool Options").is_visible_in_tree())
	# a single tab leaves its box
	r = gr(panel_of("Main Canvas")); await drag(tabpos("Layer FX"), Vector2(r.get_center().x, r.position.y + 25)); await check("one tab"); ok("one tab %s %s %s %s" % [last, isf("Layer FX"), ui.layout.get_leaf_for_node(c("Layer FX")).names, panel_of("Main Canvas").get_full_rect()], not same_leaf("Palettes", "Layer FX") and not isf("Layer FX"))
	await shot("dk_mixed"); await relayout(); await check("reset")
	ok("reset", same_leaf("Palettes", "Layer FX") and near(panel_of("Main toolbar").get_full_rect().position.y, area().position.y))
	# toolbars
	await drag(title("Main toolbar"), Vector2(4, 500)); await check("toolbar left"); var q = panel_of("Main toolbar"); ok("vertical toolbar %s" % q.get_full_rect(), q.get_full_rect().size.x < 90 and q.title.side == SIDE_TOP); await shot("dk_toolbar")
	await drag(title("Main toolbar"), Vector2(700, area().end.y - 4)); await check("toolbar bottom"); q = panel_of("Main toolbar"); ok("bottom toolbar %s" % q.get_full_rect(), q.get_full_rect().size.y < 40 and near(q.get_full_rect().end.y, area().end.y) and q.title.side == SIDE_LEFT)
	r = gr(panel_of("Main Canvas")); await drag(title("Brush size"), Vector2(r.get_center().x, r.position.y + 5)); await check("toolbar above canvas"); ok("above the canvas %s" % panel_of("Brush size").get_full_rect(), panel_of("Brush size").get_full_rect().size.y < 40 and gr(panel_of("Brush size")).end.y <= gr(panel_of("Main Canvas")).position.y)
	get_window().size = Vector2i(1300, 800); await w(12); await check("smaller window"); ok("toolbars keep their height", panel_of("Brush size").get_full_rect().size.y < 40 and panel_of("Main toolbar").get_full_rect().size.y < 40)
	done()
