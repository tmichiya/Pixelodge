func btn(a): return Global.top_menu_container.main_toolbar._buttons[a]
func _ready():
	await start(); await full_layouts(); var top = Global.top_menu_container; var ui = top.main_ui; var tb = top.main_toolbar; var m = top.panel_toggles_menu; await w(10)
	var acts = ["toggle_color_panels", "toggle_layer_panel", "toggle_navigator_panel", "toggle_sprite_panel"]; var names = [["Palettes", "Color Picker"], ["Animation Timeline"], ["Canvas Preview"], ["Sprite Clips"]]
	ok("buttons exist", acts.all(func(a): return a in tb._buttons and btn(a).size.x >= 24 and btn(a).size.y >= 24 and btn(a).toggle_mode)); await shot("b0")
	var lastb = btn("toggle_tool_options_panels"); ok("right end %s %s" % [lastb.get_global_rect().end.x, tb.get_global_rect().end.x], tb.get_global_rect().end.x - lastb.get_global_rect().end.x < 12 and lastb.get_global_rect().position.y == btn("new_file").get_global_rect().position.y)
	print("TIPS ", acts.map(func(a): return tr(btn(a).tooltip_text)))
	var get_ps = func(k): return names[k].map(func(n): return ui.find_child(n, true, false) if ui.find_child(n, true, false) else null)
	var nodes = []
	for k in 4: nodes.append(m._panels[k])
	for k in 4:
		var ps = nodes[k]
		if not m.are_shown(k): m.id_pressed.emit(k); await w(8)
		ok("%s shown docked" % k, m.are_shown(k) and btn(acts[k]).button_pressed and ps.all(func(p): return ui.get_floating_window(p) == null)); var r = ps.map(func(p): return p.get_global_rect()); var leaves = ps.map(func(p): return ui.layout.get_leaf_for_node(p))
		btn(acts[k]).pressed.emit(); await w(8); ok("%s hidden" % k, ps.all(func(p): return ui.is_control_hidden(p) and not p.is_visible_in_tree()) and not btn(acts[k]).button_pressed); if k == 0: await shot("b1")
		btn(acts[k]).pressed.emit(); await w(8); ok("%s same place" % k, ps.map(func(p): return p.get_global_rect()) == r and ps.map(func(p): return ui.layout.get_leaf_for_node(p)) == leaves and btn(acts[k]).button_pressed and ps.all(func(p): return ui.get_floating_window(p) == null))
		# window
		for p in ps: ui.make_floating(p)
		await w(15); var ws = ps.map(func(p): return ui.get_floating_window(p)); ok("%s floating" % k, ws.all(func(x): return x != null and x.visible) and btn(acts[k]).button_pressed); for x in ws: x.position.x = mini(x.position.x, 3000)
		ws[0].position += Vector2i(37, 21); ws[0].size += Vector2i(30, 40); await w(30); var wr = ws.map(func(x): return Rect2i(x.position, x.size))
		btn(acts[k]).pressed.emit(); await w(10); ok("%s windows hidden" % k, ws.all(func(x): return not x.visible) and not btn(acts[k]).button_pressed); btn(acts[k]).pressed.emit(); await w(15); ok("%s windows back %s %s" % [k, wr, ws.map(func(x): return Rect2i(x.position, x.size))], ps.map(func(p): return ui.get_floating_window(p)) == ws and ws.all(func(x): return x.visible) and ws.map(func(x): return Rect2i(x.position, x.size)) == wr)
		ws[0].close_requested.emit(); await w(8); ok("%s closed elsewhere" % k, not btn(acts[k]).button_pressed); btn(acts[k]).pressed.emit(); await w(10); ok("%s back" % k, btn(acts[k]).button_pressed)
		for p in ps: ui.make_docked(p)
		await w(10)
	# behind another tab
	var pal = nodes[0][0]; var fx = ui.get_node("Layer FX"); ui.set_control_as_current_tab(fx); await w(5); ok("one covered is still on", btn(acts[0]).button_pressed)
	var pick = nodes[0][1]; var refi = ui.get_node("Reference Images"); ui.set_control_as_current_tab(refi); await w(5); ok("both covered is off", not btn(acts[0]).button_pressed); btn(acts[0]).pressed.emit(); await w(8); ok("comes to front", pal.is_visible_in_tree() and pick.is_visible_in_tree() and btn(acts[0]).button_pressed)
	ui.hide_by_user(pick); await w(5); ok("menu hide", not btn(acts[0]).button_pressed); btn(acts[0]).pressed.emit(); await w(5); ok("only missing one returns", pick.is_visible_in_tree() and pal.is_visible_in_tree())
	ui.set_control_as_current_tab(nodes[1][0]); await w(5)
	m.id_pressed.emit(1); await w(5); var pi = top.panels_submenu.get_item_index(top.ui_elements.find(nodes[1][0])); ok("panels menu", not top.panels_submenu.is_item_checked(pi)); m.id_pressed.emit(1); await w(5); ok("panels menu 2", top.panels_submenu.is_item_checked(pi))
	# keys
	var ev = InputEventKey.new(); ev.keycode = KEY_F9; ev.ctrl_pressed = true; InputMap.action_add_event("toggle_layer_panel", ev); await key("Ctrl+F9"); await w(5); ok("key hides", ui.is_control_hidden(nodes[1][0])); await key("Ctrl+F9"); await w(5); ok("key shows", not ui.is_control_hidden(nodes[1][0])); ok("in shortcut list", acts.all(func(a): return StringName(a) in Keychain.actions)); InputMap.action_erase_event("toggle_layer_panel", ev)
	# zen
	top._toggle_zen_mode(); await w(5); m.id_pressed.emit(1); await w(3); ok("zen ignores", ui.is_control_hidden(nodes[1][0])); top._toggle_zen_mode(); await w(5)
	# customize
	top.toolbar_dialog.open(); await w(5); await shot("bd"); var its = tb.items.duplicate(); top.toolbar_dialog.hide(); its.remove_at(its.find("toggle_sprite_panel")); tb.set_items(its); await w(5); ok("can be removed", not "toggle_sprite_panel" in tb._buttons); ok("not added again", not "toggle_sprite_panel" in tb._load_items())
	Global.config_cache.set_value("toolbars", "main", PackedStringArray(["undo", "redo"])); Global.config_cache.erase_section_key("toolbars", "main_added_items"); ok("old toolbars get them", tb._load_items() == PackedStringArray(["brush_size", "|", "undo", "redo", "|"]) + tb.TOOL_OPTIONS + PackedStringArray([">"] + acts.slice(0, 2) + ["toggle_layer_properties_panel"] + acts.slice(2) + ["toggle_animation_preview_panel", "toggle_tool_options_panels"])); Global.config_cache.erase_section_key("toolbars", "main"); Global.config_cache.erase_section_key("toolbars", "main_added_items"); tb.items = tb._load_items(); tb.refresh(); await w(3)
	for sz in [Vector2i(700, 600), Vector2i(1000, 700)]: get_window().size = sz; await w(8); ok("narrow %s" % sz, acts.all(func(a): return tb.get_global_rect().encloses(btn(a).get_global_rect()))); await shot("bw%s" % sz.x)
	done()
