func bt(a): return Global.control.global_tool_options.buttons[a]
func _ready():
	await start(); var top = Global.top_menu_container; var ui = top.main_ui; var tb = top.main_toolbar; var g = Global.control.global_tool_options; await w(8)
	var O = Array(MainToolbar.TOOL_OPTIONS); var kids = []; for c in tb._container.get_children(): kids.append_array(c.get_parts() if c is SplitButton else [c])
	var idx = kids.find(tb._buttons["tile_vertically"])
	ok("order", kids[idx + 1] is VSeparator and kids[3] == bt("mouse_controls") and kids[2] is VSeparator and kids[4] is VSeparator and range(1, 13).all(func(i): return kids[idx + 1 + i] == bt(O[i]))); ok("then space", kids[idx + 14].size_flags_horizontal & Control.SIZE_EXPAND)
	ok("sizes", O.all(func(a): return bt(a).size.x >= (20 if a.ends_with("_options") else 24) and bt(a).size.y >= 24 and bt(a).is_visible_in_tree())); ok("no panel", ui.find_child("Global Tool Options", true, false) == null and not "Global Tool Options" in ui.layout.get_names())
	print("LABEL ", O.map(func(a): return tr(bt(a).tooltip_text)) if O is Array else Array(O).map(func(a): return tr(bt(a).tooltip_text)))
	await shot("to_main"); var tools = {"horizontal_mirror": "horizontal_mirror", "vertical_mirror": "vertical_mirror", "diagonal_xy_mirror": "diagonal_xy_mirror", "diagonal_x_minus_y_mirror": "diagonal_x_minus_y_mirror", "draw_from_center": "draw_from_center", "straight_line_mode": "straight_line_mode", "straight_line_mode", "pixel_perfect": "pixel_perfect", "alpha_lock": "alpha_locked"}
	var get_state = func(a): return Tools.hidden_area_lock.enabled if a == "hidden_area_lock" else (Tools.edit_unit.active > 0 if a == "edit_unit" else Tools.get(tools[a]))
	var all = tools.keys() + ["hidden_area_lock", "edit_unit"]
	# shortcuts: with the button, without it, and with the toolbar hidden
	var n = 0
	for a in all: var ev = InputEventKey.new(); ev.keycode = KEY_F1 + n; ev.physical_keycode = ev.keycode; ev.ctrl_pressed = true; ev.alt_pressed = true; InputMap.action_erase_events(a); InputMap.action_add_event(a, ev); n += 1
	for mode in ["shown", "removed", "hidden"]:
		if mode == "removed": tb.set_items(PackedStringArray(["undo", "|", "redo"])); await w(5); ok("taken back", O.all(func(a): return bt(a).get_parent() == g and not bt(a).is_visible_in_tree()))
		if mode == "hidden": tb.set_items(MainToolbar.DEFAULT_ITEMS); await w(5); ok("returned", O.all(func(a): return tb._container.is_ancestor_of(bt(a)))); ui.set_control_hidden(tb, true); await w(5); ok("toolbar hidden", not tb.is_visible_in_tree())
		for i in all.size():
			var a = all[i]; var s0 = get_state.call(a); await key("Ctrl+Alt+F%d" % (i + 1)); var s1 = get_state.call(a); await key("Ctrl+Alt+F%d" % (i + 1)); var s2 = get_state.call(a)
			ok("%s key %s %s%s%s" % [mode, a, s0, s1, s2], s0 != s1 and s2 == s0 and bt(a).button_pressed == s2)
	ui.set_control_hidden(tb, false); await w(5)
	for a in all: bt(a).button_pressed = false; if a != "edit_unit": bt(a).button_pressed = true; ok("on " + a, get_state.call(a) and bt(a).button_pressed)
	await w(5); await shot("to_on"); Tools.options_reset.emit(); await w(3); ok("reset", not Tools.horizontal_mirror and not Tools.alpha_locked)
	for a in all: if a != "edit_unit": bt(a).button_pressed = false
	# menus and the popup
	bt("mirror_options").show_popup(); await w(5); var mp = bt("mirror_options").get_popup(); ok("mirror menu %s" % mp.position, mp.visible and mp.item_count == 2); mp.hide()
	Global.current_project.x_symmetry_point = 3; mp.id_pressed.emit(0); ok("center", Global.current_project.x_symmetry_point == Global.current_project.size.x - 1)
	var ep = bt("edit_unit_options").get_popup(); ep.id_pressed.emit(2); ok("unit 2", Tools.edit_unit.active == 2 and bt("edit_unit").button_pressed and ep.is_item_checked(ep.get_item_index(2))); ep.id_pressed.emit(2); ok("unit off", Tools.edit_unit.active == 0)
	ep.id_pressed.emit(3); await w(5); var dl = g.get_children().filter(func(c): return c is EditUnitDialog); ok("unit dialog", dl.size() == 1 and dl[0].visible); await shot("to_unit"); if dl: dl[0].hide()
	for k in [1.0, 1.5, 2.0]:
		Global.shrink = k; Global.control.set_display_scale(); await w(8); bt("dynamics").pressed.emit(); await w(8); var dp = g.dynamics_panel; var br = bt("dynamics").get_global_rect(); ok("dynamics %s %s %s" % [k, dp.position, br], dp.visible)
		if dp.is_embedded(): print("LABEL b ", dp.position, dp.size, br, get_viewport().get_visible_rect().size); ok("below", absf(dp.position.y - br.end.y) < 12 and Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).grow(3).encloses(Rect2(dp.position, dp.size)))
		await shot("to_dyn%d" % (k * 100)); dp._on_size_max_value_changed(-1); ok("prefix", dp.size_max_increment.prefix == "Brush size "); dp._on_size_max_value_changed(4); dp.hide(); await w(3)
	Global.shrink = 1.0; Global.control.set_display_scale(); await w(5)
	# tool menu
	var tm = top.edit_menu.find_children("*", "ToolOptionsMenu", true, false); tm = tm[0] if tm else top.edit_menu.get_children().filter(func(c): return c is ToolOptionsMenu)[0]
	for o in ToolOptionsMenu.BUTTON_OPTIONS: tm.id_pressed.emit(o); ok("menu %s" % o, tm.is_item_checked(tm.get_item_index(o)) and bt(String(ToolOptionsMenu.BUTTON_OPTIONS[o].action)).button_pressed); tm.id_pressed.emit(o)
	# dialog
	var d = top.toolbar_dialog; d.open(); await w(5); var texts = range(d.current_list.item_count).map(func(i): return d.current_list.get_item_text(i)); ok("in the list", "左右対称描画" in texts and "編集単位の選択" in texts and "ピクセルパーフェクト" in texts); var mi = Array(d._items[0]).find("pixel_perfect"); ok("icon", d.current_list.get_item_icon(mi) != null)
	d.current_list.select(mi); d.remove_selected(); d.category_button.select(d.category_button.item_count - 1); d.category_button.item_selected.emit(0); await w(3); ok("available %s" % d.available_list.item_count, d.available_list.item_count == 1 and d.available_list.get_item_metadata(0) == "pixel_perfect"); await shot("to_dialog")
	d.current_list.deselect_all(); d.current_list.select(0); d.available_list.select(0); d.add_selected(); d._on_confirmed(); d.hide(); await w(5); ok("moved", tb.items[1] == "pixel_perfect" and tb._container.get_child(2) == bt("pixel_perfect"))
	ok("no old conflicts", MainToolbar.find_commands().has("pixel_perfect")); tb.set_items(MainToolbar.DEFAULT_ITEMS); await w(3)
	# older customized toolbars
	var C = Global.config_cache; var mig = func(its, added): C.set_value("toolbars", "main", PackedStringArray(its)); C.set_value("toolbars", "main_added_items", PackedStringArray(added)); return Array(tb._load_items())
	var N = Array(MainToolbar.NEW_ITEMS) + ["brush_size"]; var S = ["brush_size", "|"]; var A = Array(O)
	ok("m1", mig.call(["undo", "tile_vertically", ">", "toggle_layer_panel"], N) == ["undo", "tile_vertically", "|"] + A + [">", "toggle_layer_panel"])
	ok("m2", mig.call(["undo", ">", "redo"], N) == ["undo", "|"] + A + [">", "redo"]); ok("m3", mig.call(["undo", "tile_vertically", "redo"], N) == ["undo", "tile_vertically", "|"] + A + ["|", "redo"])
	ok("m4", mig.call(["tile_vertically", "|", "redo", "pixel_perfect"], N) == ["tile_vertically", "|"] + A.filter(func(x): return x != "pixel_perfect") + ["|", "redo", "pixel_perfect"])
	ok("m5 once", mig.call(["undo"], N + A) == ["undo"]); ok("m6", mig.call(["undo"], []) == S + ["undo"] + (["|"] + A + Array(MainToolbar.NEW_ITEMS))); ok("m7", mig.call([], N) == A)
	C.erase_section_key("toolbars", "main"); C.erase_section_key("toolbars", "main_added_items"); tb.items = tb._load_items(); tb.refresh(); await w(5)
	for sz in [Vector2i(500, 600), Vector2i(700, 600), Vector2i(1000, 700)]:
		get_window().size = sz; await w(10); ok("narrow %s" % sz, O.all(func(a): return tb.get_global_rect().encloses(bt(a).get_global_rect())) and get_viewport().get_visible_rect().grow(1).encloses(tb.get_global_rect())); await shot("to_w%d" % sz.x)
	get_window().size = Vector2i(1400, 900); await w(5)
	for i in Global.layouts.size(): top.set_layout(i); await w(12); await shot("to_l_" + Global.layouts[i].resource_path.get_file().get_basename()); ok("layout %d" % i, not "Global Tool Options" in ui.layout.get_names())
	done()
