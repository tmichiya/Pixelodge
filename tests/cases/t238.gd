# the lasso and the polygon selection select the same pixels as a test of every single pixel, and are fast
const MIRRORS = ["horizontal_mirror", "vertical_mirror", "diagonal_xy_mirror", "diagonal_x_minus_y_mirror"]
var node; var project; var s = 7
func rnd(n): s = (s * 1103515245 + 12345) & 0x7fffffff; return (s >> 8) % n
func pt(x, y): return Vector2i(x, y)
func inside(q, points): # exact, with whole numbers
	var odd = false
	for i in points.size():
		var a = points[i - 1]; var b = points[i]; var c = (b.x - a.x) * (q.y - a.y) - (b.y - a.y) * (q.x - a.x)
		if c == 0 and q.x >= mini(a.x, b.x) and q.x <= maxi(a.x, b.x) and q.y >= mini(a.y, b.y) and q.y <= maxi(a.y, b.y): return true
		if (a.y > q.y) != (b.y > q.y) and (c > 0) == (b.y > a.y): odd = not odd
	return odd
func polygons(): # every pixel, for simple forms and for random lines that cross each other and leave the area
	var shapes = [[pt(2, 2), pt(20, 2), pt(20, 15), pt(2, 15)], [pt(2, 2), pt(20, 15), pt(20, 2), pt(2, 15)], [pt(10, -9), pt(40, 12), pt(10, 33), pt(-9, 12)], [pt(12, 1), pt(18, 21), pt(1, 8), pt(23, 8), pt(6, 21)], [pt(3, 3), pt(9, 3), pt(9, 3), pt(3, 3)], [pt(5, 5), pt(5, 12), pt(5, 8)]]
	for i in 300: shapes.append(range(3 + rnd(12)).map(func(_k): return pt(rnd(60) - 15, rnd(50) - 12)))
	for i in 12: # lines like those of the lasso, which consist of single pixels
		var a = []; var from = pt(rnd(40) - 6, rnd(36) - 6)
		for k in 5: var to = pt(rnd(40) - 6, rnd(36) - 6); a.append_array(Geometry2D.bresenham_line(from, to)); from = to
		shapes.append(a)
	var wrong = 0; var godot = 0; var overlap = 0; var total = 0; var correct = 0
	for a in shapes:
		var points: Array[Vector2i] = []; points.assign(a); var area = Rect2i(rnd(5) - 2, rnd(5) - 2, 28, 24); var got = {}
		for r in DrawingAlgos.get_polygon_filling(points, area):
			if not area.encloses(r): wrong += 1
			for x in range(r.position.x, r.end.x): for y in range(r.position.y, r.end.y): overlap += int(got.has(pt(x, y))); got[pt(x, y)] = true
		var polygon = PackedVector2Array(points)
		for x in range(area.position.x, area.end.x): for y in range(area.position.y, area.end.y):
			var q = pt(x, y); var is_inside = inside(q, points); total += 1; wrong += int(got.has(q) != is_inside); godot += int(Geometry2D.is_point_in_polygon(q, polygon) != is_inside)
	ok("%s polygons, %s pixels: %s wrong, %s twice" % [shapes.size(), total, wrong, overlap], wrong == 0 and overlap == 0); print("DBG pixels where Geometry2D is wrong: ", godot)
	for a in [[], [pt(3, 3)], [pt(3, 3), pt(9, 9)]]: var points: Array[Vector2i] = []; points.assign(a); ok("nothing for %s points" % points.size(), DrawingAlgos.get_polygon_filling(points, Rect2i(0, 0, 20, 20)).is_empty())
func data(): return project.selection_map.get_data()
# what the tools did before: one pixel after the other
func select_slowly(points, map, previous, action):
	var tiles = Tools.is_placing_tiles(); var c = cel(); var size = map.get_size(); var bounds = Rect2i(points[0], Vector2i.ZERO); for q in points: bounds = bounds.expand(q)
	var all = {}; for q in points: if Rect2i(Vector2i.ZERO, size).has_point(q): all[q] = true
	for r in DrawingAlgos.get_polygon_filling(points, bounds): for x in range(r.position.x, r.end.x): all[pt(x, r.position.y)] = true
	for q in all:
		if action == "selection_intersect" and not previous.is_pixel_selected(q): continue
		var on = action != "selection_subtract"
		if tiles: map.select_rect(Rect2i(c.get_cell_position(q) * c.get_tile_size() + c.offset, c.get_tile_size()), on)
		if Rect2i(Vector2i.ZERO, size).has_point(q): map.select_pixel(q, on)
func check(tool, corners, action, mirrors, n):
	for m in MIRRORS: Tools.set(m, m in mirrors)
	project.selection_map.clear(); for r in [Rect2i(3, 4, 15, 14), Rect2i(24, 9, 9, 20), Rect2i(0, 25, 12, 5)] if action else [Rect2i(38, 30, 3, 3)]: project.selection_map.select_rect(r)
	project.selection_map_changed(); var previous = SelectionMap.new(); previous.copy_from(project.selection_map); if action: Input.action_press(action)
	node.draw_start(corners[0]); if tool == "PolygonSelect": node.draw_end(corners[0])
	for q in corners.slice(1): node.draw_move(q) if tool == "Lasso" else node.draw_start(q); if tool == "PolygonSelect": node.draw_end(q)
	if tool == "PolygonSelect": node.draw_start(corners[0])
	if tool == "PolygonSelect": node._last_position = pt(20, 2) # without the circle that shows the end
	node.draw_preview(); var image = Global.canvas.previews_sprite.texture.get_image(); var shown = {}
	for x in project.size.x: for y in project.size.y: if image.get_pixel(x, y).a > 0: shown[pt(x, y)] = true
	var points: Array[Vector2i] = node._draw_points.duplicate()
	if tool == "PolygonSelect": points.append_array(Geometry2D.bresenham_line(points[-1], corners[0]))
	var lines = [points] ; node.mirror_array(points, func(a): lines.append(a.duplicate())); var drawn = {}
	for a in ([node._draw_points + Geometry2D.bresenham_line(node._draw_points[-1], node._last_position)] if tool == "PolygonSelect" else [node._draw_points]): for q in a + node.mirror_array(a): if Rect2i(Vector2i.ZERO, project.size).has_point(q): drawn[q] = true
	var is_shown = shown.size() == drawn.size() and shown.keys().all(func(q): return drawn.has(q))
	node.draw_end(corners[0] if tool == "PolygonSelect" else corners[-1]); if action: Input.action_release(action)
	var wanted = SelectionMap.new(); wanted.copy_from(previous); if action in ["", "selection_intersect"]: wanted.clear()
	for a in lines: select_slowly(a, wanted, previous, action)
	var same = wanted.get_data() == data(); ok("%s, %s, %s, %s" % [tool, n, action, "+".join(mirrors)], same and is_shown); if not same or not is_shown: print("DBG ", same, " ", is_shown, " ", corners)
	for m in MIRRORS: Tools.set(m, false)
func count():
	var n = 0; var im = Global.canvas.previews_sprite.texture.get_image()
	for x in im.get_width(): for y in im.get_height(): n += int(im.get_pixel(x, y).a > 0)
	return n
func forms():
	var a = [[pt(5, 5), pt(30, 8), pt(24, 28), pt(8, 22)], [pt(4, 4), pt(33, 27), pt(33, 5), pt(4, 26)], [pt(-12, 9), pt(20, -10), pt(52, 14), pt(18, 44)]]
	var b = []; for i in 6: b.append(pt(rnd(60) - 10, rnd(50) - 8))
	return {"simple": a[0], "crosses itself": a[1], "leaves the canvas": a[2], "random": b}
func _ready():
	await start(); polygons(); project = await fresh(Vector2i(41, 33)); var sets = [[], [MIRRORS[0]], [MIRRORS[0], MIRRORS[1]], [MIRRORS[2]], MIRRORS]
	for tool in ["Lasso", "PolygonSelect"]:
		Tools.assign_tool(tool, 1); await w(2); node = Tools.get_tool(1).tool_node; var f = forms()
		for n in f: for action in ["", "selection_add", "selection_subtract", "selection_intersect"]: for m in sets: check(tool, f[n], action, m, n)
	# tiles, also on layers that have been moved
	var ts = TileSetCustom.new(Vector2i(8, 6), "tiles"); project.tilesets.append(ts); Global.animation_timeline.add_layer(LayerTileMap.new(project, ts, "map"), project); await w(5); TileSetPanel.placing_tiles = true; await w(2); ok("placing tiles", Tools.is_placing_tiles())
	for tool in ["Lasso", "PolygonSelect"]: for offset in [Vector2i.ZERO, Vector2i(5, 3), Vector2i(-3, -11)]:
		Tools.assign_tool(tool, 1); await w(2); node = Tools.get_tool(1).tool_node; cel().change_offset(offset); await w(1); var f = forms()
		for n in f: for action in ["selection_add", "selection_subtract", "selection_intersect"]: for m in [[], [MIRRORS[1]]]: check(tool, f[n], action, m, "tiles %s %s" % [offset, n])
	cel().change_offset(Vector2i.ZERO); ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC; cel().tile_shape = TileSet.TILE_SHAPE_ISOMETRIC; ok("isometric tiles", cel().get_tile_shape() == TileSet.TILE_SHAPE_ISOMETRIC)
	for action in ["selection_add", "selection_intersect"]: check("PolygonSelect", forms().simple, action, [], "isometric tiles")
	TileSetPanel.placing_tiles = false; await w(2)
	# the preview is drawn again after a change of the mirrors, a new line and another project
	project = await fresh(Vector2i(30, 30)); Tools.assign_tool("Lasso", 1); await w(2); node = Tools.get_tool(1).tool_node; node.draw_start(pt(2, 2)); node.draw_move(pt(2, 9)); node.draw_preview();
	ok("line %s" % count(), count() == 8); Tools.horizontal_mirror = true; node.draw_preview(); ok("with a mirror", count() == 16); Tools.horizontal_mirror = false; node.draw_preview(); ok("without it", count() == 8); node.cancel_tool(); ok("canceled", Global.canvas.previews_sprite.texture == null)
	node.draw_start(pt(5, 5)); node.draw_preview(); ok("a new line", count() == 1); node.cancel_tool()
	# speed
	project = await fresh(Vector2i(800, 600)); var least = INF
	for k in 3:
		project.selection_map.clear(); project.selection_map_changed(); node.draw_start(pt(780, 300)); for i in 220: node.draw_move(pt(400 + 380 * cos(TAU * i / 220), 300 + (280 + 9 * sin(i)) * sin(TAU * i / 220)))
		var t0 = Time.get_ticks_usec(); node.draw_end(pt(780, 300)); least = minf(least, (Time.get_ticks_usec() - t0) / 1000.0)
	ok("a large lasso takes %.0f ms" % least, least < 250 and project.selection_map.is_pixel_selected(pt(400, 300))); done()
