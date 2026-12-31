# the button "Draw from the center": rectangles and ellipses grow around the first point
const RED = Color(.9, .1, .2); const MIRRORS = ["horizontal_mirror", "vertical_mirror", "diagonal_xy_mirror", "diagonal_x_minus_y_mirror"]; const SIZE = Vector2i(64, 64)
var node; var project; var bar
func pixels(): var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8); var c = cel(); im.blit_rect(c.image, Rect2i(Vector2i.ZERO, c.image.get_size()), c.offset); return im
func clear(): cel().image.fill(Color(0, 0, 0, 0)); cel().update_texture()
func points_of(im):
	var list = []
	for y in SIZE.y: for x in SIZE.x: if im.get_pixel(x, y).a > 0: list.append(Vector2i(x, y))
	return list
func shown():
	var s = Global.canvas.previews_sprite; var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_LA8)
	if s.texture: var t = s.texture.get_image(); im.blit_rect(t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i(s.position))
	return points_of(im)
func use(tool, config = {}):
	if Tools.get_tool(1).tool_node.name != tool: Tools.assign_tool(tool, 1); await w(2)
	node = Tools.get_tool(1).tool_node; Tools.assign_color(RED, 1); var c = {"brush_type": 0, "brush_size": 1, "brush_density": 100, "fill_inside": false, "radius": 0}; c.merge(config, true); c.brush_index = c.brush_type; node.set_config(c); node.update_config()
func draw(from, to): # returns what is drawn, or nothing if the preview or undoing is wrong
	clear(); node.draw_start(from); node.draw_move(to); node.draw_preview(); var preview = shown(); node.draw_end(to); var result = points_of(pixels())
	var one_undo = true; if not result.is_empty(): project.undo_redo.undo(); one_undo = pixels().is_invisible(); project.undo_redo.redo(); one_undo = one_undo and points_of(pixels()) == result
	if preview != result or not one_undo: print("DBG wrong ", preview.size(), " ", result.size(), " ", one_undo)
	return result if preview == result and one_undo else []
func area(list):
	var r = Rect2i(list[0], Vector2i.ONE) if list else Rect2i()
	for q in list: r = r.merge(Rect2i(q, Vector2i.ONE))
	return r
func hold(a, on):
	if on: Input.action_press(a)
	else: Input.action_release(a)
func plain(from, to): Tools.draw_from_center = false; var r = draw(from, to); Tools.draw_from_center = true; return r
func with_mirrors(list):
	var all = {}
	for q in list:
		all[q] = true
		for r in Tools.get_mirrored_positions(q): if Rect2i(Vector2i.ZERO, SIZE).has_point(r): all[r] = true
	var sorted = all.keys(); sorted.sort_custom(func(a, b): return a.y < b.y or a.y == b.y and a.x < b.x); return sorted
func _ready():
	await start(); project = await fresh(SIZE); var g = Global.control.global_tool_options; var b = g.draw_from_center; bar = Global.top_menu_container.main_toolbar; var from = Vector2i(30, 28)
	ok("off at first", not Tools.draw_from_center and not b.button_pressed); ok("no key at first", InputMap.action_get_events("draw_from_center").is_empty() and InputMap.has_action("draw_from_center"))
	ok("description", tr(b.tooltip_text) == "中心から描画"); var parts = []
	for c in bar._container.get_children(): parts.append_array(c.get_parts() if c is SplitButton else [c])
	ok("directly after the mirrors", parts[parts.find(b) - 1] == g.mirror_options and b.is_visible_in_tree()); b.button_pressed = true; ok("on, and it is saved", Tools.draw_from_center and Global.config_cache.get_value("tools", "draw_from_center"))
	for t in ["RectangleTool", "EllipseTool"]:
		for fill in [false, true]:
			var n = "%s, filled %s" % [t, fill]; await use(t, {"fill_inside": fill})
			for d in [Vector2i(9, 5), Vector2i(-9, 5), Vector2i(-7, -12), Vector2i(6, -3), Vector2i(0, 8)]:
				var got = draw(from, from + d); ok("around the first point %s %s" % [n, d], got.size() > 0 and (d.x == 0 and t == "EllipseTool" or area(got) == Rect2i(from - d.abs(), d.abs() * 2 + Vector2i.ONE))); ok("the same as between two corners %s %s" % [n, d], got == plain(from - d.abs(), from + d.abs()))
			hold("shape_perfect", true); var perfect = draw(from, from + Vector2i(4, -11)); hold("shape_perfect", false); ok("1:1 " + n, perfect.size() > 0 and area(perfect) == Rect2i(from - Vector2i(11, 11), Vector2i(23, 23)))
			hold("shape_center", true); var held = draw(from, from + Vector2i(9, 5)); Tools.draw_from_center = false; var by_key = draw(from, from + Vector2i(9, 5)); hold("shape_center", false); Tools.draw_from_center = true
			ok("the key turns it off while held " + n, held.size() > 0 and area(held) == Rect2i(from, Vector2i(10, 6))); ok("the key alone does the same as the button " + n, by_key.size() > 0 and by_key == draw(from, from + Vector2i(9, 5)))
			for size in [4, 7, 20]:
				await use(t, {"fill_inside": fill, "brush_size": size}); var got = draw(from, from + Vector2i(9, 5)); ok("size %s, %s" % [size, n], got.size() > 0 and got == plain(from - Vector2i(9, 5), from + Vector2i(9, 5)))
			await use(t, {"fill_inside": fill})
			for m in [["horizontal_mirror"], ["vertical_mirror"], ["horizontal_mirror", "vertical_mirror"], ["diagonal_xy_mirror"], ["diagonal_x_minus_y_mirror"], MIRRORS]:
				var alone = draw(Vector2i(14, 20), Vector2i(20, 24))
				for x in m: Tools.set(x, true)
				ok("mirrors %s, %s" % ["+".join(m), n], alone.size() > 0 and draw(Vector2i(14, 20), Vector2i(20, 24)) == with_mirrors(alone))
				for x in m: Tools.set(x, false)
			# the block that contains the first point is the center
			Tools.edit_unit.set_unit(1, EditUnit.Mode.SIZE, Vector2i(8, 8)); Tools.edit_unit.active = 1
			for d in [[Vector2i(33, 28), Vector2i(50, 34), Rect2i(16, 16, 40, 24)], [Vector2i(33, 28), Vector2i(17, 17), Rect2i(16, 16, 40, 24)], [Vector2i(37, 25), Vector2i(34, 30), Rect2i(32, 24, 8, 8)]]:
				var got = draw(d[0], d[1]); ok("edit unit %s %s %s" % [d[1], n, area(got)], area(got) == d[2])
			hold("shape_perfect", true); var square = draw(Vector2i(33, 28), Vector2i(50, 30)); hold("shape_perfect", false); ok("edit unit 1:1 " + n, square.size() > 0 and area(square) == Rect2i(16, 8, 40, 40))
			Tools.edit_unit.active = 0; hold("shape_edit_unit_1", true); var unit_key = draw(Vector2i(33, 28), Vector2i(50, 34)); hold("shape_edit_unit_1", false); ok("key of the edit unit " + n, unit_key.size() > 0 and area(unit_key) == Rect2i(16, 16, 40, 24))
			# all of them together
			Tools.edit_unit.active = 1; await use(t, {"fill_inside": fill, "brush_size": 5}); var single = draw(Vector2i(12, 20), Vector2i(17, 25))
			for x in MIRRORS.slice(0, 2): Tools.set(x, true)
			ok("everything together " + n, single.size() > 0 and draw(Vector2i(12, 20), Vector2i(17, 25)) == with_mirrors(single))
			for x in MIRRORS: Tools.set(x, false)
			Tools.edit_unit.active = 0
	# it can be changed during a drag
	await use("RectangleTool"); clear(); node.draw_start(from); node.draw_move(from + Vector2i(5, 5)); node.draw_preview(); var a = shown(); b.button_pressed = false; node.draw_preview(); ok("during a drag", area(a) == Rect2i(25, 23, 11, 11) and area(shown()) == Rect2i(30, 28, 6, 6)); b.button_pressed = true; node.cancel_tool()
	# other tools only use the key
	await use("LineTool", {"thickness": 1}); clear(); node.draw_start(from); node.draw_move(from + Vector2i(8, 0)); node.draw_end(from + Vector2i(8, 0)); ok("lines stay", area(points_of(pixels())) == Rect2i(30, 28, 9, 1))
	Tools.assign_tool("RectSelect", 1); await w(2); var s = Tools.get_tool(1).tool_node; s.draw_start(from); s.draw_move(from + Vector2i(6, 4)); s.draw_end(from + Vector2i(6, 4)); await w(2); ok("selections stay %s" % project.selection_map.get_used_rect(), project.selection_map.get_used_rect() == Rect2i(from, Vector2i(7, 5))); project.selection_map.clear(); project.selection_map_changed()
	# saved toolbars
	var added = MainToolbar.NEW_ITEMS + MainToolbar.TOOL_OPTIONS + PackedStringArray(["brush_size"]); added.remove_at(added.find("draw_from_center")); var old_default = MainToolbar.DEFAULT_ITEMS.duplicate(); old_default.remove_at(old_default.find("draw_from_center"))
	var load_saved = func(items): Global.config_cache.set_value("toolbars", "main", PackedStringArray(items)); Global.config_cache.set_value("toolbars", "main_added_items", added); return Array(bar._load_items())
	ok("saved default toolbar", load_saved.call(old_default) == Array(MainToolbar.DEFAULT_ITEMS)); ok("saved custom toolbar", load_saved.call(["undo", "vertical_mirror", "redo", "horizontal_mirror", "cut"]) == ["undo", "vertical_mirror", "redo", "horizontal_mirror", "draw_from_center", "cut"])
	var none = load_saved.call(["undo", ">", "cut"]); ok("no mirrors in the toolbar %s" % [none], none.has("draw_from_center") and none.size() < 8); none.erase("draw_from_center"); Global.config_cache.set_value("toolbars", "main", PackedStringArray(none)); ok("stays removed", not "draw_from_center" in bar._load_items())
	# the key, the menu and resetting
	var e = InputEventKey.new(); e.keycode = KEY_F9; e.physical_keycode = KEY_F9; InputMap.action_add_event("draw_from_center", e); await key("F9"); ok("key off", not Tools.draw_from_center); await key("F9"); ok("key on", Tools.draw_from_center and b.button_pressed); InputMap.action_erase_events("draw_from_center")
	Tools.options_reset.emit(); ok("reset", not Tools.draw_from_center and not b.button_pressed)
	b.button_pressed = true; await shot("center"); b.button_pressed = false
	done()
