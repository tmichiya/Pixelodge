# the color picker as the right tool: its color is the one that is drawn with, no matter what the left tool is
const KEY := "right_picker_uses_left_color"; const LEFT := 0; const RIGHT := 1
var pr
func event(pos, button, pressed): var e = InputEventMouseButton.new(); e.button_index = button; e.pressed = pressed; e.button_mask = (1 << (button - 1)) if pressed else 0; Input.parse_input_event(e); await w(1); Global.canvas.current_pixel = Vector2(pos) + Vector2(.5, .5); Tools.handle_draw(pos, e); await w(1)
func move(pos): Global.canvas.current_pixel = Vector2(pos) + Vector2(.5, .5); Tools.handle_draw(pos, InputEventMouseMotion.new())
func click(pos, button = 2): move(pos); await event(pos, button, true); await event(pos, button, false)
func colors(): return [Tools.get_assigned_color(1).to_html(false), Tools.get_assigned_color(2).to_html(false)]
func reset_colors(): Tools.assign_color(Color("112233"), 1); Tools.assign_color(Color("445566"), 2)
func use(tool, button): Tools.assign_tool(tool, button); await w(3)
func picker(): return Tools.get_tool(2).tool_node
func load_saved(slot, is_done = false): # opens the right color picker with the options of an older version
	await use("Pencil", 2); var c = Global.config_cache
	if slot == null: if c.has_section_key("right_tool", "colorpicker"): c.erase_section_key("right_tool", "colorpicker")
	if slot != null: c.set_value("right_tool", "colorpicker", {"color_slot": slot, "mode": 1})
	c.set_value("tools", KEY, true if is_done else null); await use("ColorPicker", 2); return picker().get_config()
func _ready():
	await start(); pr = await fresh(Vector2i(16, 16)); var im = Image.create(16, 16, false, Image.FORMAT_RGBA8); im.fill(Color("ff0000")); im.fill_rect(Rect2i(8, 0, 8, 16), Color("00ff00")); paint(im); await w(2)
	await use("Bucket", 1); await load_saved(null); ok("the left color at first %s" % picker().get_config(), picker()._color_slot == LEFT and picker().get_node("ColorPicker/Options").selected == LEFT)
	for t in Tools.tools:
		if not Tools.is_tool_available(Global.LayerTypes.PIXEL, Tools.tools[t]): continue
		await use(t, 1); Global.canvas.selection.clear_selection(); reset_colors(); var undo = pr.undo_redo.get_version(); await click(Vector2i(3, 3)); var a = colors(); await click(Vector2i(12, 3)); var b = colors()
		if t == "Pencil": await w(40) # a fast second click would be a double-click
		ok("left tool %s %s %s" % [t, a, b], a == ["ff0000", "445566"] and (b == ["00ff00", "445566"] or t == "Pencil") and pr.undo_redo.get_version() == undo)
	# the whole task: pick and fill
	await use("Bucket", 1); reset_colors(); await click(Vector2i(12, 3)); await click(Vector2i(2, 2), 1); ok("filled with the picked color", at(2, 2).to_html(false) == "00ff00"); pr.undo_redo.undo()
	# the right color can still be chosen, and stays
	picker().get_node("ColorPicker/Options").item_selected.emit(RIGHT); reset_colors(); await click(Vector2i(3, 3)); ok("the right color can be chosen", colors() == ["112233", "ff0000"])
	await use("Pencil", 2); await use("ColorPicker", 2); ok("and is kept", picker()._color_slot == RIGHT)
	# the key that switches to the other color
	picker().get_node("ColorPicker/Options").item_selected.emit(LEFT); reset_colors(); Input.parse_input_event(_action(true)); await w(2); await click(Vector2i(3, 3)); Input.parse_input_event(_action(false)); await w(2); ok("the key switches the color", colors() == ["112233", "ff0000"] and picker()._color_slot == LEFT)
	# options that have been saved by older versions
	var c = await load_saved(RIGHT); ok("old options %s" % c, c == {"color_slot": LEFT, "mode": 1}); ok("saved", Global.config_cache.get_value("right_tool", "colorpicker") == {"color_slot": LEFT, "mode": 1} and Global.config_cache.get_value("tools", KEY))
	c = await load_saved(LEFT); ok("already the left color", c == {"color_slot": LEFT, "mode": 1}); c = await load_saved(RIGHT, true); ok("only once", c == {"color_slot": RIGHT, "mode": 1})
	# the color picker of the left button
	Global.config_cache.set_value("tools", KEY, null); await use("Pencil", 1); Global.config_cache.set_value("left_tool", "colorpicker", {"color_slot": RIGHT, "mode": 0}); await use("ColorPicker", 1); ok("the left tool is not changed", Tools.get_tool(1).tool_node._color_slot == RIGHT and not Global.config_cache.has_section_key("tools", KEY))
	# a right click takes back a point of a line that is not finished
	await load_saved(null)
	for t in ["PolygonTool", "SplineTool"]:
		await use(t, 1); reset_colors(); await click(Vector2i(3, 3), 1); await click(Vector2i(6, 6), 1); await click(Vector2i(12, 3)); ok("in the middle of " + t, colors() == ["112233", "445566"]); Tools.get_tool(1).tool_node.cancel_tool()
	done()
func _action(on): var e = InputEventAction.new(); e.action = "change_tool_mode"; e.pressed = on; return e
