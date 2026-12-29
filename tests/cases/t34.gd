func cnt(c):
	var n := 0
	for x in 16: for y in 16: n += int(at(x, y).is_equal_approx(c))
	return n
func _ready():
	await start(); var pr = await fresh(Vector2i(16, 16)); var d = Tools.dithering
	Tools.assign_color(Color.RED, MOUSE_BUTTON_LEFT); Tools.assign_color(Color.BLUE, MOUSE_BUTTON_RIGHT)
	var bar = Global.top_menu_container.dithering_toolbar; ok("bar", bar.is_visible_in_tree() and bar._level_buttons.size() == 16 and bar._level_buttons[15].button_pressed)
	await key("Shift+U"); await stroke(1, Vector2i(0,0), Vector2i(15,15)); ok("off %s" % cnt(Color.RED), cnt(Color.RED) == 256); await undo()
	for l in [1, 4, 8, 15]:
		bar._level_buttons[l - 1].pressed.emit(); await stroke(1, Vector2i(0,0), Vector2i(15,15)); ok("level %s %s" % [l, cnt(Color.RED)], cnt(Color.RED) == 16 * l); await undo()
	d.level = 8; await stroke(1, Vector2i(0,0), Vector2i(15,15)); ok("checker", range(256).all(func(i): return (at(i % 16, i / 16).a > .5) == ((i % 16 + i / 16) % 2 == 0))); await shot("dither"); await undo()
	bar._offset_sliders[0].value = 1; ok("offset", d.offset == Vector2i(1,0)); await stroke(1, Vector2i(0,0), Vector2i(15,15)); ok("moved", at(0,0).a < .5 and at(1,0).a > .5); await undo(); d.offset = Vector2i.ZERO
	bar._mix_button.button_pressed = true; await stroke(1, Vector2i(0,0), Vector2i(15,15)); ok("mix", cnt(Color.RED) == 128 and cnt(Color.BLUE) == 128)
	await key("E"); var n = Tools.get_tool(1).tool_node; n.set_brush_size(16); await stroke(1, Vector2i(8,8), Vector2i(8,8)); ok("erase size 16: %s %s" % [cnt(Color.RED), cnt(Color.BLUE)], cnt(Color.RED) == 0 and cnt(Color.BLUE) == 128); await undo()
	n.set_brush_size(1); await stroke(1, Vector2i(0,0), Vector2i(15,0)); ok("erase 1: %s %s" % [cnt(Color.RED), cnt(Color.BLUE)], cnt(Color.RED) == 120 and cnt(Color.BLUE) == 128); await undo(); await undo()
	bar._mix_button.button_pressed = false; await key("B"); n = Tools.get_tool(1).tool_node; n.set_brush_size(1); await stroke(1, Vector2i(0,3), Vector2i(15,3)); ok("pencil %s" % cnt(Color.RED), cnt(Color.RED) == 8); await undo()
	var im = Image.create(4, 4, false, Image.FORMAT_RGBA8); im.fill(Color.GREEN); n.set_stamp(im); await stroke(1, Vector2i(6,6), Vector2i(6,6)); ok("stamp %s" % cnt(Color.GREEN), cnt(Color.GREEN) == 8); await undo(); n.clear_stamp()
	Tools.horizontal_mirror = true; await stroke(1, Vector2i(0,0), Vector2i(3,0)); ok("mirror %s" % cnt(Color.RED), cnt(Color.RED) == 4 and range(16).all(func(x): return at(x,0).a < .5 or x % 2 == 0)); Tools.horizontal_mirror = false; await undo()
	bar._level_buttons[7].pressed.emit(); ok("toggle off", d.level == 16)
	pr = await fresh(Vector2i(16,16), true); d.level = 8; await key("Shift+U"); await stroke(1, Vector2i(0,0), Vector2i(15,15)); var t := 0
	for x in 16: for y in 16: t += int(at(x,y).a > .5)
	ok("indexed %s" % t, t == 128)
	await p(Global.top_menu_container.view_menu, "Dithering"); ok("hide", not bar.visible); await p(Global.top_menu_container.view_menu, "Dithering"); ok("show", bar.visible)
	done()
