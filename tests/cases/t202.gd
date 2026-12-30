# the settings of the mouse: wheel, buttons of the pencil, middle button, and Ctrl + click on a layer
const WA := MouseControls.WheelAction
const PI_ := MouseControls.PenInput
const PA := MouseControls.PenAction
var cam; var mc; var pr; var held := []
func at_px(x, y): return cam.viewport_container.get_global_rect().position + cam.viewport.canvas_transform * Vector2(x + .5, y + .5)
func flags(e): e.ctrl_pressed = KEY_CTRL in held; e.shift_pressed = KEY_SHIFT in held; e.alt_pressed = KEY_ALT in held; return e
# the canvas reads the position of the real mouse, so it gets the event from here
func to_canvas(e): Global.canvas.current_pixel = cam.viewport.canvas_transform.affine_inverse() * (e.position - cam.viewport_container.get_global_rect().position); Tools.handle_draw(Vector2i(Global.canvas.current_pixel.floor()), e)
func hold(keys):
	for k in held.duplicate() + keys:
		if (k in held) == (k in keys): continue
		var d = k in keys
		if d: held.append(k)
		else: held.erase(k)
		var e = flags(InputEventKey.new()); e.keycode = k; e.physical_keycode = k; e.pressed = d
		if k == KEY_CTRL: e.ctrl_pressed = false
		if k == KEY_ALT: e.alt_pressed = false
		Input.parse_input_event(e); await w(1)
func move(pos, mask = 0, rel = Vector2(1, 1)): var e = flags(InputEventMouseMotion.new()); e.position = pos; e.global_position = pos; e.relative = rel; e.button_mask = mask; Input.parse_input_event(e); await w(1); to_canvas(e); await w(1)
func button(pos, b, d):
	var e = flags(InputEventMouseButton.new()); e.button_index = b; e.pressed = d; e.position = pos; e.global_position = pos; e.button_mask = (1 << (b - 1)) if d else 0; e.factor = 1.0; Input.parse_input_event(e); await w(1)
	if b in [1, 2]: to_canvas(e)
	await w(1)
func wheel(b, keys = [], pos = at_px(4, 3)): await hold(keys); await move(pos); await button(pos, b, true); await button(pos, b, false); await hold([])
func click(x, y, b = 1, keys = []): await hold(keys); await move(at_px(x, y)); await button(at_px(x, y), b, true); await button(at_px(x, y), b, false); await hold([])
func pull(a, c, b = 1, keys = [], late = false):
	if not late: await hold(keys)
	await move(at_px(a.x, a.y)); await button(at_px(a.x, a.y), b, true)
	if late: await hold(keys)
	var m = 1 << (b - 1); var A = at_px(a.x, a.y); var B = at_px(c.x, c.y); var last = A
	for i in 4: var q = A.lerp(B, (i + 1) / 4.0); await move(q, m, q - last); last = q
	await button(B, b, false); await hold([])
func tool(n, b = MOUSE_BUTTON_LEFT): Tools.assign_tool(n, b); await w(3); return Tools.get_tool(b).tool_node
func view(): cam.camera_angle = 0.0; cam.zoom = Vector2.ONE * 30; cam.offset = Vector2(4, 3); await w(2)
func hx(x, y, l = pr.current_layer): var c = pr.frames[0].cels[l]; var q = Vector2i(x, y) - c.offset; return c.image.get_pixelv(q).to_html() if Rect2i(Vector2i.ZERO, c.image.get_size()).has_point(q) else "00000000"
func left(): return Tools.get_assigned_color(MOUSE_BUTTON_LEFT).to_html(false)
func right(): return Tools.get_assigned_color(MOUSE_BUTTON_RIGHT).to_html(false)
func to(l): pr.selected_cels.clear(); pr.change_cel(0, l)
func pause(): await get_tree().create_timer(.45).timeout
func option(grid, row): return grid.get_child(row * 2 + 1)
func choose(o, id): var i = o.get_item_index(id); o.select(i); o.item_selected.emit(i); await w(1)
func _ready():
	await start(); mc = Tools.mouse_controls; mc.reset(); cam = Global.camera; Global.canvas.set_process_input(false); var smooth = Global.smooth_zoom; Global.smooth_zoom = false; var mm = ScrollModeMenu.scroll_mode; ScrollModeMenu.scroll_mode = ScrollModeMenu.ScrollMode.FREE
	pr = await fresh(Vector2i(8, 6)); await view(); var pen = await tool("Pencil"); await tool("Eraser", MOUSE_BUTTON_RIGHT); pen.set_brush_size(3); await w(2)
	# wheel
	var U = MOUSE_BUTTON_WHEEL_UP; var D = MOUSE_BUTTON_WHEEL_DOWN; await wheel(U); ok("wheel zooms in %s" % cam.zoom.x, cam.zoom.x > 30 and pen.get_brush_size() == 3); await wheel(D); var z1 = cam.zoom.x; await wheel(D); ok("wheel zooms out %s" % [[z1, cam.zoom.x, get_viewport().gui_get_hovered_control(), get_window().has_focus(), get_tree().root.find_children("*", "Window", true, false).filter(func(q): return q.visible).map(func(q): return [q.name, q.position, q.size]), mc.wheel, held, Global.can_draw, at_px(4, 3), Input.is_key_pressed(KEY_SPACE)]], cam.zoom.x < 30); await view()
	await wheel(U, [KEY_CTRL]); ok("Ctrl makes the pen larger %s" % pen.get_brush_size(), pen.get_brush_size() == 4 and is_equal_approx(cam.zoom.x, 30)); ok("the option shows it", pen.get_node("Brush/BrushSize").value == 4)
	await wheel(D, [KEY_CTRL]); await wheel(D, [KEY_CTRL]); ok("and smaller", pen.get_brush_size() == 2); await wheel(U, [KEY_CTRL, KEY_SHIFT]); ok("Ctrl+Shift %s" % pen.get_brush_size(), pen.get_brush_size() == 3)
	var o = cam.offset; await wheel(U, [KEY_SHIFT]); ok("Shift scrolls horizontally", cam.offset.x < o.x and is_equal_approx(cam.offset.y, o.y)); await view(); await wheel(D, [KEY_ALT]); ok("Alt scrolls vertically", cam.offset.y > o.y and is_equal_approx(cam.offset.x, o.x) and Tools.get_tool(1).tool_node.name == "Pencil"); await view(); pen = Tools.get_tool(1).tool_node
	mc.set_wheel_action(4, WA.BRUSH_SIZE); await wheel(U, [KEY_ALT]); pen = Tools.get_tool(1).tool_node; ok("Alt can change the size", pen.name == "Pencil" and pen.get_brush_size() == 4); mc.reset(); pen.set_brush_size(3)
	await wheel(U, [KEY_SPACE]); ok("Space zooms", cam.zoom.x > 30); await view()
	for t in ["Eraser", "LineTool", "Spray", "Text", "RectangleTool"]:
		var n = await tool(t); var s = n.find_children("*", "", true, false).filter(func(x): return x is ValueSlider and x.global_increment_action == "brush_size_increment")[0]; var v = s.value; await wheel(U, [KEY_CTRL]); ok("size of %s %s" % [t, s.value], s.value == v + 1)
	var er = await tool("Eraser"); er.get_node("OpacitySlider").value = er.get_node("OpacitySlider").max_value; await w(1); var op = er.get_node("OpacitySlider").value; mc.set_wheel_action(1, WA.OPACITY); await wheel(D, [KEY_CTRL]); ok("opacity of the eraser", er.get_node("OpacitySlider").value < op); er.get_node("OpacitySlider").value = op; pen = await tool("Pencil")
	Tools.assign_color(Color.RED, MOUSE_BUTTON_LEFT, false); await wheel(D, [KEY_CTRL]); ok("opacity of the color %s" % Tools.get_assigned_color(1).a, is_equal_approx(Tools.get_assigned_color(1).a, .95)); await wheel(U, [KEY_CTRL]); ok("back to 1", Tools.get_assigned_color(1).a == 1.0)
	mc.set_wheel_action(1, WA.ROTATE); await wheel(U, [KEY_CTRL]); ok("rotate %s" % cam.camera_angle_degrees, is_equal_approx(cam.camera_angle_degrees, 5)); await view()
	Global.animation_timeline.add_frame(); await w(3); mc.set_wheel_action(1, WA.FRAME); await wheel(U, [KEY_CTRL]); ok("previous frame", pr.current_frame == 0); await wheel(U, [KEY_CTRL]); ok("stops at the first", pr.current_frame == 0); await wheel(D, [KEY_CTRL]); ok("next frame", pr.current_frame == 1); to(0); await w(2)
	Global.animation_timeline.on_add_layer_list_id_pressed(0); await w(3); mc.set_wheel_action(1, WA.LAYER); await wheel(D, [KEY_CTRL]); ok("layer below", pr.current_layer == 0); await wheel(U, [KEY_CTRL]); ok("layer above", pr.current_layer == 1)
	Palettes.current_palette_select_color(1, 0); mc.set_wheel_action(1, WA.PALETTE_COLOR); await wheel(D, [KEY_CTRL]); ok("next color of the palette", Palettes.left_selected_color == 1); await wheel(U, [KEY_CTRL]); await wheel(U, [KEY_CTRL]); ok("first color", Palettes.left_selected_color == 0)
	mc.set_wheel_action(1, WA.NONE); var b0 = pen.get_brush_size(); await wheel(U, [KEY_CTRL]); ok("nothing", pen.get_brush_size() == b0 and is_equal_approx(cam.zoom.x, 30)); mc.reset()
	var tiny = 0; mc._step_remainder = 0.0
	for i in 8: tiny += mc._get_steps(.25)
	ok("fine wheels %s" % tiny, tiny == 2); mc._step_remainder = 0.0
	# Ctrl + click selects a layer
	pr.layers[0].name = "low"; to(0); await w(2); paint(dots({Vector2i(1, 1): Color.RED, Vector2i(2, 1): Color.RED, Vector2i(5, 4): Color.RED})); to(1); await w(2); paint(dots({Vector2i(2, 1): Color.BLUE})); pen.set_brush_size(1); Tools.assign_color(Color.GREEN, 1, false); await w(3)
	var before = pr.frames[0].cels[1].image.get_data(); await click(1, 1, 1, [KEY_CTRL]); ok("Ctrl + click selects the layer below", pr.current_layer == 0 and hx(1, 1, 0) == "ff0000ff"); await click(2, 1, 1, [KEY_CTRL]); ok("the topmost one", pr.current_layer == 1)
	await click(7, 0, 1, [KEY_CTRL]); ok("nothing on an empty point", pr.current_layer == 1 and pr.frames[0].cels[1].image.get_data() == before); pr.layers[1].opacity = 0.0; await click(2, 1, 1, [KEY_CTRL]); ok("not a transparent layer", pr.current_layer == 0); pr.layers[1].opacity = 1.0; pr.layers[1].visible = false; to(1); await click(2, 1, 1, [KEY_CTRL]); ok("not a hidden layer", pr.current_layer == 0); pr.layers[1].visible = true
	for t in ["Eraser", "RectangleTool", "LineTool", "Move", "Gradient"]: await tool(t); to(1); await w(1); await click(1, 1, 1, [KEY_CTRL]); ok("%s selects the layer" % t, pr.current_layer == 0 and hx(1, 1, 0) == "ff0000ff")
	to(1); await tool("RectangleTool"); Tools.get_tool(1).tool_node.set("_thickness", 1); paint(dots({})); Tools.assign_color(Color.GREEN, 1, false); await pull(Vector2i(4, 3), Vector2i(5, 4), 1, [KEY_CTRL], true); ok("Ctrl during a drag draws from the center", pr.current_layer == 1 and hx(3, 2) == "00ff00ff" and pr.layers.size() == 2); await undo(); to(1); await w(2); paint(dots({Vector2i(2, 1): Color.BLUE}))
	for t in ["Bucket", "Shading", "ColorPicker", "RectSelect"]: await tool(t); to(1); await w(1); await click(1, 1, 1, [KEY_CTRL]); ok("%s does not" % t, pr.current_layer == 1); Global.canvas.selection.clear_selection()
	await tool("Shading"); to(1); await w(1); paint(dots({Vector2i(2, 1): Color.BLUE})); await click(1, 1, 1, [KEY_CTRL, KEY_ALT]); ok("Ctrl+Alt with another tool", pr.current_layer == 0)
	for i in 30: Global.animation_timeline.on_add_layer_list_id_pressed(0)
	await w(5); pen = await tool("Pencil"); await click(1, 1, 1, [KEY_CTRL]); await w(5); var tl = Global.animation_timeline; var row = tl.layer_vbox.get_child(pr.layers.size() - 1); ok("the row is visible", pr.current_layer == 0 and tl.timeline_scroll.get_global_rect().grow(1).encloses(Rect2(row.get_global_rect().position, Vector2(1, row.size.y))))
	# buttons of the pencil
	pr = await fresh(Vector2i(8, 6)); await view(); paint(dots({Vector2i(1, 1): Color.RED, Vector2i(2, 1): Color.BLUE})); await w(2); Tools.assign_color(Color.GREEN, 1, false); Tools.assign_color(Color.WHITE, 2, false)
	await click(1, 1, 2); ok("right click picks the left color", left() == "ff0000"); await pause(); Tools.assign_color(Color.GREEN, 1, false); await click(2, 1, 2); await click(2, 1, 2); ok("double-click picks the right color", left() == "00ff00" and right() == "0000ff"); await pause()
	await pull(Vector2i(1, 1), Vector2i(2, 1), 2); ok("right drag captures a stamp", not pen._pre_stamp_options.is_empty()); pen.clear_stamp()
	await click(6, 4, 1, [KEY_CTRL, KEY_ALT]); ok("Ctrl+Alt + click fills", hx(6, 4) == "00ff00ff" and hx(0, 0) == "00ff00ff" and hx(1, 1) == "ff0000ff"); await undo(); ok("undo", hx(6, 4) == "00000000")
	await click(6, 4, 1, [KEY_ALT, KEY_CTRL]); pen = Tools.get_tool(1).tool_node; ok("the same with Alt first", hx(6, 4) == "00ff00ff" and pen.name == "Pencil"); await undo(); await click(1, 1, 1, [KEY_ALT]); pen = Tools.get_tool(1).tool_node; ok("Alt still picks", left() == "ff0000"); Tools.assign_color(Color.GREEN, 1, false)
	mc.set_pen_action(PI_.RIGHT_DRAG, PA.ERASE); await pull(Vector2i(1, 1), Vector2i(2, 1), 2); ok("right drag erases %s %s" % [hx(1, 1), hx(2, 1)], hx(1, 1) == "00000000" and hx(2, 1) == "00000000" and Tools.active_button == -1); await undo(); ok("one undo", hx(1, 1) == "ff0000ff" and hx(2, 1) == "0000ffff")
	mc.set_pen_action(PI_.RIGHT_DRAG, PA.MOVE_CANVAS); o = cam.offset; await pull(Vector2i(4, 3), Vector2i(6, 3), 2); ok("right drag moves the canvas %s" % cam.offset, cam.offset.x < o.x - 1 and not cam.drag); await view()
	mc.set_pen_action(PI_.RIGHT_DRAG, PA.RIGHT_TOOL); await tool("Pencil", MOUSE_BUTTON_RIGHT); Tools.get_tool(2).tool_node.set_brush_size(1); await pull(Vector2i(3, 3), Vector2i(5, 3), 2); ok("right drag uses the right tool", hx(3, 3) == "0000ffff" and hx(5, 3) == "0000ffff" and Tools.active_button == -1); await undo()
	mc.set_pen_action(PI_.RIGHT_CLICK, PA.RIGHT_TOOL); await click(4, 4, 2); ok("right click uses the right tool", hx(4, 4) == "0000ffff"); await undo(); await pause(); mc.set_pen_action(PI_.RIGHT_CLICK, PA.FILL); mc.set_pen_action(PI_.RIGHT_DRAG, PA.NONE); await click(6, 4, 2); ok("right click fills", hx(0, 0) == "00ff00ff"); await undo(); await pause()
	mc.set_pen_action(PI_.RIGHT_CLICK, PA.NONE); await click(1, 1, 2); ok("right click does nothing", left() == "00ff00"); mc.set_pen_action(PI_.CTRL_LEFT_CLICK, PA.NONE); await click(4, 4, 1, [KEY_CTRL]); ok("Ctrl + click draws", hx(4, 4) == "00ff00ff"); await undo()
	mc.set_pen_action(PI_.CTRL_LEFT_CLICK, PA.STAMP); await pull(Vector2i(1, 1), Vector2i(2, 1), 1, [KEY_CTRL]); ok("Ctrl + drag captures a stamp", not pen._pre_stamp_options.is_empty()); pen.clear_stamp(); mc.set_pen_action(PI_.CTRL_LEFT_CLICK, PA.ERASE); await pull(Vector2i(1, 1), Vector2i(2, 1), 1, [KEY_CTRL]); ok("Ctrl + drag erases", hx(2, 1) == "00000000"); await undo()
	mc.set_pen_action(PI_.CTRL_LEFT_CLICK, PA.PICK_LEFT_COLOR); await click(1, 1, 1, [KEY_CTRL]); ok("Ctrl + click picks", left() == "ff0000"); mc.set_pen_action(PI_.CTRL_LEFT_CLICK, PA.MOVE_CANVAS); o = cam.offset; await pull(Vector2i(4, 3), Vector2i(6, 3), 1, [KEY_CTRL]); ok("Ctrl + drag moves the canvas", cam.offset.x < o.x - 1 and not cam.drag); await view()
	await pull(Vector2i(0, 5), Vector2i(2, 5)); ok("draws as usual", hx(0, 5) == "ff0000ff" and hx(2, 5) == "ff0000ff"); mc.reset()
	var fill = InputEventKey.new(); fill.keycode = KEY_F; InputMap.action_add_event(&"draw_fill_area", fill); await click(6, 0, 1, [KEY_F]); ok("another key of the shortcut still fills", hx(7, 0) == "ff0000ff"); InputMap.action_erase_event(&"draw_fill_area", fill); await undo()
	# middle button
	o = cam.offset; await pull(Vector2i(4, 3), Vector2i(6, 3), 3); ok("middle drag moves the canvas %s" % cam.offset, is_equal_approx(cam.offset.x, o.x - 2)); await view(); mc.set_middle_drag(MouseControls.MiddleDrag.ZOOM); await pull(Vector2i(4, 3), Vector2i(4, 1), 3); ok("zooms", cam.zoom.x > 31 and cam.offset == o); await view()
	mc.set_middle_drag(MouseControls.MiddleDrag.ROTATE); await pull(Vector2i(6, 3), Vector2i(6, 5), 3); ok("rotates %s" % cam.camera_angle_degrees, absf(cam.camera_angle_degrees) > 5); await view(); mc.set_middle_drag(MouseControls.MiddleDrag.NONE); await pull(Vector2i(4, 3), Vector2i(6, 3), 3); ok("does nothing", cam.offset == o); mc.reset()
	# the settings
	var gt = Global.control.global_tool_options; var pop = gt.mouse_controls_popup; ok("the button is beside the size", gt.mouse_controls.get_index() == 3 and gt.mouse_controls.is_visible_in_tree()); gt.mouse_controls.pressed.emit(); await w(4)
	ok("rows", pop.visible and pop.wheel_grid.get_child_count() == 12 and pop.pen_grid.get_child_count() == 10 and pop.middle_grid.get_child_count() == 2); ok("the same width", (pop.wheel_grid.get_children() + pop.pen_grid.get_children() + pop.middle_grid.get_children()).filter(func(c): return c is OptionButton).all(func(c): return c.size.x == option(pop.wheel_grid, 0).size.x and c.get_global_rect().end.x == option(pop.wheel_grid, 0).get_global_rect().end.x))
	ok("on the screen %s %s" % [pop.position, pop.size], pop._scroll.get_v_scroll_bar().visible == false and pop.position.y + pop.size.y <= get_viewport().get_visible_rect().size.y); await shot("mouse")
	await choose(option(pop.wheel_grid, 1), WA.LAYER); ok("a choice works at once", mc.wheel[1] == WA.LAYER and Global.config_cache.get_value("mouse_controls", "wheel")[1] == WA.LAYER); pop._list_combinations(); ok("free combinations", pop.add_button.get_popup().item_count == 10)
	pop._on_combination_pressed(5); await w(2); ok("added", pop.wheel_grid.get_child_count() == 14 and mc.wheel.has(5)); await choose(option(pop.wheel_grid, 6), WA.ROTATE); await choose(option(pop.pen_grid, 3), PA.FILL); await choose(option(pop.middle_grid, 0), MouseControls.MiddleDrag.ZOOM); await shot("mouse2")
	var again = MouseControls.new(); again.load_config(); ok("loaded again", again.wheel == mc.wheel and again.pen == mc.pen and again.middle_drag == mc.middle_drag and again.wheel[5] == WA.ROTATE and again.pen[PI_.CTRL_LEFT_CLICK] == PA.FILL)
	pop.wheel_grid.get_child(12).get_child(1).pressed.emit(); await w(2); ok("removed", pop.wheel_grid.get_child_count() == 12 and not mc.wheel.has(5)); pop.reset_button.pressed.emit(); await w(2); ok("defaults", mc.wheel == MouseControls.DEFAULT_WHEEL and mc.pen == MouseControls.DEFAULT_PEN and option(pop.wheel_grid, 1).get_selected_id() == WA.BRUSH_SIZE); pop.hide(); await w(2)
	Global.top_menu_container.edit_menu_id_pressed(Global.EditMenu.MOUSE_CONTROLS); await w(3); ok("from the edit menu", pop.visible); pop.hide(); await w(2)
	# older settings
	Global.config_cache.erase_section("mouse_controls"); Global.config_cache.set_value("preferences", "edge3_pen_mouse", false); again = MouseControls.new(); again.load_config(); ok("the old setting is kept", again.is_pen_plain() and again.wheel == MouseControls.DEFAULT_WHEEL); Global.config_cache.erase_section_key("preferences", "edge3_pen_mouse")
	mc.pen = MouseControls.PLAIN_PEN.duplicate(); mc._update(); ok("plain", not Tools.edge3_pen.is_active()); await click(4, 4, 2); ok("the right tool draws", hx(4, 4) == "0000ffff"); mc.reset()
	var hint = Tools.tools["Pencil"].generate_hint_tooltip(); ok("hint %s" % hint.replace("\n", "/"), hint.contains("Ctrl") and hint.count("\n") <= 3)
	Global.canvas.set_process_input(true); Global.smooth_zoom = smooth; ScrollModeMenu.scroll_mode = mm; done()
