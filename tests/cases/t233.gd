# adding, subtracting and intersecting with every selection tool, with and without mirrors, on pixels and on tiles
const MIRRORS = ["horizontal_mirror", "vertical_mirror", "diagonal_xy_mirror", "diagonal_x_minus_y_mirror"]; const SIZE = Vector2i(48, 48);
const FORMS = {"RectSelect": [[3, 5], [15, 11]], "EllipseSelect": [[3, 5], [15, 11]], "Lasso": [[3, 5], [15, 7], [9, 14], [3, 5]], "PaintSelect": [[4, 5], [14, 9]], "PolygonSelect": [[3, 5], [15, 7], [9, 14], [3, 5]], "MagicWand": [[10, 9]], "ColorSelect": [[10, 9]]}
var node; var project; var other = Rect2i(0, 0, 28, 33); var tiles = false
func mirror(on): for m in MIRRORS: Tools.set(m, m in on)
func use(tool):
	if Tools.get_tool(1).tool_node.name != tool: Tools.assign_tool(tool, 1); await w(2)
	node = Tools.get_tool(1).tool_node; if tool == "PaintSelect": node.set_config({"draw_mode": 0, "brush_type": 0, "brush_index": 0, "brush_size": 3}); node.update_config()
func selected():
	var all = {}
	for y in SIZE.y: for x in SIZE.x: if project.selection_map.is_pixel_selected(Vector2i(x, y)): all[Vector2i(x, y)] = true
	return all
func run(tool, action, r = Rect2i()): # returns the pixels that are selected after it
	project.selection_map.clear(); if r.has_area(): project.selection_map.select_rect(r)
	project.selection_map_changed(); if action: Input.action_press(action)
	var points = FORMS[tool].map(func(q): return Vector2i(q[0], q[1]) * (2 if tiles and FORMS[tool].size() > 1 else 1))
	if tool == "PolygonSelect": for q in points: node.draw_start(q); node.draw_end(q)
	else:
		node.draw_start(points[0]); for q in points.slice(1): node.draw_move(q)
		node.draw_end(points[-1])
	if action: Input.action_release(action)
	return selected()
func check(tool, m, n):
	mirror(m); var form = run(tool, "selection_add"); var before = {}
	for y in other.size.y: for x in other.size.x: before[Vector2i(x, y) + other.position] = true
	ok("selects %s" % n, form.size() > 10)
	for action in ["selection_add", "selection_subtract", "selection_intersect"]:
		var got = run(tool, action, other); var wrong = 0
		for y in SIZE.y: for x in SIZE.x:
			var q = Vector2i(x, y); var a = before.has(q); var b = form.has(q)
			if got.has(q) != {"selection_add": a or b, "selection_subtract": a and not b, "selection_intersect": a and b}[action]: wrong += 1
		ok("%s %s, wrong pixels: %s" % [action, n, wrong], wrong == 0)
		project.undo_redo.undo(); project.undo_redo.redo(); ok("redo %s %s" % [action, n], selected() == got)
	mirror([])
func _ready():
	await start(); project = await fresh(SIZE); var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8); im.fill(Color.BLUE)
	for r in [[Rect2i(6, 6, 14, 9), Color.RED], [Rect2i(26, 4, 12, 13), Color.GREEN], [Rect2i(8, 30, 9, 11), Color.RED], [Rect2i(29, 28, 10, 14), Color.WHITE]]: im.fill_rect(r[0], r[1])
	paint(im)
	for tool in FORMS: await use(tool); for m in [[], [MIRRORS[0]], [MIRRORS[1]], [MIRRORS[2]], [MIRRORS[0], MIRRORS[1]], MIRRORS]: check(tool, m, "%s %s" % [tool, "+".join(m)])
	# tiles
	var ts = TileSetCustom.new(Vector2i(8, 8), "tiles"); project.tilesets.append(ts); var tl = LayerTileMap.new(project, ts, "map"); Global.animation_timeline.add_layer(tl, project); await w(5)
	var c = cel(); ok("tile layer", c is CelTileMap); c.image.copy_from(im); c.update_tilemap(); TileSetPanel.placing_tiles = true; await w(3); ok("placing tiles", Tools.is_placing_tiles())
	tiles = true
	for r in [Rect2i(0, 0, 24, 32), Rect2i(16, 8, 32, 40)]: other = r; for tool in FORMS: await use(tool); for m in [[], [MIRRORS[0]], MIRRORS]: check(tool, m, "tiles %s %s %s" % [tool, r, "+".join(m)])
	# a moved layer
	c.change_offset(Vector2i(4, 4)); other = Rect2i(12, 4, 16, 24); await w(2)
	for tool in ["MagicWand", "ColorSelect"]: await use(tool); check(tool, [], "moved tiles %s" % tool)
	TileSetPanel.placing_tiles = false; done()
