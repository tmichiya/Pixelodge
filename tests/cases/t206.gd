# columns of panels beside each other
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
		if fw == null and x.visible and not ps.any(func(q): return q.get_contents()[q.current_tab] == x): bad.append("above other tabs " + x.name)
	for i in ps.size():
		var r = ps[i].get_full_rect(); if not area().grow(1).encloses(r) and sum_ok: bad.append("outside %s %s" % [ps[i].get_contents().map(func(x): return x.name), r])
		for k in i: if ps[k].get_full_rect().grow(-1.5).intersects(r.grow(-1.5)) and sum_ok: bad.append("overlap %s %s" % [ps[i].get_contents().map(func(x): return x.name), ps[k].get_contents().map(func(x): return x.name)])
		var cc = ps[i].get_contents()[ps[i].current_tab]; if not cc.is_visible_in_tree() or not ps[i].get_child_rect().grow(1.5).encloses(gr(cc)) and not cc is ScrollContainer or gr(cc).position.distance_to(ps[i].get_child_rect().position) > (18.0 if cc.is_in_group("PaddedPanels") else 1.5): bad.append("content " + cc.name)
	ok("consistent after " + what + " " + str(bad).left(400), bad.is_empty())
var sum_ok = true
func full(n): return panel_of(n).get_full_rect()
func scr(p): return get_window().position + Vector2i(ui._get_screen_transform() * p)
func wdrop(n, p): # drops the window of a panel with its title bar at p
	var f = ui.get_floating_window(c(n)); f.dragged.emit(scr(p)); await w(2); tgt = ui._drag_n_drop_panel; last = [tgt.visible, tgt._target_rect]; is_col = tgt._is_column
	f.dropped.emit(scr(p), false); await w(10)
var is_col = false
func drop(n, p, release = true, pic = ""): await drag(title(n), p, false, pic); is_col = tgt._is_column; if release: await ev(p, false); await w(10)
func bottom(): return area().end.y
func top_y(): return full("Tools").position.y
func side(n): # the area of all panels that are in the same column
	var node = ui.layout.get_leaf_for_node(c(n)); while node.parent and not node.parent.is_horizontal(): node = node.parent
	return ui._get_visible_rect(node)
func same(a, b, d = 1.1): return absf(a.position.x - b.position.x) <= d and absf(a.end.x - b.end.x) <= d and absf(a.position.y - b.position.y) <= d and absf(a.end.y - b.end.y) <= d
func is_full(r): return near(r.position.y, top_y()) and near(r.end.y, bottom())
func widths(names): return names.map(func(n): return roundf(side(n).size.x))
func column(what, n): ok("%s: column %s %s %s" % [what, is_col, last[1], full(n)], is_col and same(last[1], full(n)) and is_full(full(n)))
func border(a, b): # moves the border at the right side of a by b pixels
	var p = Vector2(side(a).end.x + 1, area().get_center().y); await ev(p, null, 0); await ev(p, true); await ev(p + Vector2(b * .5, 0)); await ev(p + Vector2(b, 0)); await ev(p + Vector2(b, 0), false); await w(6)
func tree(): return LayoutFiles.to_text(ui.layout)
func _ready():
	await set_up(); var y = area().get_center().y; var right = area().end.x - 1
	# two columns at the right side, and the canvas gives the space
	var canvas = side("Main Canvas").size.x; var pal = full("Palettes").size.x; var tools = side("Tools"); var picker = side("Color Picker").size.x; var before = tree()
	await drop("Palettes", Vector2(right - 5, y), true, "col_end"); column("right end", "Palettes"); await shot("col_a"); await check("a")
	ok("as wide as before %s %s" % [pal, full("Palettes")], near(full("Palettes").size.x, pal)); ok("others keep their width", side("Tools") == tools and near(side("Color Picker").size.x, picker)); ok("canvas is narrower", near(side("Main Canvas").size.x, canvas - pal - 2)); ok("beside the timeline", near(side("Main Canvas").end.x, full("Animation Timeline").end.x) and full("Palettes").encloses(Rect2(full("Palettes").position.x, full("Animation Timeline").position.y, 5, 5)))
	# only both sides of a border change
	var old = widths(["Tools", "Main Canvas", "Color Picker", "Palettes"]); await border("Color Picker", -40); var now = widths(["Tools", "Main Canvas", "Color Picker", "Palettes"]); ok("border %s %s" % [old, now], now == [old[0], old[1], old[2] - 40, old[3] + 40])
	await border("Main Canvas", 30); var now2 = widths(["Tools", "Main Canvas", "Color Picker", "Palettes"]); ok("border of the canvas %s" % [now2], now2 == [now[0], now[1] + 30, now[2] - 30, now[3]])
	await border("Main Canvas", 900); var now3 = widths(["Tools", "Main Canvas", "Color Picker", "Palettes"]); ok("not further than the next column %s" % [now3], now3[3] == now2[3] and now3[0] == now2[0] and now3[2] > 20); await border("Main Canvas", now2[1] - now3[1]); ok("back %s" % [widths(["Tools", "Main Canvas", "Color Picker", "Palettes"])], widths(["Tools", "Main Canvas", "Color Picker", "Palettes"]) == now2)
	# hiding, showing
	old = now2; for n in ["Palettes", "Layer FX"]: ui.set_control_hidden(c(n), true)
	await w(6); ok("canvas gets the space %s %s" % [old, widths(["Tools", "Main Canvas", "Color Picker"])], widths(["Tools", "Color Picker"]) == [old[0], old[2]] and near(side("Main Canvas").size.x, old[1] + old[3] + 2)); await shot("hid")
	for n in ["Palettes", "Layer FX"]: ui.set_control_hidden(c(n), false)
	await w(6); ok("comes back %s" % [widths(["Tools", "Main Canvas", "Color Picker", "Palettes"])], widths(["Tools", "Main Canvas", "Color Picker", "Palettes"]) == old)
	t.zen_mode = true; await w(8); t.zen_mode = false; await w(8); ok("zen mode %s" % [widths(["Tools", "Main Canvas", "Color Picker", "Palettes"])], widths(["Tools", "Main Canvas", "Color Picker", "Palettes"]) == old)
	# window and back
	ui.make_group_floating(panel_of("Palettes").get_contents()); await w(10); ok("canvas gets it again %s" % [widths(["Tools", "Main Canvas", "Color Picker"])], near(side("Main Canvas").size.x, old[1] + old[3] + 2)); await wdrop("Palettes", Vector2(right - 60, y)); ok("home %s %s" % [last[1], full("Palettes")], not isf("Palettes") and same(last[1], full("Palettes")) and widths(["Tools", "Main Canvas", "Color Picker", "Palettes"]) == old)
	# B: a second column at the left side, from a window
	ui.make_group_floating(panel_of("Color Picker").get_contents()); await w(10); var ww = ui.get_floating_window(c("Color Picker")); await wdrop("Color Picker", Vector2(side("Tools").end.x + 6, y)); column("window beside the tools", "Color Picker"); ok("order", side("Tools").end.x < full("Color Picker").position.x and full("Color Picker").end.x < side("Main Canvas").position.x); await check("b"); await shot("col_b")
	ok("two columns on both sides", [["Tools", "Color Picker", "Main Canvas", "Right Tool Options", "Palettes"]].all(func(l): return range(1, 5).all(func(i): return side(l[i]).position.x > side(l[i - 1]).end.x) and l.all(func(n): return n in ["Main Canvas", "Left Tool Options"] or is_full(side(n)))))
	# the inside of a column still works as before
	await drop("Left Tool Options", full("Palettes").get_center() + Vector2(0, full("Palettes").size.y * .45)); ok("in a column", not is_col and near(side("Palettes").size.x, side("Left Tool Options").size.x) and full("Left Tool Options").position.y > full("Palettes").position.y); await check("stacked")
	var cr = full("Main Canvas"); await drop("Left Tool Options", Vector2(cr.end.x - 31, cr.get_center().y)); ok("beside the canvas only %s %s %s %s" % [is_col, full("Left Tool Options"), full("Main Canvas"), bottom()], not is_col and near(full("Left Tool Options").position.y, full("Main Canvas").position.y) and full("Left Tool Options").end.y < bottom() - 60)
	# beside the canvas, next to the timeline
	await drop("Left Tool Options", Vector2(full("Animation Timeline").end.x - 8, full("Animation Timeline").get_center().y)); column("next to the timeline", "Left Tool Options")
	# empty column
	var text = widths(["Tools", "Color Picker", "Palettes"]); var cw = side("Main Canvas").size.x; var lw = side("Left Tool Options").size.x; await drag(title("Left Tool Options"), gr(panel_of("Palettes").title if panel_of("Palettes").title.visible else panel_of("Palettes").tabs_grip).get_center()); ok("removed %s %s %s" % [text, cw, lw], same_leaf("Left Tool Options", "Palettes") and widths(["Tools", "Color Picker", "Palettes"]) == text and near(side("Main Canvas").size.x, cw + lw + 2)); await check("removed")
	# a whole column can be moved, and stays when it is dropped beside itself
	var pw = full("Palettes").size.x; await drop("Palettes", Vector2(full("Palettes").position.x + 8, y)); ok("stays", not is_col and near(full("Palettes").size.x, pw)); await drop("Palettes", Vector2(area().position.x + 3, y)); column("left end", "Palettes"); ok("same width", near(full("Palettes").size.x, pw) and full("Palettes").position.x < side("Tools").position.x); await check("moved")
	# more columns than two
	await drop("Right Tool Options", Vector2(right - 3, y)); await drag(tabpos("Left Tool Options"), Vector2(right - 3, y)); is_col = true; column("third", "Left Tool Options"); ok("canvas is wide enough %s" % side("Main Canvas").size.x, side("Main Canvas").size.x >= 200); await check("many"); await shot("col_many")
	# locks
	old = widths(["Palettes", "Tools", "Color Picker", "Main Canvas"]); ui.set_size_locked([c("Color Picker")], true); await w(8); await border("Tools", -200); ok("locked %s" % [widths(["Color Picker"])], widths(["Color Picker"])[0] == old[2])
	var cp = side("Color Picker"); await drop("Animation Timeline", Vector2(right - 3, y)); column("beside a lock", "Animation Timeline"); ok("lock keeps its size", near(side("Color Picker").size.x, cp.size.x)); ui.set_window_locked([c("Color Picker")], true); await ev(title("Color Picker"), true); await ev(title("Color Picker") + Vector2(30, 5)); await ev(title("Color Picker") + Vector2(90, 5)); ok("cannot be dragged", not get_viewport().gui_is_dragging()); await ev(title("Color Picker"), false); ui.set_window_locked([c("Color Picker")], false)
	# saving, export and import
	var all = ["Palettes", "Tools", "Color Picker", "Main Canvas", "Right Tool Options", "Left Tool Options", "Animation Timeline"]; old = widths(all); text = tree(); var file = "user://columns.pxlayout"; t.layout_commands.export_file(ProjectSettings.globalize_path(file)); var first = t.selected_layout; var saved = ResourceLoader.load(ui.layout.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP); ok("saved", LayoutFiles.to_text(saved) == text)
	await relayout(); ok("reset", tree() == before); t.layout_commands.import_file(ProjectSettings.globalize_path(file)); await w(12); ok("imported %s %s" % [old, widths(all)], tree() == text and widths(all) == old); await check("import"); t._on_delete_layout_confirmation_confirmed(); await w(6); DirAccess.remove_absolute(file)
	# other layouts, with rows that are as wide as the window
	for k in Global.layouts.size(): 
		var ln = Global.layouts[k].resource_path.get_file(); t._layouts_submenu_id_pressed(k); t._layouts_submenu_id_pressed(Global.layouts.size() + 3); await w(12); if ln == "Tallscreen.tres": var tr = tree(); await w(5); await drop("Tools", Vector2(right - 3, y)); ok("tall %s %s" % [last, full("Tools")], is_col and (last[1] == full("Tools"))); await check("tall"); t._layouts_submenu_id_pressed(Global.layouts.size() + 3); await w(8); ok("tall again", tree() == tr)
	await relayout()
	# toolbars
	await drop("Main toolbar", Vector2(area().position.x + 5, y)); ok("toolbar %s %s" % [last, full("Main toolbar")], is_col and same(last[1], full("Main toolbar")) and near(full("Main toolbar").size.y, area().size.y)); await check("toolbar"); await relayout()
	# small window and other scales
	for v in [[Vector2i(900, 620), 1.0], [Vector2i(1920, 1080), 1.5], [Vector2i(1200, 800), 1.5]]:
		var o = Global.shrink if "shrink" in Global else 1.0; get_window().size = v[0]; get_window().content_scale_factor = v[1]; await w(12); y = area().get_center().y; right = area().end.x - 1; await relayout()
		await drop("Palettes", Vector2(right - 6, y), true, "col_p%s_%s" % [v[0].x, v[1]]); column("%s" % [v], "Palettes"); await drop("Color Picker", Vector2(side("Tools").end.x + 5, y))
		if v[0].x == 1920: column("%s left" % [v], "Color Picker")
		else: ok("%s no space, so it gets a window" % [v], not is_col and isf("Color Picker"))
		print("DBG ", v, widths(["Tools", "Color Picker", "Main Canvas", "Left Tool Options", "Palettes"]), area().size); await shot("col_%s_%s" % [v[0].x, v[1]]); await check("%s" % [v])
	get_window().size = Vector2i(1600, 1000); get_window().content_scale_factor = 1; await w(12); await relayout()
	# languages that are written from right to left
	var loc = TranslationServer.get_locale(); TranslationServer.set_locale("ar"); await w(12); ok("right to left", ui.is_layout_rtl()); y = area().get_center().y
	await drop("Palettes", Vector2(area().position.x + 5, y)); column("right to left, end", "Palettes"); old = widths(["Tools", "Color Picker", "Palettes"]); await border("Main Canvas", 40); ok("right to left, border", widths(["Tools", "Color Picker", "Palettes"]) == [old[0], old[1] - 40, old[2]])

	await drop("Color Picker", Vector2(side("Tools").end.x + 6, y)); column("right to left, boundary", "Color Picker"); await check("right to left"); await shot("col_rtl"); TranslationServer.set_locale(loc); await w(8); await relayout()
	# below a panel that is as wide as the window, and in layouts that have a column beside the main toolbar
	await drop("Animation Timeline", Vector2(area().get_center().x, bottom() - 4)); await check("wide row"); ok("wide row", near(full("Animation Timeline").size.x, area().size.x)); await drop("Palettes", Vector2(side("Main Canvas").end.x - 6, full("Main Canvas").get_center().y)); ok("above the row %s %s" % [last[1], full("Palettes")], is_col and same(last[1], full("Palettes")) and near(full("Palettes").end.y, full("Animation Timeline").position.y - 2)); await check("above the row"); await relayout()
	var leaf = ui.layout.split_with_leaf(ui.layout.root, 1, .8); ui.layout.move_node_to_leaf(c("Palettes"), leaf, 0); await w(8); ok("beside the toolbar", full("Main toolbar").end.x < full("Palettes").position.x); old = widths(["Tools", "Color Picker", "Palettes"]); await drop("Left Tool Options", Vector2(side("Main Canvas").end.x - 6, y)); column("inside", "Left Tool Options"); ok("inside %s %s" % [old, widths(["Tools", "Color Picker", "Palettes"])], widths(["Tools", "Color Picker", "Palettes"]) == old); await check("inside"); await relayout(); done()
