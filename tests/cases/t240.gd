# the straight line mode: lines whose steps are all equally long, with the line tool and with the Shift lines of the pencil and the eraser
const MIRRORS = ["horizontal_mirror", "vertical_mirror", "diagonal_xy_mirror", "diagonal_x_minus_y_mirror"]; const SIZE = Vector2i(96, 96); const ALL = Rect2i(Vector2i.ZERO, SIZE); const FROM = Vector2i(46, 44)
var node; var project; var ends = []
func use(tool, config = {}):
	if Tools.get_tool(1).tool_node.name != tool: Tools.assign_tool(tool, 1); await w(2)
	node = Tools.get_tool(1).tool_node; var c = {"brush_type": 0, "brush_size": 1, "brush_density": 100}; c.merge(config, true); c.brush_index = c.brush_type; node.set_config(c); node.update_config(); Tools.assign_color(Color.RED, 1)
func fill(blue): var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8); im.fill(Color.BLUE if blue else Color(0, 0, 0, 0)); paint(im)
func pixels(): var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8); var c = cel(); im.blit_rect(c.image, Rect2i(Vector2i.ZERO, c.image.get_size()), c.offset); return im
func points_of(im, erased = false):
	var list = []
	for y in SIZE.y: for x in SIZE.x: if (im.get_pixel(x, y).a > 0) != erased: list.append(Vector2i(x, y))
	return list
func shown():
	var s = Global.canvas.previews_sprite; var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_LA8)
	if s.texture: var t = s.texture.get_image(); im.blit_rect(t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i(s.position))
	return points_of(im)
func line(from, to, keys = []): # the line tool; nothing if the preview or undoing is wrong
	cel().image.fill(Color(0, 0, 0, 0)); node.draw_start(from); for k in keys: Input.action_press(k)
	node.draw_move(to); node.draw_preview(); var preview = shown(); node.draw_end(to); for k in keys: Input.action_release(k)
	var got = points_of(pixels()); project.undo_redo.undo(); var empty = pixels().is_invisible()
	if got != preview or not empty: print("DBG preview ", got, preview, empty); return []
	return got
func shift_line(from, to, keys = []): # the pencil or the eraser
	var erases = node.name == "Eraser"; fill(erases); Input.action_press("draw_create_line"); node.draw_start(from); for k in keys: Input.action_press(k)
	node.draw_move(to); var corners = []; for p in node._line_polylines: corners.append_array(Array(p).map(func(q): return Vector2i(q)))
	var area = rect(corners).size - Vector2i.ONE; node.draw_end(to); Input.action_release("draw_create_line"); for k in keys: Input.action_release(k)
	var got = points_of(pixels(), erases); if area != rect(got).size: print("DBG indicator ", area, rect(got)); return []
	return got
func rect(list):
	var r = Rect2i()
	for q in list:
		var one = q if q is Rect2i else Rect2i(q, Vector2i.ONE); r = r.merge(one) if r.has_area() else one
	return r
func steps(list): # the lengths of all steps of a line, along the longer side
	var r = rect(list); var tall = r.size.y > r.size.x; var rows = {}
	for q in list: var k = q.x if tall else q.y; rows[k] = rows.get(k, 0) + 1
	return rows.values()
func is_even(list): var s = steps(list); return list.size() == maxi(rect(list).size.x, rect(list).size.y) and s.all(func(x): return x == s[0])
func brute(d): # the shortest distance between the mouse and the end of any even line
	if ends.is_empty(): for a in range(1, 70): for b in range(1, 70): if maxi(a, b) % mini(a, b) == 0: ends.append(Vector2(a - 1, b - 1))
	return ends.reduce(func(best, q): return minf(best, q.distance_to(d.abs())), INF)
func mirrored(list):
	var all = {}
	for q in list:
		all[q] = true
		for r in Tools.get_mirrored_positions(q): if ALL.has_point(r): all[r] = true
	var sorted = all.keys(); sorted.sort_custom(func(a, b): return a.y < b.y or a.y == b.y and a.x < b.x); return sorted
func thick(list, size):
	var all = {}
	for q in list: for y in size: for x in size: all[q + Vector2i(x, y) - Vector2i.ONE * (size >> 1)] = true
	return all.size()
func _ready():
	await start(); project = await fresh(SIZE); var g = Global.control.global_tool_options; var b = g.straight_line_mode; var bar = Global.top_menu_container.main_toolbar
	ok("off at first", not Tools.straight_line_mode and not b.button_pressed and InputMap.action_get_events("straight_line_mode").is_empty()); ok("name %s" % g.get_item_text("straight_line_mode"), g.get_item_text("straight_line_mode") == "直線モード" and Keychain.actions.has(&"straight_line_mode"))
	var parts = []
	for c in bar._container.get_children(): parts.append_array(c.get_parts() if c is SplitButton else [c])
	ok("beside the other button", parts[parts.find(b) - 1] == g.draw_from_center and b.is_visible_in_tree())
	# the same lines as before while it is off
	await use("LineTool"); var before = []; for d in [Vector2i(13, 4), Vector2i(-7, 20), Vector2i(9, 9)]: before.append(line(FROM, FROM + d)); ok("off %s" % d, before[-1].size() > 0 and before[-1].all(func(q): return q in Geometry2D.bresenham_line(FROM, FROM + d)))
	b.button_pressed = true; ok("on, and it is saved", Tools.straight_line_mode and Global.config_cache.get_value("tools", "straight_line_mode"))
	# every end around the first point: even, and the nearest one
	var wrong = []; var slopes = {}
	for y in range(-45, 46): for x in range(-45, 46):
		var d = Vector2i(x, y); var e = EvenLine.find_ends(FROM, FROM + d); var list = EvenLine.get_points(e[0], e[1]); var size = (e[1] - e[0]).abs() + Vector2i.ONE; slopes[Vector2(size) / mini(size.x, size.y)] = true
		if e[0] != FROM or list[0] != FROM or list[-1] != e[1] or not is_even(list) or x >= 0 and y >= 0 and absf(Vector2(e[1] - FROM - d).length() - brute(d)) > .001: wrong.append(d)
	ok("all ends %s" % [wrong.slice(0, 5)], wrong.is_empty()); ok("steps without a limit", range(1, 20).all(func(n): return slopes.has(Vector2(n, 1)) and slopes.has(Vector2(1, n))))
	for c in [[Vector2i(13, 4), 3], [Vector2i(20, -4), 4], [Vector2i(-7, 20), 3], [Vector2i(-30, -2), 10], [Vector2i(9, 10), 1], [Vector2i(25, 0), 26], [Vector2i(0, -9), 10]]:
		var got = line(FROM, FROM + c[0]); ok("line %s %s" % [c[0], steps(got)], FROM in got and is_even(got) and steps(got)[0] == c[1])
	# the key of the angle
	for c in [[Vector2i(30, 2), 0], [Vector2i(30, 9), 2], [Vector2i(-20, 17), 1], [Vector2i(11, -30), 2]]:
		var got = line(FROM, FROM + c[0], ["shape_perfect"]); var s = steps(got); ok("angle key %s %s" % [c[0], s], is_even(got) and (s.size() == 1 if c[1] == 0 else s[0] == c[1]))
	node.draw_start(FROM); node.draw_move(FROM + Vector2i(20, -10)); ok("shown angle " + node.cursor_text, node.cursor_text == "26.57°"); node.cancel_tool()
	# from the center
	for key in [false, true]:
		Tools.draw_from_center = not key; var held = ["shape_center"] if key else []
		for d in [Vector2i(13, 4), Vector2i(-20, 10), Vector2i(-7, -20), Vector2i(12, -12), Vector2i(16, 0), Vector2i(0, 9)]:
			var got = line(FROM, FROM + d, held); var r = rect(got); var off = (Vector2(r.position) + Vector2(r.size - Vector2i.ONE) / 2 - Vector2(FROM)).abs(); var run = steps(got)[0] if got else 0
			ok("center %s %s %s %s" % [key, d, steps(got), off], FROM in got and is_even(got) and (off == Vector2.ZERO or off.x <= .5 and off.y <= .5 and run % 2 == 0 and steps(got).size() > 1))
	Tools.draw_from_center = false
	# the edit unit: whole blocks, and the nearest ones
	for size in [Vector2i(8, 8), Vector2i(16, 8), Vector2i(6, 10)]:
		Tools.edit_unit.set_unit(1, EditUnit.Mode.SIZE, size); Tools.edit_unit.active = 1; var bad = []; var from = size * 4 + Vector2i(2, 3)
		for center in [false, true]:
			for y in range(-4, 5): for x in range(-4, 5):
				var e = EvenLine.find_ends(from, from + Vector2i(x, y) * size, 0.0, Tools.edit_unit, center); var list = EvenLine.get_points(e[0], e[1]); var r = rect(list); var flat = r.size.x == 1 or r.size.y == 1; var mid = Rect2i(size * 4, size)
				if not is_even(list) or r.position % size != Vector2i.ZERO or not flat and r.size % size != Vector2i.ZERO or not r.intersects(mid): bad.append([center, x, y, r])
				elif center and not flat and r.position + r.end != mid.position + mid.end: bad.append(["center", x, y, r])
				elif Vector2i(x, y) in [Vector2i(3, 0), Vector2i(0, -3)] and (not flat or maxi(r.size.x / size.x, r.size.y / size.y) != (7 if center else 4)): bad.append(["level", x, y, r])
		ok("edit unit %s %s" % [size, bad.slice(0, 3)], bad.is_empty())
	Tools.edit_unit.set_unit(1, EditUnit.Mode.SIZE, Vector2i(8, 8)); var unit = line(Vector2i(34, 34), Vector2i(60, 45)); ok("line with the edit unit %s" % rect(unit), rect(unit) == Rect2i(32, 32, 32, 16) and is_even(unit)); var unit_angle = line(Vector2i(34, 34), Vector2i(70, 50), ["shape_perfect"]); ok("with the angle key %s" % rect(unit_angle), is_even(unit_angle) and steps(unit_angle)[0] == 2 and rect(unit_angle).size % 8 == Vector2i.ZERO)
	Tools.edit_unit.active = 0; var unit_key = line(Vector2i(34, 34), Vector2i(60, 45), ["shape_edit_unit_1"]); ok("the key of the edit unit", unit_key == unit)
	# mirrors and thick brushes
	for m in [["horizontal_mirror"], ["vertical_mirror"], ["diagonal_xy_mirror"], MIRRORS]:
		for t in ["LineTool", "Pencil"]:
			await use(t); var f = line if t == "LineTool" else shift_line; for x in m: Tools.set(x, false)
			var alone = f.call(Vector2i(10, 20), Vector2i(33, 27)); for x in m: Tools.set(x, true)
			var got
			if t == "LineTool": got = line(Vector2i(10, 20), Vector2i(33, 27))
			else: cel().image.fill(Color(0, 0, 0, 0)); Input.action_press("draw_create_line"); node.draw_start(Vector2i(10, 20)); node.draw_move(Vector2i(33, 27)); node.draw_end(Vector2i(33, 27)); Input.action_release("draw_create_line"); got = points_of(pixels())
			ok("mirrors %s %s" % [t, m], alone.size() > 0 and got == mirrored(alone)); for x in m: Tools.set(x, false)
	await use("LineTool"); var thin = line(FROM, FROM + Vector2i(20, 7))
	for size in [2, 5, 12]: await use("LineTool", {"brush_size": size}); ok("size %s" % size, line(FROM, FROM + Vector2i(20, 7)).size() == thick(thin, size))
	# Shift lines of the pencil and the eraser, and normal strokes
	var free = {}; var with_key = {}
	for t in ["Pencil", "Eraser"]:
		for pp in [false, true]:
			Tools.pixel_perfect = pp; await use(t)
			for d in [Vector2i(20, 7), Vector2i(-7, 20), Vector2i(12, -12), Vector2i(25, 1)]: var got = shift_line(FROM, FROM + d); ok("%s %s %s %s" % [t, pp, d, steps(got)], FROM in got and is_even(got) and got == line_points(d))
			for c in [[Vector2i(30, 8), 2 if pp else 4], [Vector2i(30, 15), 2], [Vector2i(3, -30), 0], [Vector2i(-20, 18), 1]]: var got = shift_line(FROM, FROM + c[0], ["draw_snap_angle"]); var s = steps(got); ok("%s, angle key %s %s %s" % [t, pp, c[0], s], is_even(got) and (s.size() == 1 if c[1] == 0 else s[0] == c[1]))
			var strokes = []
			for on in [true, false]:
				Tools.straight_line_mode = on; fill(t == "Eraser"); node.draw_start(FROM); for d in [Vector2i(5, 2), Vector2i(13, 4), Vector2i(8, 17)]: node.draw_move(FROM + d)
				node.draw_end(FROM + Vector2i(8, 17)); strokes.append(points_of(pixels(), t == "Eraser"))
			ok("normal strokes stay the same %s %s" % [t, pp], strokes[0].size() > 20 and strokes[0] == strokes[1] and (pp or Vector2i(13, 4) + FROM in strokes[0]) and rect(strokes[0]).size == Vector2i(14, 18))
			var off = shift_line(FROM, FROM + Vector2i(13, 4)); ok("off %s %s" % [t, pp], off.size() > 0 and off.all(func(q): return q in Geometry2D.bresenham_line(FROM, FROM + Vector2i(13, 4))) and not is_even(off)); Tools.straight_line_mode = true
		Tools.pixel_perfect = false; await use(t, {"brush_size": 5}); ok("thick " + t, shift_line(FROM, FROM + Vector2i(20, 7)).size() == thick(line_points(Vector2i(20, 7)), 5))
	# turned off during a drag: the line stays like its preview until the mouse moves
	await use("LineTool"); cel().image.fill(Color(0, 0, 0, 0)); node.draw_start(FROM); node.draw_move(FROM + Vector2i(13, 4)); node.draw_preview(); var a = shown(); b.button_pressed = false; node.draw_preview(); var same = shown() == a; node.draw_move(FROM + Vector2i(13, 4)); node.draw_preview(); ok("during a drag", same and is_even(a) and shown() == before[0]); node.cancel_tool(); b.button_pressed = true
	# saved toolbars
	var added = MainToolbar.NEW_ITEMS + MainToolbar.TOOL_OPTIONS + PackedStringArray(["brush_size"]); added.remove_at(added.find("straight_line_mode")); var old_default = MainToolbar.DEFAULT_ITEMS.duplicate(); old_default.remove_at(old_default.find("straight_line_mode"))
	var load_saved = func(items): Global.config_cache.set_value("toolbars", "main", PackedStringArray(items)); Global.config_cache.set_value("toolbars", "main_added_items", added); return Array(bar._load_items())
	ok("saved default toolbar", load_saved.call(old_default) == Array(MainToolbar.DEFAULT_ITEMS)); ok("saved custom toolbar", load_saved.call(["undo", "draw_from_center", "cut"]) == ["undo", "draw_from_center", "straight_line_mode", "cut"]); ok("only the mirrors", load_saved.call(["vertical_mirror", "cut"]) == ["vertical_mirror", "straight_line_mode", "cut"])
	Global.config_cache.set_value("toolbars", "main", PackedStringArray(["undo", "draw_from_center"])); ok("stays removed", not "straight_line_mode" in bar._load_items())
	# the key, the menu and resetting
	var e = InputEventKey.new(); e.keycode = KEY_F9; e.physical_keycode = KEY_F9; InputMap.action_add_event("straight_line_mode", e); await key("F9"); ok("key off", not Tools.straight_line_mode); await key("F9"); ok("key on", Tools.straight_line_mode and b.button_pressed); InputMap.action_erase_events("straight_line_mode")
	var menu = ToolOptionsMenu.new(); add_child(menu); menu._update_items(); var i = menu.get_item_index(ToolOptionsMenu.Options.STRAIGHT_LINE_MODE); var checked = menu.is_item_checked(i); menu.id_pressed.emit(ToolOptionsMenu.Options.STRAIGHT_LINE_MODE); ok("menu %s" % tr(menu.get_item_text(i)), checked and not menu.is_item_checked(i) and not Tools.straight_line_mode and tr(menu.get_item_text(i)) == "直線モード"); menu.free()
	b.button_pressed = true; Tools.options_reset.emit(); ok("reset", not Tools.straight_line_mode and not b.button_pressed)
	# large distances do not take long
	var t0 = Time.get_ticks_usec(); for n in 100: EvenLine.find_ends(Vector2i.ZERO, Vector2i(4000 - n * 7, 1500 + n * 13))
	var ms = (Time.get_ticks_usec() - t0) / 100000.0; ok("fast enough %s ms" % ms, ms < 3)
	b.button_pressed = true; await use("LineTool"); cel().image.fill(Color(0, 0, 0, 0)); node.draw_start(Vector2i(10, 30)); node.draw_move(Vector2i(70, 50)); node.draw_end(Vector2i(70, 50)); Global.canvas.queue_redraw(); await shot("straight_on"); b.button_pressed = false; await shot("straight_off")
	done()
func line_points(d): var e = EvenLine.find_ends(FROM, FROM + d); var list = EvenLine.get_points(e[0], e[1]); list.sort_custom(func(a, b): return a.y < b.y or a.y == b.y and a.x < b.x); return Array(list)
