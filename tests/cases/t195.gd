# the menu of the panels: gears on the toolbars, and the right button where a panel is empty
var ui; var top
const EMPTY = preload("res://addons/dockable_container/empty_area.gd")
func n(k): return top.ui_elements.filter(func(e): return e.name == k)[0]
func pan(k): return ui._get_panel_of(n(k))
func gear(k): return pan(k).title._menu_button
func send(vp, p, button, down): var e = InputEventMouseButton.new(); e.button_index = button; e.pressed = down; e.position = p; e.global_position = p; vp.push_input(e, true); await w(2)
func move(vp, p): var e = InputEventMouseMotion.new(); e.position = p; e.global_position = p; vp.push_input(e, true); await w(1)
func click(p, button := 2, vp = null): vp = vp if vp else get_viewport(); ui._menu.hide(); ui._menu_contents.clear(); await move(vp, p); await send(vp, p, button, true); await send(vp, p, button, false)
func opened(k): var r = ui._menu.visible and ui._menu_contents.map(func(c): return c.name) == [StringName(k)]; ui._menu.hide(); return r
func closed():
	var r = not ui._menu.visible
	for x in get_tree().root.find_children("*", "PopupMenu", true, false): x.hide()
	return r
func beside(k): var p = pan(k); var b = gear(k).get_global_rect(); var f = p.get_full_rect(); return gear(k).visible and b.size.x >= 24 and absf(b.end.x - f.end.x) < 1.1 and absf(b.size.y - f.size.y) < 1.1 and not n(k).get_global_rect().grow(-.5).intersects(b) and n(k).find_children("*", "BaseButton", true, false).all(func(x): return not x.is_visible_in_tree() or not x.get_global_rect().has_area() or not x.get_global_rect().intersects(b.grow(-.5)))
func _ready():
	await start(); await full_layouts(); top = Global.top_menu_container; ui = top.main_ui; await fresh(); get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1600, 1000); await w(12)
	var bars = ["Main toolbar", "Brush size", "Dithering"]
	for k in bars: ui.set_control_hidden(n(k), false); if ui.get_floating_window(n(k)): ui.make_docked(n(k))
	await w(10)
	for k in bars:
		ok("gear beside %s" % k, beside(k)); ok("one row %s" % pan(k).get_full_rect().size, pan(k).get_full_rect().size.y < 40)
		await click(gear(k).get_global_rect().get_center(), 1); ok("gear opens the menu %s" % k, opened(k)); await click(gear(k).get_global_rect().get_center()); ok("right button on the gear %s" % k, opened(k))
		await click(pan(k).title.get_global_rect().get_center()); ok("dots %s" % k, opened(k))
		await click(Vector2(gear(k).get_global_rect().position.x - 6, n(k).get_global_rect().get_center().y) if k != "Main toolbar" else Vector2(1150, n(k).get_global_rect().get_center().y)); ok("empty part of %s" % k, opened(k))
	for sz in [Vector2i(1000, 900), Vector2i(760, 900), Vector2i(1600, 1000)]: get_window().size = sz; await w(12); for k in bars: ok("no overlap at %s %s %s" % [sz, k, pan(k).get_full_rect().size], beside(k))
	for s in [1.5, 1.0]: get_window().content_scale_factor = s; await w(10); for k in bars: ok("no overlap at scale %s %s" % [s, k], beside(k))
	# buttons of a toolbar keep the right button
	var b = n("Brush size")._container.get_child(4); Tools.assign_tool("Pencil", MOUSE_BUTTON_RIGHT); await w(3); await move(get_viewport(), b.get_global_rect().get_center())
	for down in [true, false]: var e = InputEventMouseButton.new(); e.button_index = 2; e.pressed = down; e.position = get_window().get_final_transform() * b.get_global_rect().get_center(); e.global_position = e.position; Input.parse_input_event(e); await w(3)
	ok("brush size with the right button", closed() and Tools.get_tool(MOUSE_BUTTON_RIGHT).tool_node.get_brush_size() == 5)
	# empty parts of the other panels
	var pal = pan("Palettes"); ui.set_control_as_current_tab(n("Palettes")); await w(4); var r = pal.get_full_rect(); await click(r.end - Vector2(60, 20)); ok("palettes", opened("Palettes"))
	await click(pal.get_header_rect().get_center() + Vector2(60, 0)); ok("beside the tabs", opened("Palettes"))
	var grid = n("Palettes").find_children("*", "GridContainer", true, false).filter(func(x): return x is PaletteGrid)[0]; await click(grid.get_child(1).get_global_rect().get_center()); ok("colors keep their right click", closed() and not EMPTY.is_empty(grid.get_child(1), n("Palettes"), grid.get_child(1).get_global_rect().get_center()))
	r = n("Animation Timeline").get_global_rect(); await click(r.end - Vector2(60, 10)); ok("timeline", opened("Animation Timeline"))
	for x in [Global.animation_timeline.layer_vbox.get_child(0), Global.animation_timeline.frame_hbox.get_child(0), Global.animation_timeline.cel_vbox.get_child(0).get_child(0)]: await click(x.get_global_rect().get_center()); ok("timeline %s" % x.get_class(), closed())
	await click(pan("Tools").get_full_rect().end - Vector2(12, 8)); ok("tools", opened("Tools"))
	r = n("Main Canvas").get_global_rect(); await click(r.get_center()); ok("canvas", closed()); await click(r.position + Vector2(5, 5)); ok("rulers", closed()); await click(pan("Main Canvas").title.get_global_rect().get_center()); ok("title of the canvas", opened("Main Canvas"))
	# the menu is at the mouse
	var q = pal.get_full_rect().end - Vector2(300, 30); await click(q); var want = Vector2(get_window().get_final_transform() * q) + (Vector2.ZERO if ui._menu.is_embedded() else Vector2(get_window().position)); ok("position %s %s" % [ui._menu.position, want], ui._menu.visible and (Vector2(ui._menu.position) - want).length() < 6); ui._menu.hide()
	# windows
	for k in ["Brush size", "Palettes"]:
		ui.make_floating(n(k), get_window().position + Vector2i(80, 80)); await w(10); var f = ui.get_floating_window(n(k)); f.size = Vector2i(700, 260); await w(6); ok("gear of the window %s" % k, f._menu_button.is_visible_in_tree() and f._menu_button.size.x >= 24)
		await click(f._menu_button.get_global_rect().get_center(), 1, f); ok("gear in the window %s" % k, opened(k)); await click(Vector2(f.size) / f.content_scale_factor - Vector2(30, 20), 2, f); ok("empty part of the window %s" % k, opened(k)); ui.make_docked(n(k)); await w(8)
	# a toolbar in a column
	ui.layout.split_with_node(ui.layout.root, n("Brush size"), DockableLayout.MARGIN_LEFT, 0.0); ui._layout_dirty = true; ui.queue_sort(); await w(12)
	var p = pan("Brush size"); ok("vertical %s" % p.get_full_rect(), p.title.side == SIDE_TOP and p.get_full_rect().size.y > 400 and gear("Brush size").visible and not gear("Brush size").get_global_rect().grow(-.5).intersects(n("Brush size").get_global_rect()))
	await click(gear("Brush size").get_global_rect().get_center(), 1); ok("vertical gear", opened("Brush size")); await click(p.get_full_rect().end - Vector2(p.get_full_rect().size.x / 2, 30)); ok("vertical, empty part", opened("Brush size")); done()
