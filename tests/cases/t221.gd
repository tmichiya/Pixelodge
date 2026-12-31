# the pictures that the drawing tools make stay the same, with undo, redo and the preview. The hashes in drawn.txt
# are from before drawing was made faster. Hashes that are missing in the file are printed as "NEW name hash".
const SIZE = Vector2i(40, 32); const FILE = "res://tests/files/drawn.txt"
const PATH = [Vector2i(6, 5), Vector2i(20, 9), Vector2i(33, 30), Vector2i(41, 34), Vector2i(10, 20), Vector2i(-4, 14), Vector2i(8, 3)]
const SEMI = Color(.2, .4, .9, .5); const RED = Color(.9, .1, .2); const L = MOUSE_BUTTON_LEFT; const R = MOUSE_BUTTON_RIGHT
var known = {}; var names = {}; var base: Image; var indexed_base: Image; var projects = {}; var node; var bad = 0; var last
func noise(colors):
	var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8); var s = 12345
	for y in SIZE.y: for x in SIZE.x: s = (s * 1103515245 + 12345) & 0x7fffffff; im.set_pixel(x, y, colors[(s >> 12) % colors.size()])
	return im
func use(tool, config = {}, color = RED, other = Color(.1, .8, .3)):
	if Tools.get_tool(L).tool_node.name != tool: Tools.assign_tool(tool, L); await w(1)
	node = Tools.get_tool(L).tool_node; var c = {"brush_type": 0, "brush_index": 0, "brush_size": 1, "brush_density": 100, "brush_interpolate": 0, "strength": 1.0, "overwrite": false, "fill_inside": false, "spacing_mode": false, "effect": 0, "radius": 0, "remove_corners": false, "bezier_mode": 0, "close_shape": true}
	c.merge(config, true)
	if c.brush_type < 3: c.brush_index = c.brush_type
	if Tools.get_assigned_color(L) != color: Tools.assign_color(color, L)
	if Tools.get_assigned_color(R) != other: Tools.assign_color(other, R)
	if last != [node, c]: node.set_config(c); node.update_config(); last = [node, c]
func seen(): # the canvas as an image, and the colors of the palette in indexed mode
	var c = cel(); var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8); im.blit_rect_mask(c.image, c.image, Rect2i(Vector2i.ZERO, c.image.get_size()), c.offset); var data = im.get_data()
	if c.image.is_indexed: im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_R8); im.blit_rect(c.image.indices_image, Rect2i(Vector2i.ZERO, c.image.get_size()), c.offset); data.append_array(im.get_data())
	return data
func digest(data): var h = HashingContext.new(); h.start(HashingContext.HASH_MD5); h.update(data); return h.finish().hex_encode().left(8)
func check(n, h):
	names[n] = true
	if not known.has(n): print("NEW ", n, " ", h)
	elif known[n] != h: ok("same picture: " + n, false); bad += 1
func to(kind): if Global.current_project != projects[kind]: Global.tabs.current_tab = Global.projects.find(projects[kind]); await w(3)
func reset(kind = "rgb"):
	await to(kind)
	var c = cel(); var im = base if kind != "indexed" else indexed_base; c.image.copy_from_custom(im, kind == "indexed"); c.change_offset(Vector2i.ZERO); c.update_texture()
func draw(n, act, kind = "rgb", start_image = null, offset = Vector2i.ZERO): # draws, then checks undo and redo
	await reset(kind); if start_image: cel().image.copy_from_custom(start_image, cel().image.is_indexed); cel().change_offset(offset)
	var before = seen(); seed(7); act.call(); var after = seen(); check(n, digest(after)); var u = Global.current_project.undo_redo
	u.undo(); var undone = seen() == before; u.redo(); var redone = seen() == after
	if not undone or not redone or before == after and not n.contains("nothing") and not n.contains("indexed"): ok("undo %s, redo %s, changed %s: %s" % [undone, redone, before != after, n], false); bad += 1
func pen(points = PATH, values = []):
	return func():
		if values: Tools.pen_pressure = values[0]
		node.draw_start(points[0])
		for i in range(1, points.size()): if values: Tools.pen_pressure = values[i % values.size()] 
		for i in range(1, points.size()):
			if values: Tools.pen_pressure = values[i % values.size()]
			node.draw_move(points[i])
		node.draw_end(points[-1])
func shape(a, b): return func(): node.draw_start(a); node.draw_move(b); node.draw_end(b)
func preview(n):
	node.draw_preview(); var s = Global.canvas.previews_sprite; var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_LA8)
	if s.texture: var t = s.texture.get_image(); im.blit_rect_mask(t, t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i(s.position))
	check(n, digest(im.get_data()))
func mods(): # name: [property, value] of Tools, or a function which gets true and false
	var all = {"plain": {}}
	for m in ["horizontal_mirror", "vertical_mirror", "diagonal_xy_mirror", "diagonal_x_minus_y_mirror"]: all[m] = {m: true}
	all["both_mirrors"] = {"horizontal_mirror": true, "vertical_mirror": true}; all["diagonals"] = {"diagonal_xy_mirror": true, "diagonal_x_minus_y_mirror": true}
	all["mirror_and_diagonal"] = {"horizontal_mirror": true, "diagonal_xy_mirror": true}; all["all_mirrors"] = all["both_mirrors"].merged(all["diagonals"]); all["alpha_lock"] = {"alpha_locked": true}
	all["dithering"] = {"dither": [5, Vector2i(1, 2), false]}; all["dithering_mixed"] = {"dither": [9, Vector2i(3, 0), true]}; all["hidden"] = {"hidden": true}; all["selection"] = {"select": 1}; all["odd_selection"] = {"select": 2}
	all["off_center"] = {"horizontal_mirror": true, "vertical_mirror": true, "symmetry": Vector2i(27, 40)}
	all["tiles"] = {"tiles": Tiles.MODE.BOTH}; all["tiles_x"] = {"tiles": Tiles.MODE.X_AXIS}
	all["everything"] = {"horizontal_mirror": true, "alpha_locked": true, "dither": [6, Vector2i.ZERO, true], "hidden": true, "select": 2}
	return all
func apply(m, on):
	var p = Global.current_project
	for k in m:
		match k:
			"dither": Tools.dithering.level = m[k][0] if on else 16; Tools.dithering.offset = m[k][1] if on else Vector2i.ZERO; Tools.dithering.is_mixing_colors = m[k][2] and on
			"hidden": Tools.hidden_area_lock.enabled = on
			"symmetry": p.x_symmetry_point = m[k].x if on else SIZE.x - 1; p.y_symmetry_point = m[k].y if on else SIZE.y - 1
			"tiles": p.tiles.mode = m[k] if on else Tiles.MODE.NONE
			"moved": p.selection_map.crop(SIZE.x + (9 if on else 0), SIZE.y + (7 if on else 0)); p.selection_offset = Vector2i(-9, -7) if on else Vector2i.ZERO; p.selection_map.clear(); if on: p.selection_map.select_rect(Rect2i(2, 1, 25, 21)); p.selection_map.select_rect(Rect2i(20, 15, 28, 9)) 
			"select":
				p.selection_map.clear()
				if on: p.selection_map.select_rect(Rect2i(4, 3, 25, 22)); if m[k] == 2: p.selection_map.select_rect(Rect2i(10, 8, 6, 9), false); p.selection_map.select_rect(Rect2i(30, 20, 9, 12)); p.selection_map.select_pixel(Vector2i(1, 1))
				p.selection_map_changed()
			_: Tools.set(k, m[k] and on)
func with(n, m, act, kind = "rgb"): await reset(kind); apply(m, true); await draw(n, act, kind); apply(m, false)
func image_brush(image): var b = Brushes.Brush.new(); b.type = Brushes.CUSTOM; b.image = image; node._brush = b; node.update_brush()
func box(n = ""): # the four clicks that make a box, or only the preview from before the last one
	Tools.active_multi_state_tools += 1; node._drawing = true; node._origin = Vector2i(8, 16); node._control_pts.assign([Vector2i(16, 20), Vector2i(17, 20), Vector2i(27, 15)]); node._current_state = 3; node._last_pixel = Vector2i(27, 8); Global.canvas.current_pixel = Vector2(27, 8)
	if n: Global.canvas.previews.draw.connect(preview.bind(n), CONNECT_ONE_SHOT); Global.canvas.previews.queue_redraw(); await w(2); node.cancel_tool(); node._clear(); return
	node._control_pts.append(Vector2i(27, 8)); node._current_state = 4; node._draw_shape()
func every_size(): # filled shapes with a brush are the same as the brush at every pixel of the shape
	var area = Rect2i(-20, -20, 80, 80)
	for tool in ["RectangleTool", "EllipseTool", "PolygonTool"]:
		for b in [[0, 1], [0, 2], [1, 3], [1, 7], [2, 3], [2, 8]]:
			await use(tool, {"brush_type": b[0], "brush_size": b[1], "fill_inside": true, "radius": 3}); var painter = node._painter; var same = true; var s = 5
			for x in range(1, 22): for y in range(1, 16 if tool != "PolygonTool" else 4):
				var pixels: Array[Vector2i] = []; var got
				if tool == "PolygonTool":
					var pts: Array[Vector2i] = []; for i in 3 + s % 4: s = (s * 1103515245 + 12345) & 0x7fffffff; pts.append(Vector2i((s >> 8) % 30, (s >> 16) % 24))
					var outline = node._get_outline(pts, true); var filling = node._get_filling(pts); pixels = node._get_filled(outline, filling); got = painter.create_shape_mask(outline, filling, area)
				else: got = node._get_shape_mask(Rect2i(4, 3, x, y), area); pixels = node._get_shape_points_filled(Vector2i(4, 3), Vector2i(x, y))
				var wanted = DrawMask.new(area); wanted.add_brush(painter.get_brush(), pixels); var whole = DrawMask.new(area); whole.add_mask(got); same = same and whole.image.get_data() == wanted.image.get_data()
			ok("every size of %s with %s" % [tool, b], same)
func is_inside(q, points): # Geometry2D.is_point_in_polygon is wrong for a few pixels if the line that it tests meets a corner
	var odd = false
	for i in points.size():
		var a = points[i - 1]; var b = points[i]; var c = (b.x - a.x) * (q.y - a.y) - (b.y - a.y) * (q.x - a.x)
		if c == 0 and q.x >= mini(a.x, b.x) and q.x <= maxi(a.x, b.x) and q.y >= mini(a.y, b.y) and q.y <= maxi(a.y, b.y): return true
		if (a.y > q.y) != (b.y > q.y) and (c > 0) == (b.y > a.y): odd = not odd
	return odd
func every_polygon(): # the filling of random polygons is the same as testing every pixel
	var s = 9; var same = true
	for n in 200:
		var pts: Array[Vector2i] = []; for i in 1 + n % 9: s = (s * 1103515245 + 12345) & 0x7fffffff; pts.append(Vector2i((s >> 8) % 36 - 4, (s >> 16) % 30 - 4))
		var area = Rect2i(-2, -1, 31, 24) if n % 3 else Rect2i(-6, -6, 44, 40); var got = DrawMask.new(area); var wanted = DrawMask.new(area)
		for r in DrawingAlgos.get_polygon_filling(pts, area): got.add_rect(r)
		for x in range(area.position.x, area.end.x): for y in range(area.position.y, area.end.y): if pts.size() > 2 and is_inside(Vector2i(x, y), pts): wanted.add_rect(Rect2i(x, y, 1, 1))
		if got.image.get_data() != wanted.image.get_data(): same = false; print("DBG polygon ", pts)
	ok("filling of random polygons", same)
func _ready():
	await start(); var t0 = Time.get_ticks_msec()
	if FileAccess.file_exists(FILE): for line in FileAccess.get_file_as_string(FILE).split("\n", false): known[line.strip_edges().get_slice(" ", 0)] = line.strip_edges().get_slice(" ", 1)
	base = noise([Color(0, 0, 0, 0), Color(0, 0, 0, 0), RED, Color(.3, .6, .8, .5), Color.WHITE, Color(.1, .8, .3), Color(.5, .5, 0, .2), Color.BLACK])
	for kind in ["rgb", "indexed", "frames"]: projects[kind] = await fresh(SIZE, kind == "indexed")
	var colors = [Color(0, 0, 0, 0)]; for i in 7: colors.append(Palettes.current_palette.get_color(i * 3 + 1))
	indexed_base = noise(colors)
	# a layer above, which hides a part
	await to("rgb"); var above = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8); above.fill_rect(Rect2i(12, 6, 14, 12), Color.BLUE); above.fill_rect(Rect2i(3, 20, 5, 9), Color(0, 0, 1, .3))
	Global.animation_timeline.add_layer(PixelLayer.new(projects.rgb), projects.rgb); await w(3); paint(above); Global.current_project.selected_cels = [[0, 0]]; Global.current_project.change_cel(-1, 0); await w(3)
	await to("frames"); Global.animation_timeline.add_frame(); await w(3); projects.frames.selected_cels = [[0, 0], [1, 0]]
	var brushes = [[0, 5], [1, 6]]; var all = mods(); var few = ["plain", "both_mirrors", "everything"]
	# plain strokes of every size
	for type in 3: for size in [1, 2, 3, 4, 5, 8, 11, 30, 70]: await use("Pencil", {"brush_type": type, "brush_size": size}); await draw("pen_%s_%s" % [type, size], pen())
	for b in brushes:
		var id = "_%s_%s" % b; var c = {"brush_type": b[0], "brush_size": b[1]}
		var some = all if b[0] == 1 else few + ["tiles", "diagonals"]
		await use("Pencil", c); for m in some: await with("pen_%s%s" % [m, id], all[m], pen())
		await use("Pencil", c, SEMI, Color(.9, .9, .1, .3)); for m in some: await with("semi_%s%s" % [m, id], all[m], pen())
		await use("Eraser", c); for m in some: await with("erase_%s%s" % [m, id], all[m], pen())
		await use("Eraser", c.merged({"strength": .4})); for m in some: await with("erase_part_%s%s" % [m, id], all[m], pen())
		await use("Shading", c.merged({"shading_mode": 0, "mode": 0, "amount": 30})); for m in some: await with("shading_%s%s" % [m, id], all[m], pen())
		await use("Pencil", c, RED, SEMI); await with("other_color_semi" + id, all["dithering_mixed"], pen())
		await use("Pencil", c.merged({"overwrite": true}), SEMI); await draw("overwrite" + id, pen()); await with("overwrite_all" + id, all["everything"], pen())
		await use("Pencil", c, Color(1, 1, 1, 0)); await draw("invisible_nothing" + id, pen())
		await use("Pencil", c.merged({"spacing_mode": true, "spacing": Vector2i(3, 2)})); await draw("spacing" + id, pen()); await draw("one_move" + id, pen([Vector2i(5, 5), Vector2i(38, 27)]))
		await use("Pencil", c.merged({"fill_inside": true})); await draw("inside" + id, pen()); await use("Pencil", c.merged({"fill_inside": true}), SEMI); await draw("inside_semi" + id, pen())
		for color in [RED, SEMI]:
			var k = "" if color == RED else "_semi"; var fr = func(): return Image.create_from_data(14, 9, false, Image.FORMAT_RGBA8, base.get_region(Rect2i(3, 3, 14, 9)).get_data())
			await use("Pencil", c, color); await draw("small_cel" + k + id, pen(), "rgb", fr.call(), Vector2i(9, 7)); await draw("empty_cel" + k + id, pen(), "rgb", Image.create(1, 1, false, Image.FORMAT_RGBA8))
			for a in ["dynamics_size", "dynamics_alpha"]: Tools.set(a, Tools.Dynamics.PRESSURE); await use("Pencil", c, color); await draw(a + k + id, pen(PATH, [.3, .9, .1, 1.0, .6])); await with(a + "_mirror" + k + id, all["both_mirrors"], pen(PATH, [.9, .2, .5])); Tools.set(a, Tools.Dynamics.NONE); Tools.pen_pressure = 1.0
			for kind in ["indexed", "frames"]: await use("Pencil", c, color); await draw(kind + k + id, pen(), kind); await with(kind + "_mirror" + k + id, all["both_mirrors"], pen(), kind); await with(kind + "_selection" + k + id, all["odd_selection"], pen(), kind)
		await use("Eraser", c); await draw("erase_indexed" + id, pen(), "indexed"); await use("Eraser", c.merged({"strength": .4})); await draw("erase_part_indexed" + id, pen(), "indexed")
		Tools.dynamics_alpha = Tools.Dynamics.PRESSURE; await use("Eraser", c); await draw("erase_pressure" + id, pen(PATH, [.3, .9, .1])); Tools.dynamics_alpha = Tools.Dynamics.NONE; Tools.pen_pressure = 1.0
		EraseColorMenu.erase_color = EraseColorMenu.EraseColor.SECONDARY; for s in [1.0, .4]: for o in [RED, SEMI]: await use("Eraser", c.merged({"strength": s}), RED, o); await draw("erase_to_%s_%s%s" % [s, o.a, id], pen())
		EraseColorMenu.erase_color = EraseColorMenu.EraseColor.TRANSPARENT
		for e in range(1, PenEffectOp.Effect.size()): await use("Pencil", c.merged({"effect": e, "effect_percentage": 30, "effect_index_amount": 2, "effect_rgb_amount": 40}), SEMI, Color.WHITE); await draw("effect_%s%s" % [e, id], pen()); await draw("effect_indexed_%s%s" % [e, id], pen(), "indexed")
		for s in [1, 2]: await use("Shading", c.merged({"shading_mode": s, "mode": 1})); await draw("shading_%s%s" % [s, id] + ("_nothing" if s == 2 else ""), pen())
		Input.action_press("draw_create_line"); await use("Pencil", c, SEMI); await draw("snapped_line" + id, pen([Vector2i(3, 4), Vector2i(20, 14), Vector2i(35, 20)])); Input.action_release("draw_create_line"); Tools.pixel_perfect = false
	Tools.pixel_perfect = true; await use("Pencil"); await draw("pixel_perfect", pen()); await with("pixel_perfect_mirror", all["both_mirrors"], pen()); Tools.pixel_perfect = false
	# images as brushes
	var stamp = base.get_region(Rect2i(5, 5, 7, 6))
	for m in all: await use("Pencil"); node.set_stamp(stamp); await with("stamp_" + m, all[m], pen()); node.clear_stamp(); last = null
	for kind in ["indexed", "frames"]: await use("Pencil"); node.set_stamp(stamp); await draw("stamp_" + kind, pen(), kind); node.clear_stamp(); last = null
	await use("Pencil", {"overwrite": true}); node.set_stamp(stamp); await draw("stamp_overwrite", pen()); node.clear_stamp(); last = null
	if Global.brushes_popup.get_brush(3, 0).type == 3:
		for m in ["plain", "everything", "odd_selection"]: for t in ["Eraser", "Shading", "Pencil"]: for i in [0, 60]: await use(t, {"brush_type": 3, "brush_interpolate": i}); await with("file_%s_%s_%s" % [t, m, i], all[m], pen())
		await use("Eraser", {"brush_type": 3, "strength": .4}); await draw("file_erase_part", pen())
	# shapes
	for tool in ["RectangleTool", "EllipseTool", "LineTool"]:
		for b in [[0, 1], [1, 5], [2, 6]]:
			var id = "_%s_%s" % b; var c = {"brush_type": b[0], "brush_size": b[1]}
			for fill in ([false, true] if tool != "LineTool" else [false]):
				var f = c.merged({"fill_inside": fill}); var n = tool.left(4) + ("_full_" if fill else "_")
				var some = all if b == [2, 6] else few
				await use(tool, f); for m in some: await with(n + m + id, all[m], shape(Vector2i(5, 4), Vector2i(27, 23)))
				await use(tool, f, SEMI, RED); for m in some: await with(n + "semi_" + m + id, all[m], shape(Vector2i(30, 25), Vector2i(12, -6)))
				await use(tool, f)
				for ends in [[Vector2i(5, 4), Vector2i(27, 23)], [Vector2i(5, 4), Vector2i(26, 20)], [Vector2i(33, 28), Vector2i(-5, 2)], [Vector2i(9, 9), Vector2i(9, 9)], [Vector2i(9, 9), Vector2i(10, 15)], [Vector2i(3, 9), Vector2i(30, 10)], [Vector2i(60, 60), Vector2i(70, 80)]]:
					var out = ends[0].x == 60; await draw(n + "%s_%s" % ends .map(func(p): return "%d.%d" % [p.x, p.y]) + id + ("_nothing" if out else ""), shape(ends[0], ends[1]))
					for m in ["plain", "both_mirrors"]: apply(all[m], true); node.draw_start(ends[0]); node.draw_move(ends[1]); preview("preview_" + n + m + "%s_%s" % ends.map(func(p): return "%d.%d" % [p.x, p.y]) + id); node.cancel_tool(); apply(all[m], false)
				await draw(n + "indexed" + id, shape(Vector2i(5, 4), Vector2i(27, 23)), "indexed"); await draw(n + "frames" + id, shape(Vector2i(5, 4), Vector2i(27, 23)), "frames"); await draw(n + "small_cel" + id, shape(Vector2i(5, 4), Vector2i(27, 23)), "rgb", stamp, Vector2i(9, 7))
				if tool == "RectangleTool": for r in [3, 50]: await use(tool, f.merged({"radius": r})); await draw(n + "round_%s" % r + id, shape(Vector2i(5, 4), Vector2i(27, 23)))
	for b in [[0, 1], [0, 4]]:
		var id = "_%s_%s" % b
		for fill in [false, true]:
			var c = {"brush_type": b[0], "brush_size": b[1], "fill_inside": fill}; var n = "_full" if fill else ""; var pts = [Vector2i(5, 5), Vector2i(30, 8), Vector2i(12, 28), Vector2i(8, 2), Vector2i(35, 25)]
			for color in [RED, SEMI]:
				var k = "" if color == RED else "_semi"
				if b[1] > 1: await use("CurveTool", c.merged({"brush_type": 1}, true), color); await draw("curve_circle" + n + k + id, func(): node._drawing = true; Tools.active_multi_state_tools += 1; Global.canvas.current_pixel = Vector2(20, 20); node._curve.add_point(Vector2(5.5, 5.5), Vector2.ZERO, Vector2(20, 0)); node._curve.add_point(Vector2(30.5, 24.5), Vector2(-5, -20), Vector2(3, 9)); node._draw_shape())
				for m in ["plain", "both_mirrors", "everything", "tiles"]:
					await use("PolygonTool", c, color); await with("polygon" + n + k + "_" + m + id, all[m], func(): node.draw_start(pts[0]); node._points.assign(pts); node._finish())
					await use("CurveTool", c, color); await with("curve" + n + k + "_" + m + id, all[m], func(): node._drawing = true; Tools.active_multi_state_tools += 1; Global.canvas.current_pixel = Vector2(20, 20); node._curve.add_point(Vector2(5.5, 5.5), Vector2.ZERO, Vector2(20, 0)); node._curve.add_point(Vector2(30.5, 24.5), Vector2(-5, -20), Vector2(3, 9)); preview("preview_curve" + k + n + "_" + m + id); node._draw_shape())
				await use("SplineTool", c, color); await draw("spline" + n + k + id, func(): Global.canvas.current_pixel = Vector2(20, 20); node._drawing = true; Tools.active_multi_state_tools += 1; pts.all(func(p): node._curve.add_point(Vector2(p) + Vector2(.5, .5)); return true); node._draw_shape())
	Tools.pixel_perfect = true
	for tool in ["RectangleTool", "EllipseTool", "LineTool"]: for fill in [false, true]: await use(tool, {"fill_inside": fill, "radius": 4}); await draw("perfect_%s_%s" % [tool.left(4), fill], shape(Vector2i(5, 4), Vector2i(27, 23)))
	for r in [2, 9, 30]: for fill in [false, true]: await use("RectangleTool", {"fill_inside": fill, "radius": r}); await reset(); for i in range(1, 25): shape(Vector2i(i, 2), Vector2i(i * 2, 2 + i)).call(); if i == 24: check("perfect_round_%s_%s" % [r, fill], digest(seen()))
	Tools.pixel_perfect = false
	# larger stamps, selections that begin outside of the canvas, blurring, and boxes
	all["moved_selection"] = {"moved": true}; all["mirror_selection"] = {"horizontal_mirror": true, "vertical_mirror": true, "select": 2}; var many = ["plain", "everything", "moved_selection", "mirror_selection", "tiles"]; var big = base.get_region(Rect2i(3, 2, 15, 13))
	for m in many: for t in [["Pencil", 0, 1.0], ["Pencil", 3, 1.0], ["Eraser", 0, 1.0], ["Eraser", 0, .4], ["Shading", 0, .3]]:
		await use(t[0], {"strength": t[2], "effect": t[1], "effect_percentage": 30, "effect_rgb_amount": 40, "shading_mode": 0, "mode": 0, "amount": 30}, SEMI); image_brush(big if t[0] != "Eraser" else stamp); await with("image_%s_%s_%s_%s" % [t[0], t[1], t[2], m], all[m], pen()); last = null; node._brush = Brushes.get_default_brush()
	for t in ["Eraser", "Shading", "Pencil"]: await use(t, {"strength": .4, "effect": 2, "shading_mode": 0, "mode": 0, "amount": 30}); image_brush(big); await draw("image_indexed_" + t, pen(), "indexed"); await use(t, {"strength": 1.0}); image_brush(big); await draw("image_frames_" + t, pen(), "frames"); last = null; node._brush = Brushes.get_default_brush()
	for m in ["moved_selection", "mirror_selection"]:
		for b in brushes: await use("Pencil", {"brush_type": b[0], "brush_size": b[1]}, SEMI); await with("pen_%s_%s" % [m, b[1]], all[m], pen())
	for m in many:
		for b in [[0, 1], [0, 4], [1, 5]]: await use("Pencil", {"brush_type": b[0], "brush_size": b[1], "fill_inside": true}); await with("inside_%s_%s_%s" % [m, b[0], b[1]], all[m], pen()); await use("Pencil", {"brush_type": b[0], "brush_size": b[1], "fill_inside": true}, SEMI); await with("inside_semi_%s_%s_%s" % [m, b[0], b[1]], all[m], pen())
		for a in [.6, 2.0]: await use("Blur", {"brush_type": 1, "brush_size": 6, "blur_amount": a}); await with("blur_%s_%s" % [m, a], all[m], pen())
		for f in [] if m.contains("diagonal") else [[false, 1, 0], [false, 3, 0], [true, 1, 0], [true, 3, 1], [true, 2, 2]]: 
			if not f[0] and (all[m].has("horizontal_mirror") or all[m].has("vertical_mirror")): continue
			await use("IsometricBoxTool", {"fill_inside": f[0], "thickness": f[1], "blend_edge_mode": f[2]}); await with("box_%s_%s_%s" % [f[0], f[1], m], all[m], func(): box())
	for m in ["plain", "both_mirrors", "off_center"]: await use("IsometricBoxTool", {"thickness": 1}); apply(all[m], true); await box("box_preview_" + m); apply(all[m], false)
	await use("Pencil", {"fill_inside": true, "spacing_mode": true, "spacing": Vector2i(3, 2), "brush_size": 2}); await draw("inside_spacing", pen())
	for k in ["indexed", "frames"]: await use("Blur", {"brush_size": 6}); await draw("blur_" + k, pen(), k); await use("Pencil", {"fill_inside": true, "brush_size": 3}); await draw("inside_" + k, pen(), k)
	await use("Blur", {"brush_size": 6}); await draw("blur_small_cel", pen(), "rgb", stamp, Vector2i(9, 7))
	# the points of the shapes, in all sizes
	for f in ["get_ellipse_points", "get_ellipse_points_filled"]:
		var all_points = []
		for x in range(1, 45): for y in range(1, 36): all_points.append(DrawingAlgos.call(f, Vector2i(3, -2), Vector2i(x, y)))
		check("points_" + f, digest(var_to_bytes(all_points)))
	for r in [0, 1, 2, 5, 30]:
		var all_points = []
		for x in range(1, 30): for y in range(1, 24): for points in [DrawingAlgos.get_rounded_rect_points_filled(Vector2i(3, -2), Vector2i(x, y), r), DrawingAlgos.get_rounded_rect_points(Vector2i(3, -2), Vector2i(x, y), r, 1), DrawingAlgos.get_rounded_rect_points(Vector2i(3, -2), Vector2i(x, y), r, 2)]: points.sort(); all_points.append(points)
		check("points_rect_%s" % r, digest(var_to_bytes(all_points)))
	if ResourceLoader.exists("res://src/Classes/DrawMask.gd"): await every_size(); every_polygon()
	if known.keys().any(func(n): return not names.has(n)): ok("all pictures of the file are drawn", false)
	ok("%s pictures are the same" % names.size(), bad == 0); print("LABEL time ", Time.get_ticks_msec() - t0); done()
