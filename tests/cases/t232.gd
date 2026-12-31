# "Draw from the center" for lines and for the rectangular and elliptical selections
const MIRRORS = ["horizontal_mirror", "vertical_mirror", "diagonal_xy_mirror", "diagonal_x_minus_y_mirror"]; const SIZE = Vector2i(64, 64); const FROM = Vector2i(30, 28); const ALL = Rect2i(Vector2i.ZERO, SIZE)
var node; var project
func use(tool):
	if Tools.get_tool(1).tool_node.name != tool: Tools.assign_tool(tool, 1); await w(2)
	node = Tools.get_tool(1).tool_node; if tool == "LineTool": node.set_config({"brush_type": 0, "brush_index": 0, "brush_size": 1, "brush_density": 100}); node.update_config(); Tools.assign_color(Color.RED, 1)
func points_of(im):
	var list = []
	for y in SIZE.y: for x in SIZE.x: if im.get_pixel(x, y).a > 0: list.append(Vector2i(x, y))
	return list
func shown():
	var s = Global.canvas.previews_sprite; var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_LA8)
	if s.texture: var t = s.texture.get_image(); im.blit_rect(t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i(s.position))
	return points_of(im)
func selected():
	var list = []
	for y in SIZE.y: for x in SIZE.x: if project.selection_map.is_pixel_selected(Vector2i(x, y)): list.append(Vector2i(x, y))
	return list
func select(r = Rect2i()):
	project.selection_map.clear(); if r.has_area(): project.selection_map.select_rect(r)
	project.selection_map_changed()
func area(list):
	var r = Rect2i(list[0], Vector2i.ONE) if list else Rect2i()
	for q in list: r = r.merge(Rect2i(q, Vector2i.ONE))
	return r
func hold(a, on = true): var e = InputEventAction.new(); e.action = a; e.pressed = on; Input.parse_input_event(e); await w(2)
func mirrored(list):
	var all = {}
	for q in list:
		all[q] = true
		for r in Tools.get_mirrored_positions(q): if ALL.has_point(r): all[r] = true
	var sorted = all.keys(); sorted.sort_custom(func(a, b): return a.y < b.y or a.y == b.y and a.x < b.x); return sorted
func drag(to, from = FROM, keys = []): # returns what is drawn or selected
	node.draw_start(from); node.draw_move(to); for k in keys: await hold(k)
	if keys: node.draw_move(to)
	if node.name != "RectSelect": node.draw_preview()
	var preview = shown(); var rect = node.get("_rect"); node.draw_end(to); for k in keys: await hold(k, false)
	if node.name == "LineTool":
		var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8); im.blit_rect(cel().image, Rect2i(Vector2i.ZERO, cel().image.get_size()), cel().offset); var got = points_of(im); if got != preview: print("DBG preview ", got, preview); return []
		project.undo_redo.undo(); if not cel().image.is_invisible(): print("DBG undo"); return []
		return got
	var got = selected(); if node.name == "EllipseSelect" and not Input.is_action_pressed("selection_subtract") and not Input.is_action_pressed("selection_intersect") and not preview.all(func(q): return q in got): print("DBG preview ", area(preview), area(got)); return []
	if node.name == "RectSelect" and node._rect == Rect2i() and not Tools.horizontal_mirror and not Tools.vertical_mirror and not Tools.diagonal_xy_mirror and not Tools.diagonal_x_minus_y_mirror and not Input.is_action_pressed("selection_add") and not Input.is_action_pressed("selection_subtract") and not Input.is_action_pressed("selection_intersect") and rect.intersection(ALL) != area(got): print("DBG rect ", rect); return []
	return got
func _ready():
	await start(); project = await fresh(SIZE); Tools.draw_from_center = true; Tools.edit_unit.set_unit(1, EditUnit.Mode.SIZE, Vector2i(8, 8))
	await use("LineTool")
	for d in [Vector2i(9, 5), Vector2i(-9, 5), Vector2i(-4, -12), Vector2i(8, 0), Vector2i(0, -7)]:
		var got = await drag(FROM + d); Tools.draw_from_center = false; var plain = await drag(FROM + d, FROM - d); var short = await drag(FROM + d); var by_key = []
		Input.action_press("shape_center"); by_key = await drag(FROM + d); Tools.draw_from_center = true; var held = await drag(FROM + d); Input.action_release("shape_center")
		ok("line %s" % d, got.size() > 0 and area(got) == Rect2i(FROM - d.abs(), d.abs() * 2 + Vector2i.ONE) and FROM in got and got == plain); ok("line with the key %s" % d, by_key == got and held == short)
	Input.action_press("shape_perfect"); var level = await drag(FROM + Vector2i(12, 1)); Input.action_release("shape_perfect"); ok("level line", area(level) == Rect2i(18, 28, 25, 1))
	for m in [["horizontal_mirror"], ["vertical_mirror"], ["diagonal_xy_mirror"], MIRRORS]:
		var alone = await drag(Vector2i(20, 24), Vector2i(14, 20)); for x in m: Tools.set(x, true)
		var got = await drag(Vector2i(20, 24), Vector2i(14, 20)); ok("line, mirrors %s" % [m], alone.size() > 0 and got == mirrored(alone))
		for x in m: Tools.set(x, false)
	Tools.edit_unit.active = 1
	for c in [[Vector2i(50, 34), Rect2i(16, 16, 40, 24)], [Vector2i(17, 17), Rect2i(16, 16, 40, 24)], [Vector2i(50, 30), Rect2i(16, 24, 40, 1)]]: var got = await drag(c[0], Vector2i(33, 28)); ok("line, edit unit %s %s" % [c[0], area(got)], area(got) == c[1])
	Tools.edit_unit.active = 0
	for t in ["RectSelect", "EllipseSelect"]:
		await use(t)
		for d in [Vector2i(9, 5), Vector2i(-9, 5), Vector2i(-7, -12), Vector2i(6, -3)]:
			select(); var got = await drag(FROM + d); project.undo_redo.undo(); ok("one undo %s %s" % [t, d], selected().is_empty()); Tools.draw_from_center = false; select(); var plain = await drag(FROM + d.abs(), FROM - d.abs()); Tools.draw_from_center = true; ok("%s %s" % [t, d], got == plain and area(got) == Rect2i(FROM - d.abs(), d.abs() * 2 + Vector2i.ONE))
		var to = FROM + Vector2i(9, 5); InputMap.action_erase_events("shape_center"); select(); var full = await drag(to); select(); var held = await drag(to, FROM, ["shape_center"]); ok("the key turns it off while held %s %s" % [t, area(held)], area(held) == Rect2i(FROM, Vector2i(10, 6)))
		Tools.draw_from_center = false; select(); var by_key = await drag(to, FROM, ["shape_center"]); Tools.draw_from_center = true; ok("the key alone " + t, by_key == full)
		select(); var square = await drag(to, FROM, ["shape_perfect"]); ok("1:1 " + t, area(square) == Rect2i(FROM - Vector2i(9, 9), Vector2i(19, 19)))
		# with another selection
		var other = Rect2i(0, 0, 32, 40); select(other); var before = selected(); project.selection_map.clear()
		for mode in [1, 2, 3]:
			for m in [[], ["horizontal_mirror"], MIRRORS]:
				select(); var alone = await drag(Vector2i(20, 24), Vector2i(14, 20)); for x in m: Tools.set(x, true)
				var wanted = mirrored(alone); select(other); var action = ["", "selection_add", "selection_subtract", "selection_intersect"][mode]; Input.action_press(action); var got = await drag(Vector2i(20, 24), Vector2i(14, 20)); Input.action_release(action)
				var set_a = {}; for q in before: set_a[q] = true
				var set_b = {}; for q in wanted: set_b[q] = true
				var expected = []
				for y in SIZE.y: for x in SIZE.x: var q = Vector2i(x, y); var a = set_a.has(q); var b = set_b.has(q); if [false, a or b, a and not b, a and b][mode]: expected.append(q)
				ok("mode %s %s %s" % [mode, t, m], alone.size() > 0 and got == expected)
				for x in m: Tools.set(x, false)
		for m in [["horizontal_mirror"], ["vertical_mirror"], ["diagonal_x_minus_y_mirror"], MIRRORS]:
			select(); var alone = await drag(Vector2i(20, 24), Vector2i(14, 20)); for x in m: Tools.set(x, true)
			select(); var got = await drag(Vector2i(20, 24), Vector2i(14, 20)); ok("mirrors %s %s" % [t, m], got == mirrored(alone)); for x in m: Tools.set(x, false)
		Tools.edit_unit.active = 1; for c in [Vector2i(50, 34), Vector2i(17, 17)]: select(); var got = await drag(c, Vector2i(33, 28)); ok("edit unit %s %s" % [t, area(got)], area(got) == Rect2i(16, 16, 40, 24))
		Tools.edit_unit.active = 0; select(); node.draw_start(FROM); node.draw_end(FROM); ok("a click selects nothing " + t, selected().is_empty())
		# moving a selection
		cel().image.fill(Color.RED); select(Rect2i(20, 20, 10, 10)); node.draw_start(Vector2i(24, 24)); node.draw_move(Vector2i(27, 26)); node.draw_end(Vector2i(27, 26)); await w(2); Global.transform_content_confirmed.emit(); await w(2); ok("moving stays the same %s %s" % [t, area(selected())], area(selected()) == Rect2i(23, 22, 10, 10)); cel().image.fill(Color(0, 0, 0, 0)); select()
	# snapping to the grid
	await use("RectSelect"); Global.grids[0].grid_size = Vector2i(8, 8); Global.snap_to_rectangular_grid_boundary = true; select(); var snapped = await drag(Vector2i(47, 41), Vector2i(31, 33)); ok("snapped to the grid %s" % area(snapped), area(snapped) == Rect2i(16, 24, 32, 16)); Global.snap_to_rectangular_grid_boundary = false
	Tools.draw_from_center = false; select(); done()
