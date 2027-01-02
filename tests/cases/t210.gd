# hidden tools: the list in the menu of the tools panel, the button with three dots, and their shortcuts
const L = MOUSE_BUTTON_LEFT
const R = MOUSE_BUTTON_RIGHT
func nm(b): return String(Tools.get_tool(b).tool_node.name)
func shown(): return Tools._tool_buttons.get_children().filter(func(b): return b.visible).map(func(b): return String(b.name))
func mouse(v, pos, button):
	var m = InputEventMouseMotion.new(); m.position = pos; m.global_position = pos; v.push_input(m, true); await w(1)
	for down in [true, false]:
		var e = InputEventMouseButton.new(); e.button_index = button; e.pressed = down; e.position = pos; e.global_position = pos; e.button_mask = (1 << (button - 1)) if down else 0
		Input.parse_input_event(e); Input.flush_buffered_events(); await w(2)
func row_click(n, button):
	Tools._tool_buttons.hidden_tools_button.pressed.emit(); await w(4); var q = Tools._tool_buttons.hidden_tools_button.popup; var b = q._rows.get_node(n)
	await mouse(q, b.get_global_transform_with_canvas() * (b.size / 2) + Vector2(q.position), button); await w(3); return q
func _ready():
	await start(); var top = Global.top_menu_container; var ui = top.main_ui; var first = top.selected_layout; var tb = Tools._tool_buttons; var dots = tb.hidden_tools_button; var pr = await fresh(Vector2i(16, 16))
	for k in 3:
		var lay = Global.layouts[k]; lay.reset(); top.set_layout(k); await w(10); ok("layout %s" % k, ["Reference Images", "Layer FX"].all(func(x): return ui.is_control_hidden(ui.get_node(x))) and ui.get_node("Color Picker").is_visible_in_tree() and ui.get_node("Palettes").is_visible_in_tree()); await shot("ht_layout%s" % k)
	top.set_layout(first); await w(10); Tools.assign_tool("Pencil", L); Tools.assign_tool("Eraser", R); await w(3)
	var order = Tools.get_tool_order(); ok("no hidden tools", dots.visible and tb.get_child(-1) == dots); var all = shown()
	# the menu
	var panel: Array[Control] = [ui.get_node("Tools")]; ui.open_menu(panel, Vector2(60, 60)); await w(4); var menu = ui._menu; var sub = menu.get_node("VisibleTools"); var at = range(menu.item_count).filter(func(i): return menu.get_item_submenu_node(i) == sub)[0]
	ok("in the menu", menu.get_item_text(at) == "Visible tools" and tr(menu.get_item_text(at)) == "表示するツール"); sub.popup(Rect2i(menu.position + Vector2i(menu.size.x, 0), Vector2i.ONE)); await w(4); await shot("ht_menu")
	ok("all tools with icons", sub.item_count == Tools.tools.size() and range(sub.item_count).all(func(i): return sub.is_item_checked(i) and sub.get_item_icon(i) != null and sub.is_item_checkable(i))); ok("fits on the screen %s %s" % [sub.position, sub.size], sub.position.y >= 0 and sub.position.y + sub.size.y <= get_window().size.y); ok("does not close", not sub.hide_on_checkable_item_selection)
	var item = func(n): return range(sub.item_count).filter(func(i): return sub.get_item_metadata(i) == n)[0]
	for n in ["Blur", "Eraser", "Spray", "3DShapeEdit"]: sub.index_pressed.emit(item.call(n)); await w(1)
	ok("unchecked", sub.visible and not sub.is_item_checked(item.call("Blur")) and Global.config_cache.get_value("tools", "Blur_hidden")); sub.hide(); menu.hide(); await w(2)
	ok("order kept", Tools.get_tool_order() == order); ok("dots, with the eraser above %s" % [shown().slice(-3)], shown().slice(-2) == ["Eraser", "HiddenTools"] and not "Blur" in shown() and not "Spray" in shown() and dots.is_visible_in_tree()); await shot("ht_dots")
	ok("sizes", dots.size == tb.get_child(0).size and dots.tooltip_text.begins_with("Other tools\n") and dots.get_node("Icon").modulate == Global.modulate_icon_color)
	# a low window, opened and pressed with the mouse
	get_window().size = Vector2i(1000, 560); await w(8); ui.open_menu(panel, Vector2(60, 60)); await w(4); await mouse(get_viewport(), Vector2(menu.position) + Vector2(menu.size.x / 2, menu.size.y - 16), L); await get_tree().create_timer(.5).timeout; await w(4); await shot("ht_low")
	ok("scrolls %s %s" % [sub.position, sub.size], sub.visible and sub.position.y >= -4 and sub.position.y + sub.size.y <= 566); await mouse(get_viewport(), Vector2(sub.position) + Vector2(60, 20), L); await w(2); ok("pressed, stays open", sub.visible and menu.visible and Tools.tools[order[0]].is_hidden)
	await mouse(get_viewport(), Vector2(sub.position) + Vector2(60, 20), L); await w(2); ok("pressed again", sub.visible and not Tools.tools[order[0]].is_hidden); sub.hide(); menu.hide(); get_window().size = Vector2i(1400, 900); await w(8)
	# the list
	dots.pressed.emit(); await w(4); var q = dots.popup; var rows = q._rows.get_children(); await shot("ht_list"); ok("list %s" % [rows.map(func(r): return r.name)], rows.map(func(r): return String(r.name)) == Array(order).filter(func(n): return Tools.tools[n].is_hidden) + [String(rows[4].name), "TilesPropertyPainter"] and rows[4] is HSeparator and rows.size() == 6)
	ok("other layers", q._rows.get_node("3DShapeEdit").disabled and not q._rows.get_node("Blur").disabled); var keys = q._rows.get_node("Eraser").find_children("*", "Label", true, false).map(func(l): return l.text); ok("keys %s" % [keys], keys == [Tools.tools["Eraser"].get_text()] + Array(ToolHints.get_shortcuts(Tools.tools["Eraser"])) and keys.size() > 1)
	ok("place %s %s" % [q.position, q.size], Rect2(get_viewport().get_visible_rect()).encloses(Rect2(q.position, q.size)) and q.position.x >= dots.get_global_rect().end.x); ok("keyboard", q.gui_get_focus_owner() != null and q._rows.is_ancestor_of(q.gui_get_focus_owner())); q.hide(); await w(2)
	await row_click("Blur", L); ok("left click %s" % nm(L), nm(L) == "Blur" and nm(R) == "Eraser" and not q.visible); ok("both above", shown().slice(-3) == Array(order).filter(func(n): return n in ["Blur", "Eraser"]) + ["HiddenTools"])
	await row_click("Spray", R); ok("right click %s" % nm(R), nm(R) == "Spray" and nm(L) == "Blur" and "Spray" in shown() and not "Eraser" in shown()); await shot("ht_used")
	await row_click("3DShapeEdit", L); ok("disabled", nm(L) == "Blur"); q.hide(); var sz = tb.get_child(0).size
	Tools.assign_tool("Pencil", L); Tools.assign_tool("Bucket", R); await w(3); ok("gone again", shown()[-1] == "HiddenTools" and not ["Blur", "Spray", "Eraser"].any(func(n): return n in shown()) and tb.get_child(0).size == sz)
	# in its own window
	var tools = panel[0]; ui.make_floating(tools); await w(10); var f = ui.get_floating_window(tools); ui.open_menu(panel, Vector2(20, 20), f); await w(3); ok("menu of the window", menu.item_count > 0 and range(menu.item_count).any(func(i): return menu.get_item_submenu_node(i) == sub)); menu.hide(); await w(2)
	dots.pressed.emit(); await w(4); var gap = Vector2(q.position) - (Vector2(f.position) + dots.get_global_rect().end * f.content_scale_factor if q.force_native else dots.get_global_rect().end); ok("next to the button %s" % gap, q.visible and q.is_embedded() == f.is_embedded() and gap.x < 8); q.hide(); await w(2); ui.make_docked(tools); await w(10); dots.pressed.emit(); await w(4); ok("inside again", q.is_embedded() and Rect2(get_viewport().get_visible_rect()).encloses(Rect2(q.position, q.size))); q.hide(); await w(2); ok("docked", tools.get_parent() == ui and dots.is_visible_in_tree())
	# shortcuts
	var send = func(act, down = null):
		var k = InputEventKey.new(); k.keycode = KEY_F20; InputMap.action_add_event(act, k)
		for d in ([true, false] if down == null else [down]): var ev = k.duplicate(); ev.pressed = d; Input.parse_input_event(ev); await w(2)
		InputMap.action_erase_event(act, k)
	await send.call("left_eraser_tool"); ok("shortcut", nm(L) == "Eraser" and "Eraser" in shown()); await send.call("right_blur_tool"); ok("right shortcut", nm(R) == "Blur"); await send.call("left_pencil_tool")
	await send.call("quick_eraser_tool", true); ok("quick tool", nm(L) == "Eraser" and "Eraser" in shown()); await send.call("quick_eraser_tool", false); ok("quick tool back", nm(L) == "Pencil" and nm(R) == "Blur" and not "Eraser" in shown())
	await send.call("left_%s_tool" % Tools.tools["3DShapeEdit"].shortcut); ok("not on this layer", nm(L) == "Pencil"); ToolCycleMenu.select_next_tool(0); ok("cycle", nm(L) == "Eraser")
	top._update_tools_submenu(); var tm = top.tools_submenu; ok("tools menu", not tm.is_item_disabled(tm.get_item_index(top.TOOLS.find("Blur"))) and tm.is_item_disabled(tm.get_item_index(top.TOOLS.find("3DShapeEdit"))))
	# another layer
	var tl = Global.animation_timeline; tl.on_add_layer_list_id_pressed(Global.LayerTypes.THREE_D); await w(5); ok("3D layer %s" % [shown()], nm(L) == "3DShapeEdit" and shown().slice(-2) == ["3DShapeEdit", "HiddenTools"]); await undo(); await w(4); ok("pixel layer %s" % [nm(L)], nm(L) == "Eraser" and not "3DShapeEdit" in shown())
	# one tool for both buttons
	Global.single_tool_mode = true; await w(3); await row_click("Spray", R); ok("single tool", nm(L) == "Spray" and nm(R) == "Spray"); Global.single_tool_mode = false; Tools.assign_tool("Pencil", L); Tools.assign_tool("Eraser", R); await w(3)
	# the same setting in the other places
	if not top.preferences_dialog.node: top.preferences_dialog.instantiate_scene()
	var pref = top.preferences_dialog.node.visible_tools_menu_button.get_popup(); pref.about_to_popup.emit(); ok("preferences", pref.item_count == Tools.tools.size() and not pref.is_item_checked(range(pref.item_count).filter(func(i): return pref.get_item_metadata(i) == "Blur")[0]))
	pref.index_pressed.emit(range(pref.item_count).filter(func(i): return pref.get_item_metadata(i) == "Blur")[0]); await w(2); ok("shown from there, at its place", "Blur" in shown() and tb.get_child(shown().find("Blur")).name == "Blur" and shown().find("Blur") == all.filter(func(n): return not n in ["Eraser", "Spray"]).find("Blur"))
	var d = top.toolbar_dialog; d.open(); d.toolbar_button.select(1); d.toolbar_button.item_selected.emit(1); await w(3); ok("dialog", not "Spray" in d._get_items() and "Blur" in d._get_items())
	for i in d.current_list.item_count: d.current_list.select(i, false)
	d.remove_selected(); ok("one stays in the dialog", d._get_items().size() == 1); d.hide(); await w(2)
	var back = Array(order); back.reverse()
	for n in back: Tools.set_tool_shown(n, false)
	await w(2); var left = Array(order).filter(func(n): return not Tools.tools[n].is_hidden); ok("one stays %s" % [left], left.size() == 1 and Tools.is_last_shown_tool(left[0]) and shown() == [left[0]] + Array(order).filter(func(n): return n in [nm(L), nm(R)] and n != left[0]) + ["HiddenTools"])
	sub.about_to_popup.emit(); ok("the last one is disabled", sub.is_item_disabled(item.call(left[0])) and not sub.is_item_disabled(item.call("Blur")))
	dots.pressed.emit(); await w(4); await shot("ht_long"); ok("long list %s" % [q.size], Rect2(get_viewport().get_visible_rect()).encloses(Rect2(q.position, q.size)) and q._rows.get_child_count() == order.size() - 1 + 2 * int(left[0] in ["3DShapeEdit", "TilesPropertyPainter"])); q.hide()
	for n in order: Tools.set_tool_shown(n, true)
	await w(3); ok("all again", shown() == all and dots.visible and Tools.get_tool_order() == order); done()
