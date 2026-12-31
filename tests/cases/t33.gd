func click(n, x, y): n.draw_start(Vector2i(x, y)); await w(1); n.draw_end(Vector2i(x, y)); await w(1)
func count():
	var c := 0
	for x in 16: for y in 16: c += int(at(x, y).a > .5)
	return c
func _ready():
	await start(); var pr = await fresh(Vector2i(16, 16)); Tools.assign_color(Color.RED, MOUSE_BUTTON_LEFT)
	await key("P"); var n = Tools.get_tool(1).tool_node
	ok("key P", Tools.get_tool(1).tool_node.name.length() > 0 and n.get_script().resource_path.ends_with("PolygonTool.gd") and not n._fill_inside)
	for q in [[2,2],[12,2],[12,12],[2,12]]: await click(n, q[0], q[1])
	ok("nothing yet", count() == 0); ok("multi state", Tools.active_multi_state_tools == 1)
	Global.canvas.queue_redraw(); n.draw_preview(); await shot("poly"); ok("preview", Global.canvas.previews_sprite.texture != null)
	await click(n, 2, 2); ok("closed %s" % count(), count() == 40 and at(2, 7).a > .5 and at(7, 7).a < .5); ok("state reset", Tools.active_multi_state_tools == 0 and pr.can_undo and not n._drawing and not n.is_moving)
	await undo(); ok("undo", count() == 0); await redo(); ok("redo", count() == 40); await undo()
	await key("Shift+P"); n = Tools.get_tool(1).tool_node; ok("key Shift+P", n._fill_inside and n.get_node("CloseCheckbox").disabled)
	for q in [[2,2],[12,2],[12,12],[2,12],[2,2]]: await click(n, q[0], q[1])
	ok("filled %s" % count(), count() == 121); await undo()
	for q in [[2,2],[12,2],[2,12],[2,2]]: await click(n, q[0], q[1])
	ok("triangle %s" % count(), count() == 66); await undo()
	await key("P"); n = Tools.get_tool(1).tool_node
	for q in [[2,2],[12,2],[12,12]]: await click(n, q[0], q[1])
	ok("opposite", n.handle_opposite_click() and n._points.size() == 2)
	await key("Escape"); ok("escape", not n._drawing and count() == 0 and Tools.active_multi_state_tools == 0)
	n._on_close_checkbox_toggled(false)
	for q in [[2,2],[12,2],[12,12]]: await click(n, q[0], q[1])
	await key("Enter"); ok("open %s" % count(), count() == 21); await undo(); n._on_close_checkbox_toggled(true)
	await click(n, 2, 2); Input.action_press("shape_perfect")
	ok("45 %s" % [[n._get_next_point(Vector2i(9,3)), n._get_next_point(Vector2i(9,8)), n._get_next_point(Vector2i(-3,2)), n._get_next_point(Vector2i(2,9))]], n._get_next_point(Vector2i(9,3)) == Vector2i(9,2) and n._get_next_point(Vector2i(9,8)) == Vector2i(9,9) and n._get_next_point(Vector2i(-3,2)) == Vector2i(-3,2) and n._get_next_point(Vector2i(2,9)) == Vector2i(2,9)); Input.action_release("shape_perfect")
	await click(n, 9, 2); await click(n, 9, 9)
	var e = InputEventMouseButton.new(); e.button_index = 1; e.pressed = true; e.double_click = true; n._input(e); n.draw_start(Vector2i(9,9)); n.draw_end(Vector2i(9,9)); await w(2)
	ok("double click %s" % count(), count() == 21 and not n._drawing); await undo(); await get_tree().create_timer(.3).timeout
	await click(n, 2, 2); await click(n, 9, 2); var p2 = await fresh(Vector2i(16,16)); ok("project switch", not n._drawing and Tools.active_multi_state_tools == 0 and pr.can_undo and p2.can_undo)
	await click(n, 2, 2); await click(n, 9, 2); await key("U"); ok("tool switch", Tools.active_multi_state_tools == 0 and count() == 0)
	var t = Global.top_menu_container; await p(t.edit_menu, Tools.tools["PolygonTool"].get_text()); ok("menu", Tools.get_tool(1).tool_node.get_script().resource_path.ends_with("PolygonTool.gd")); await shot("polytool")
	done()
