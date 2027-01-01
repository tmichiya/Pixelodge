# the first layouts without tool options, the size in the main toolbar, and the smaller rows of the timeline
func _ready():
	await start(); var tl = Global.animation_timeline; var top = Global.top_menu_container; var ui = top.main_ui; var tb = top.main_toolbar; var L = MOUSE_BUTTON_LEFT; var R = MOUSE_BUTTON_RIGHT
	var n = func(x): return ui.get_node(x)
	var hid = func(x): return ui.is_control_hidden(n.call(x))
	var first = top.selected_layout; var pr = await fresh(Vector2i(64, 64)); for i in 2: tl.on_add_layer_list_id_pressed(0); await w(2)
	# layouts
	for k in 3:
		var lay = Global.layouts[k]; lay.reset(); top.set_layout(k); if k == 2: get_window().size = Vector2i(1080, 1800)
		await w(15); var f = lay.resource_path.get_file(); var c = n.call("Color Picker"); var p = n.call("Palettes")
		ok(f + " no tool options", hid.call("Left Tool Options") and hid.call("Right Tool Options") and c.is_visible_in_tree() and p.is_visible_in_tree())
		var last = tl.layer_vbox.get_child(2).get_global_rect(); ok(f + " three layers %s %s" % [last, tl.timeline_scroll.get_global_rect()], tl.timeline_scroll.get_global_rect().encloses(last)); await shot("fs_%s" % k)
		if k < 2:
			var a = ui._get_panel_of(c).size.y; var b = ui._get_panel_of(p).size.y; ok(f + " picker above palettes %s %s" % [a, b], absf(a / (a + b) - .56) < .01 and c.global_position.y < p.global_position.y)
	get_window().size = Vector2i(1400, 900); top.set_layout(first); await w(10)
	# the panels
	var bt = tb._buttons["toggle_tool_options_panels"]; ok("button at the end", tb.items[-1] == "toggle_tool_options_panels" and not bt.button_pressed and bt.get_child(0).texture != null)
	bt.pressed.emit(); await w(8); ok("shown", bt.button_pressed and n.call("Left Tool Options").is_visible_in_tree() and n.call("Right Tool Options").is_visible_in_tree()); await shot("fs_options")
	Global.single_tool_mode = true; await w(5); ok("one tool", hid.call("Right Tool Options") and bt.button_pressed); bt.pressed.emit(); await w(5); ok("one tool, hidden", hid.call("Left Tool Options")); Global.single_tool_mode = false; await w(5); ok("stay hidden", hid.call("Left Tool Options") and hid.call("Right Tool Options"))
	# the size
	Tools.assign_tool("Pencil", L); Tools.assign_tool("Eraser", R); await w(3); var f: BrushSizeField = tb._brush_size_field; var t = func(b): return Tools.get_tool(b).tool_node
	ok("first item", tb.items[0] == "brush_size" and tb.items[1] == "|" and tb._container.get_child(1) == f and f.size.y <= 28 and tb._container.get_child(0) == f.label and tr(f.label.text) == "サイズ" and f.label.is_visible_in_tree())
	f.value = 7; await w(2); ok("to the tool", t.call(L).get_brush_size() == 7 and t.call(R).get_brush_size() != 7); t.call(L).set_brush_size(3); await w(2); ok("from the tool", f.value == 3 and f.editable)
	Tools.mouse_controls._change_brush_size(2); await w(2); ok("wheel %s" % f.value, f.value == 5 and t.call(L).get_brush_size() == 5)
	var send = func(act):
		var k = InputEventKey.new(); k.keycode = KEY_F20; InputMap.action_add_event(act, k)
		for down in [true, false]: var ev = k.duplicate(); ev.pressed = down; Input.parse_input_event(ev); await w(2)
		InputMap.action_erase_event(act, k)
	await send.call("brush_size_increment"); ok("shortcut while hidden %s" % f.value, f.value == 6 and t.call(L).get_brush_size() == 6)
	t.call(L).get_node("TransformButtonsContainer").visible = true; await send.call("tile_flip_horizontal"); ok("flips while hidden", t.call(L)._brush_flip_x); t.call(L).get_node("TransformButtonsContainer").visible = true; await send.call("tile_flip_horizontal"); ok("flips back", not t.call(L)._brush_flip_x)
	f._line_edit.grab_focus(); await w(2); f._line_edit.text = "40"; f._line_edit.release_focus(); await w(2); ok("typed", t.call(L).get_brush_size() == 40 and f.value == 40); t.call(L).set_brush_size(1)
	for x in [["Bucket", false], ["RectSelect", false], ["LineTool", true], ["Text", true], ["Pan", false], ["IsometricBoxTool", true], ["PaintSelect", null], ["Pencil", true]]:
		Tools.assign_tool(x[0], L); await w(3); var s = BrushSizeField.find_source(L); var e = s != null if x[1] == null else x[1]; ok("%s editable %s" % [x[0], f.editable], f.editable == e and (s == null or (s.value == f.value and s.suffix == f.suffix)))
	Tools.assign_tool("Bucket", L); await w(3); await shot("fs_gray"); Tools.assign_tool("Pencil", L); await w(2)
	var C = Global.config_cache; var saved = tb.items; C.set_value("toolbars", "main", PackedStringArray(["undo", "redo"])); C.set_value("toolbars", "main_added_items", MainToolbar.TOOL_OPTIONS + MainToolbar.NEW_ITEMS.slice(0, 7))
	ok("old toolbars", tb._load_items() == PackedStringArray(["brush_size", "|", "undo", "redo", "toggle_tool_options_panels"])); C.set_value("toolbars", "main", PackedStringArray(["undo"])); ok("only once", tb._load_items() == PackedStringArray(["undo"])); tb.set_items(PackedStringArray(["undo"])); await w(3); ok("removed", tb._brush_size_field == null)
	var d = top.toolbar_dialog; d.open(); await w(3); ok("can be added", range(d.available_list.item_count).any(func(i): return d.available_list.get_item_metadata(i) == "brush_size")); d.hide(); tb.set_items(saved); await w(3); ok("back", tb._brush_size_field.is_visible_in_tree())
	# the timeline
	var bar = tl.motion_bar; var y0 = tl.timeline_scroll.size.y; ok("one motion, no tabs", not bar.visible); ok("band %s" % tl.layer_frame_header_h_split.get_parent().size, tl.layer_frame_header_h_split.get_parent().size.y == 28)
	top.frame_menu.motion_submenu.id_pressed.emit(MotionBar.MenuOptions.ADD); await w(6); ok("added from the menu", bar.visible and pr.get_motions().size() == 2 and bar.tab_bar.tab_count == 2 and tl.timeline_scroll.size.y < y0); await shot("fs_motions")
	await undo(); await w(4); ok("one again", not bar.visible and tl.timeline_scroll.size.y == y0); top.frame_menu.motion_submenu.id_pressed.emit(MotionBar.MenuOptions.PROPERTIES); await w(4); ok("properties without tabs", bar.properties_dialog.visible and bar.properties_dialog.size.x > 300); await shot("fs_props"); bar.properties_dialog.hide(); await w(3)
	top._color_mode_submenu_id_pressed(1); await w(4); ok("indexed, no row", not bar.visible); FramePaletteButton.toggle_per_frame_palette(); await w(4); ok("palettes per frame", bar.visible and bar._palette_button.is_visible_in_tree()); await shot("fs_palettes"); FramePaletteButton.toggle_per_frame_palette(); await w(4); ok("no palettes per frame", not bar.visible)
	for x in [[40, false, 32], [40, true, 40], [60, false, 60], [null, false, 32]]:
		if x[0] == null: C.erase_section_key("timeline", "cel_size")
		else: C.set_value("timeline", "cel_size", x[0])
		if not x[1] and C.has_section_key("timeline", "is_compact"): C.erase_section_key("timeline", "is_compact")
		var v = tl._load_cel_size(); ok("row height %s %s" % [x, v], v == x[2] and C.get_value("timeline", "is_compact"))
	C.set_value("timeline", "cel_size", tl.cel_size); ok("32", tl.cel_size == 32 and tl.layer_vbox.get_child(0).size.y == 32); done()
