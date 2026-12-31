# the selection tools also select in the diagonal mirrors, their previews show the same, and one undo brings back the selection
const MIRRORS = ["horizontal_mirror", "vertical_mirror", "diagonal_xy_mirror", "diagonal_x_minus_y_mirror"]; const PREVIEWS = ["EllipseSelect", "Lasso", "PaintSelect", "PolygonSelect"]
const FORMS = {"RectSelect": [[3, 5], [15, 11]], "EllipseSelect": [[3, 5], [15, 11]], "Lasso": [[3, 5], [15, 7], [9, 14], [3, 5]], "PaintSelect": [[4, 5], [14, 9]], "PolygonSelect": [[3, 5], [15, 7], [9, 14], [3, 5]]}
var node; var size: Vector2i; var project; var known = {}
func mirror(on): for m in MIRRORS: Tools.set(m, m in on)
func use(tool):
	if Tools.get_tool(1).tool_node.name != tool: Tools.assign_tool(tool, 1); await w(2)
	node = Tools.get_tool(1).tool_node; if tool == "PaintSelect": node.set_config({"draw_mode": 0, "brush_type": 0, "brush_index": 0, "brush_size": 3}); node.update_config()
func points_of(im): # the pixels that are not transparent
	var data = im.get_data(); var list = []; for i in size.x * size.y: if data[i * 2 + 1] > 0: list.append(Vector2i(i % size.x, i / size.x))
	return list
func selected(): return points_of(project.selection_map.get_region(Rect2i(Vector2i.ZERO, size))) if project.has_selection else []
func shown():
	node.draw_preview(); var t = Global.canvas.previews_sprite.texture; return points_of(t.get_image()) if t else []
func with_mirrors(list):
	var all = {}; for q in list: all[q] = true; for r in Tools.get_mirrored_positions(q): if Rect2i(Vector2i.ZERO, size).has_point(r): all[r] = true
	var sorted = all.keys(); sorted.sort_custom(func(a, b): return a.y < b.y or a.y == b.y and a.x < b.x); return sorted
func drag(tool, offset = Vector2i.ZERO): # returns the preview from before the end
	var points = FORMS[tool].map(func(q): return Vector2i(q[0], q[1]) + offset); var preview = []
	if tool == "PolygonSelect":
		for i in points.size():
			if i == points.size() - 1: node._last_position = points[i - 1]; preview = shown() # without the circle that shows the end
			node.draw_start(points[i]); node.draw_end(points[i])
	else:
		node.draw_start(points[0]); for q in points.slice(1): node.draw_move(q)
		if tool in PREVIEWS: preview = shown()
		node.draw_end(points[-1])
	return preview
func clear(): project.selection_map.clear(); project.selection_map_changed()
func _ready():
	await start(); var all = [[MIRRORS[0]], [MIRRORS[1]], [MIRRORS[0], MIRRORS[1]], [MIRRORS[2]], [MIRRORS[3]], [MIRRORS[2], MIRRORS[3]], [MIRRORS[0], MIRRORS[2]], [MIRRORS[1], MIRRORS[3]], MIRRORS]
	for s in [Vector2i(48, 48), Vector2i(41, 32), Vector2i(30, 47)]:
		size = s; project = await fresh(size); project.x_minus_y_symmetry_point += Vector2(2, 0)
		for tool in FORMS:
			await use(tool); mirror([]); clear(); var plain_preview = drag(tool); var plain = selected(); ok("%s selects %s" % [tool, size], plain.size() > 20)
			for m in all:
				mirror(m); clear(); var n = "%s, %s, %s" % [tool, size, "+".join(m)]; var preview = drag(tool); var got = selected()
				ok("selected: " + n, got == with_mirrors(plain)); if tool in PREVIEWS: ok("preview: " + n, preview == with_mirrors(plain_preview) and preview.all(func(q): return q in got))
				# undo, and subtracting from another selection
				project.undo_redo.undo(); ok("one undo: " + n, selected().is_empty()); project.undo_redo.redo(); ok("redo: " + n, selected() == got)
				clear(); project.selection_map.select_rect(Rect2i(0, 0, 20, 20)); project.selection_map_changed(); Input.action_press("selection_subtract"); var subtracted = selected(); drag(tool); Input.action_release("selection_subtract"); ok("subtracted: " + n, selected() == subtracted.filter(func(q): return not q in got));
			mirror([])
	# a filled box that is cut off by the selection
	size = Vector2i(41, 32); project = await fresh(size); Tools.assign_tool("IsometricBoxTool", 1); await w(2); node = Tools.get_tool(1).tool_node; Tools.assign_color(Color(.9, .1, .2), 1)
	for thickness in [1, 3]:
		node.set_config({"fill_inside": true, "thickness": thickness}); node.update_config()
		for r in [Rect2i(8, 3, 18, 25), Rect2i(5, 12, 30, 16), Rect2i(12, 10, 7, 20), Rect2i(0, 0, 41, 32)]:
			project.selection_map.clear(); project.selection_map.select_rect(r); project.selection_map_changed(); mirror([]); var plain = box()
			for m in all:
				mirror(m); var wanted = {}; for q in plain: wanted[q] = true; for x in Tools.get_mirrored_positions(q): if r.has_point(x) and Rect2i(Vector2i.ZERO, size).has_point(x): wanted[x] = true
				var got = box(); ok("filled box, %s px, %s, %s" % [thickness, r, "+".join(m)], got.size() == wanted.size() and got.all(func(q): return wanted.has(q)))
	mirror([]); done()
func box():
	cel().image.fill(Color(0, 0, 0, 0)); for q in [Vector2i(4, 14), Vector2i(12, 18), Vector2i(13, 18), Vector2i(21, 14), Vector2i(21, 8)]: node.draw_start(q); node.draw_end(q)
	var list = []; var c = cel(); for y in c.image.get_height(): for x in c.image.get_width(): if c.image.get_pixel(x, y).a > 0: list.append(Vector2i(x, y) + c.offset)
	return list
