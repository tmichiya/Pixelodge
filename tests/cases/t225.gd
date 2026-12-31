# diagonal mirrors: the preview of the shape tools shows what will be drawn, the filled isometric box is drawn in them, and it stays fast
const RED = Color(.9, .1, .2); const MIRRORS = ["horizontal_mirror", "vertical_mirror", "diagonal_xy_mirror", "diagonal_x_minus_y_mirror"]
const BOX = [Vector2i(4, 14), Vector2i(12, 18), Vector2i(13, 18), Vector2i(21, 14), Vector2i(21, 8)]; const EDGE = [Vector2i(-4, 10), Vector2i(4, 14), Vector2i(5, 14), Vector2i(13, 10), Vector2i(13, 4)]
var node; var size: Vector2i; var project
func pixels(): var im = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8); var c = cel(); im.blit_rect(c.image, Rect2i(Vector2i.ZERO, c.image.get_size()), c.offset); return im
func clear(): cel().image.fill(Color(0, 0, 0, 0)); cel().update_texture()
func mirror(on): for m in MIRRORS: Tools.set(m, m in on)
func use(tool, config):
	if Tools.get_tool(1).tool_node.name != tool: Tools.assign_tool(tool, 1); await w(2)
	node = Tools.get_tool(1).tool_node; Tools.assign_color(RED, 1); var c = {"brush_type": 0, "brush_size": 1, "brush_density": 100, "fill_inside": false, "radius": 0, "close_shape": true, "thickness": 1}; c.merge(config, true); c.brush_index = c.brush_type; node.set_config(c); node.update_config()
func points_of(im):
	var list = []; for y in size.y: for x in size.x: if im.get_pixel(x, y).a > 0: list.append(Vector2i(x, y))
	return list
func shown(): # the pixels of the preview
	var s = Global.canvas.previews_sprite; var im = Image.create(size.x, size.y, false, Image.FORMAT_LA8); if s.texture: var t = s.texture.get_image(); im.blit_rect(t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i(s.position))
	return points_of(im)
func with_mirrors(list): # moves every pixel on its own
	var all = {}; for q in list: all[q] = true; for r in Tools.get_mirrored_positions(q): if Rect2i(Vector2i.ZERO, size).has_point(r): all[r] = true
	var sorted = all.keys(); sorted.sort_custom(func(a, b): return a.y < b.y or a.y == b.y and a.x < b.x); return sorted
func box(points): clear(); for p in points: node.draw_start(p); node.draw_end(p)
func stop(): node.call("_reset_tool" if node.has_method("_reset_tool") else "_clear")
func begin(tool, far): # draws until there is a preview
	match tool:
		"PolygonTool": node.draw_start(Vector2i(4, 5)); node._points.assign([Vector2i(4, 5), Vector2i(18, 7), Vector2i(9, 20 if not far else 40)])
		"CurveTool": node._drawing = true; Tools.active_multi_state_tools += 1; Global.canvas.current_pixel = Vector2(12, 12); node._curve.add_point(Vector2(5.5, 5.5), Vector2.ZERO, Vector2(12, 0)); node._curve.add_point(Vector2(20.5, 18.5), Vector2(-5, -9 if not far else -40), Vector2(3, 9))
		_: node.draw_start(Vector2i(3, 5)); node.draw_move(Vector2i(17, 14) if not far else Vector2i(-6, 22))
	node.draw_preview(); return shown()
func _ready():
	await start(); var diagonal = [[MIRRORS[2]], [MIRRORS[3]], [MIRRORS[2], MIRRORS[3]], [MIRRORS[0], MIRRORS[2]], [MIRRORS[1], MIRRORS[3]], MIRRORS]
	for s in [Vector2i(48, 48), Vector2i(41, 32), Vector2i(30, 47)]:
		size = s; project = await fresh(size); project.x_minus_y_symmetry_point += Vector2(2, 0)
		# every pixel moves in the same way
		mirror(MIRRORS); var used = {}; for y in size.y: for x in size.x: for f in [false, true]: used[[f, Tools.calculate_mirror_diagonal(Vector2i(x, y), project, f) - (Vector2i(y, x) if f else Vector2i(-y, -x))]] = true
		ok("straight mirrors %s" % size, used.size() == 2)
		for t in [["RectangleTool", 1, false], ["RectangleTool", 4, true], ["EllipseTool", 1, false], ["EllipseTool", 3, true], ["LineTool", 1, false], ["LineTool", 4, false], ["PolygonTool", 1, false], ["PolygonTool", 3, false], ["CurveTool", 1, false], ["CurveTool", 3, false]]:
			for far in [false, true]:
				await use(t[0], {"brush_size": t[1], "fill_inside": t[2]}); mirror([]); clear(); var plain = begin(t[0], far); stop()
				var same = plain.size() > 0; var drawn = true
				for m in diagonal:
					mirror(m); var got = begin(t[0], far); if got != with_mirrors(plain): same = false; print("DBG preview ", t, m, far, size, " ", got.size(), " ", with_mirrors(plain).size())
					if t[0] in ["RectangleTool", "EllipseTool", "LineTool"]:
						node.draw_end(Vector2i(17, 14) if not far else Vector2i(-6, 22)); if points_of(pixels()) != got: drawn = false; print("DBG drawn ", t, m, far, size, " ", points_of(pixels()).size(), " ", got.size())
						clear()
					else: stop()
				ok("preview of %s %s %s" % [t, "outside" if far else "inside", size], same); ok("the preview is what gets drawn: %s %s %s" % [t, "outside" if far else "inside", size], drawn)
		# the mirrors can be changed during a drag
		await use("RectangleTool", {}); mirror([]); var before = begin("RectangleTool", false); mirror([MIRRORS[2]]); node.draw_preview(); ok("turning on a mirror updates the preview %s" % size, shown() == with_mirrors(before) and shown() != before); node.cancel_tool()
		# the filled box
		for thickness in [1, 3]:
			await use("IsometricBoxTool", {"fill_inside": true, "thickness": thickness})
			for place in ["center", "edge", "selection"]:
				var points = EDGE if place == "edge" else BOX
				if place == "selection": project.selection_map.select_rect(Rect2i(8, 3, 18, 25)); project.selection_map_changed()
				mirror([]); box(points); var plain = pixels()
				for m in diagonal.slice(0, 3 if place == "selection" else 6):
					mirror(m); box(points); var got = pixels(); var wanted = plain.duplicate()
					for q in points_of(plain): for r in Tools.get_mirrored_positions(q): if project.can_pixel_get_drawn(r): wanted.set_pixelv(r, plain.get_pixelv(q))
					# where the copies overlap, only the order is different
					var wrong = 0; var counts = {}
					for q in points_of(plain): counts[q] = counts.get(q, 0) + 1; for r in Tools.get_mirrored_positions(q): counts[r] = counts.get(r, 0) + 1
					for y in size.y: for x in size.x: var v = Vector2i(x, y); var overlap = counts.get(v, 0) > 1 and got.get_pixelv(v).a > 0; if not overlap and not got.get_pixelv(v).is_equal_approx(wanted.get_pixelv(v)): wrong += 1
					ok("filled box, %s, %s px, %s, %s" % [place, thickness, size, "+".join(m)], wrong == 0 and (place == "selection" or got.get_data() != plain.get_data()))
					var after = got.get_data(); project.undo_redo.undo(); var undone = pixels().is_invisible(); project.undo_redo.redo(); ok("one undo removes all sides, %s, %s px, %s, %s" % [place, thickness, size, "+".join(m)], undone and pixels().get_data() == after)
				if place == "selection": project.selection_map.clear(); project.selection_map_changed()
	# the time of the preview of a circle on a large canvas
	size = Vector2i(2000, 2000); project = await fresh(size); await use("EllipseTool", {"fill_inside": true, "brush_type": 2})
	for m in [[], [MIRRORS[0], MIRRORS[1]], [MIRRORS[2]], MIRRORS]:
		mirror(m); var times = []; node.draw_start(Vector2i(850, 700))
		for i in 30: node.draw_move(Vector2i(1135 + i, 985 + i)); var t = Time.get_ticks_usec(); node.draw_preview(); times.append((Time.get_ticks_usec() - t) / 1000.0)
		node.cancel_tool(); times.sort(); print("TIME ", m, " ", times[15]); ok("fast preview " + "+".join(m), times[15] < 100)
	mirror([]); done()
