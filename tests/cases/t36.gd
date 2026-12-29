func cur(): return String(Tools.get_tool(1).tool_node.name)
func _ready():
	await start(); var pr = await fresh(Vector2i(16, 16)); var m = Global.top_menu_container.edit_menu
	var s = m.get_children().filter(func(c): return c is ToolCycleMenu)[0]
	Tools.assign_tool("Zoom", 1); await w(2); var seen := []
	for i in 5: s.id_pressed.emit(1); await w(2); seen.append(cur())
	ok("cycle %s" % [seen], seen == ["LineTool", "RectangleTool", "EllipseTool", "PolygonTool", "LineTool"])
	ok("text " + s.get_item_text(0), s.get_item_text(0).begins_with("1: ") and "→" in s.get_item_text(0))
	var e = InputEventKey.new(); e.keycode = KEY_F9; InputMap.action_add_event("cycle_tools_4", e); await key("F9"); var a = cur(); await key("F9"); ok("shortcut %s %s" % [a, cur()], a == "Bucket" and cur() == "Gradient")
	s.id_pressed.emit(s.CUSTOMIZE_ID); await w(3); var d = s.get_children().filter(func(c): return c is ToolCycleDialog)[0]; ok("dialog", d.visible); d.cycle_button.select(1); d._update_list(); await shot("cycle")
	d.set_tool_enabled("Text", true); d.set_tool_enabled("LineTool", false); d.confirmed.emit(); d.hide(); await w(3); ok("freed", not is_instance_valid(d)); ok("saved %s" % [ToolCycleMenu.get_cycle(1)], ToolCycleMenu.get_cycle(1) == PackedStringArray(["RectangleTool", "EllipseTool", "PolygonTool", "Text"]))
	ToolCycleMenu.set_cycle(0, PackedStringArray(["Gone"])); s.about_to_popup.emit(); ok("empty", s.is_item_disabled(0)); s.id_pressed.emit(0); await w(2); ok("no crash", cur() == "Gradient")
	for i in 4: ToolCycleMenu.set_cycle(i, ToolCycleMenu.DEFAULT_CYCLES[i])
	Global.config_cache.save(Global.CONFIG_PATH); Global.can_draw = true
	done()
