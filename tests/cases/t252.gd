# the straight line mode with the isometric box: all sides have even steps, and the preview, the drawing and the filling fit together
const SIZE = Vector2i(96, 96); const ALL = Rect2i(Vector2i.ZERO, SIZE); const MIRRORS = ["horizontal_mirror", "vertical_mirror", "diagonal_xy_mirror", "diagonal_x_minus_y_mirror"]; const KEY = "shape_perfect"
const OFF_HASH = 1354836357 # of the boxes that were drawn before the tool had this mode
var node; var project; var sizes = []; var rng = RandomNumberGenerator.new()
func setup(config = {}): var c = {"fill_inside": false, "thickness": 1, "blend_edge_mode": 0, "color_from_other_tool": false, "left_shade_value": .5, "right_shade_value": .5, "left_shade_option": 1, "right_shade_option": 0}; c.merge(config, true); node.set_config(c); node.update_config(); Tools.assign_color(Color.RED, 1)
func in_draw(f): # the preview can only be drawn while the canvas draws
	project.undo_redo.clear_history(); Global.canvas.previews.draw.connect(f, CONNECT_ONE_SHOT); Global.canvas.previews.queue_redraw(); await w(2)
func show_preview():
	node.draw_preview(); var d = Global.canvas.measurements.draw
	for c in d.get_connections(): if c.callable.get_method() == &"_preview_updater": d.disconnect(c.callable)
func pixels(): var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8); var c = cel(); im.blit_rect(c.image, Rect2i(Vector2i.ZERO, c.image.get_size()), c.offset); return im
func set_of(im):
	var all = {}
	for y in SIZE.y: for x in SIZE.x: if im.get_pixel(x, y).a > 0: all[Vector2i(x, y)] = true
	return all
func shown():
	var s = Global.canvas.previews_sprite; var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_LA8)
	if s.texture: var t = s.texture.get_image(); im.blit_rect(t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i(s.position))
	return set_of(im)
func clear(): paint(Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8)) # filling the image directly makes each step slower
func move(p): node.cursor_move(p); Global.canvas.current_pixel = Vector2(p); show_preview()
func click(p): node.draw_start(p); node.draw_end(p)
func is_even(v): var s = v.abs() + Vector2i.ONE; return maxi(s.x, s.y) % mini(s.x, s.y) == 0
func line(a, b, even): return EvenLine.get_points(a, b) if even else Geometry2D.bresenham_line(a, b)
func thick(all, list, size):
	for q in list: for y in size: for x in size: var r = q + Vector2i(x, y) - Vector2i.ONE * (size >> 1); if ALL.has_point(r): all[r] = true
func outline(o, c, size): # what has to be drawn for even sides
	var all = {}; var up = Vector2i(0, c[3].y - c[2].y); var sides = [[o, c[0]], [c[0], c[1]], [c[1], c[2]]]
	for i in 3:
		var list = line(sides[i][0], sides[i][1], true); thick(all, list.map(func(q): return q + up), size)
		var across = Vector2i.UP + up + (c[2] - c[0] if i == 0 else (c[2] - c[1]) - (c[0] - o) if i == 1 else o - c[1]); thick(all, list.map(func(q): return q + across), size)
		if i != 1: thick(all, list, size)
		else: for q in list: thick(all, Geometry2D.bresenham_line(q, q + up), size)
	for q in [o, c[2]]: thick(all, Geometry2D.bresenham_line(q, q + up), size)
	return all
func areas(walls): # the areas inside of the lines
	var seen = {}; var found = []; var box = ALL.grow(1)
	for y in range(-1, SIZE.y + 1): for x in range(-1, SIZE.x + 1):
		var first = Vector2i(x, y)
		if seen.has(first) or walls.has(first): continue
		var area = [first]; seen[first] = true; var i = 0
		while i < area.size():
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]: var q = area[i] + d; if box.has_point(q) and not seen.has(q) and not walls.has(q): seen[q] = true; area.append(q)
			i += 1
		if first != Vector2i(-1, -1): found.append(area)
	return found
func same(a, b): return a.size() == b.size() and a.keys().all(func(q): return b.has(q))
func nearest(from, to): # the distance of the nearest allowed end
	if sizes.is_empty(): for a in range(1, 64): for b in range(1, 64): if maxi(a, b) % mini(a, b) == 0: sizes.append(Vector2i(a - 1, b - 1)); if b > 1: sizes.append(Vector2i(a - 1, 1 - b))
	var best = INF; var wanted = to - from
	for s in sizes: var d = Vector2(s - wanted).length(); if d < best and node._is_end_allowed(from + s): best = d
	return best
func spot(from, r): return from + Vector2i(rng.randi_range(-2, r), rng.randi_range(-r, r))
func walk(toggles): # a box with the clicks at random places; what is wrong with it
	clear(); var start_at = Vector2i(rng.randi_range(4, 20), rng.randi_range(45, 70)); var even = []; click(start_at); var at = start_at; var bad = []
	for i in 4:
		if toggles: Tools.straight_line_mode = rng.randi() % 2 == 0
		for n in 3: at = spot(node._control_pts[-1] if node._control_pts else start_at, [24, 6, 24, 20][i]); move(at)
		if rng.randi() % 3 == 0 and i == 1: at = node._control_pts[-1]; move(at)
		var seen_end = node._last_pixel; var target = node._target; var from = node._control_pts[-1] if node._control_pts else node._origin
		if i < 3 and Tools.straight_line_mode:
			if not is_even(seen_end - from) or not node._is_end_allowed(seen_end): bad.append("side %s %s" % [i, seen_end - from])
			if absf(nearest(from, target) - Vector2(seen_end - target).length()) > .001: bad.append("not the nearest %s %s %s" % [i, target - from, seen_end - from])
		even.append(Tools.straight_line_mode); var preview = shown(); node.draw_start(at); if node._control_pts[i] != seen_end and Tools.straight_line_mode: bad.append("click %s" % i)
		if i < 3: node.draw_end(at); continue
		var o = node._origin; var c = node._control_pts.duplicate(); node.draw_end(at); var got = set_of(pixels())
		if not same(got, preview) and (even[3] or not toggles): bad.append("preview")
		if not toggles and not same(got, outline(o, c, node._thickness)): bad.append("outline %s %s" % [o, c])
	return bad
func off_boxes(): # the same boxes as before, with every option and the key
	rng.seed = 7; var hashes = []; var all = {}
	for fill in [false, true]: for size in [1, 2, 3]: for blend in 4:
		setup({"fill_inside": fill, "thickness": size, "blend_edge_mode": blend})
		for key in [false, true]:
			clear(); var at = Vector2i(rng.randi_range(4, 20), rng.randi_range(45, 70)); click(at); if key: Input.action_press(KEY)
			for i in 4: for n in 2: at = at + Vector2i(rng.randi_range(1, 14), rng.randi_range(-9, 4)); node.cursor_move(at); show_preview(); hashes.append(hash(shown().keys())); if n: click(at)
			Input.action_release(KEY); hashes.append(hash(pixels().get_data()))
	return hash(hashes)
func _ready():
	await start(); project = await fresh(SIZE); Tools.assign_tool("IsometricBoxTool", 1); await w(2); node = Tools.get_tool(1).tool_node; Tools.straight_line_mode = false
	await in_draw(func(): var h = off_boxes(); ok("nothing changes while it is off", h == OFF_HASH))
	if not "_even_sides" in node: done(); return
	rng.seed = 11
	for toggles in [false, true]: for size in [1, 2, 3]: await in_draw(on_boxes.bind(toggles, size))
	await in_draw(angle_key); rng.seed = 5
	for blend in 4: for size in [1, 2, 3]: await in_draw(filled.bind(blend, size))
	await in_draw(special); await undo_and_tiles(); Tools.straight_line_mode = false; done()
func on_boxes(toggles, size):
	setup({"thickness": size}); var bad = []
	for n in 25: Tools.straight_line_mode = true; bad.append_array(walk(toggles))
	ok("random boxes, %s px%s %s" % [size, ", switched between the clicks" if toggles else "", bad.slice(0, 3)], bad.is_empty())
func angle_key():
	setup({}); Tools.straight_line_mode = true; Input.action_press(KEY); var wrong = []
	for n in 60:
		var o = Vector2i(20, 50); click(o)
		for i in 3:
			var from = node._control_pts[-1] if node._control_pts else o; var at = spot(from, 24); move(at); var v = (node._last_pixel - from).abs() + Vector2i.ONE; var run = maxi(v.x, v.y) / mini(v.x, v.y)
			if not is_even(v - Vector2i.ONE) or mini(v.x, v.y) > 1 and run > 2 or not node._is_end_allowed(node._last_pixel): wrong.append([i, at - from, v])
			var e = node._last_pixel; click(at); if node._control_pts[-1] != e: wrong.append("click")
		node._clear()
	Input.action_release(KEY); ok("angle key %s" % [wrong.slice(0, 3)], wrong.is_empty())
func draw(points): clear(); for q in points: node.cursor_move(q); click(q)
func filled(blend, size):
	Tools.straight_line_mode = true
	setup({"fill_inside": true, "thickness": size, "blend_edge_mode": blend, "left_shade_value": .3, "right_shade_value": .6}); var bad = []
	for n in 8:
		var o = Vector2i(rng.randi_range(4, 12), rng.randi_range(55, 65)); clear(); click(o); var at = o; var c
		for i in 4:
			at = (node._control_pts[-1] if i else o) + [Vector2i(rng.randi_range(5, 26), rng.randi_range(0, 20)), Vector2i(0, 0) if n % 2 else Vector2i(rng.randi_range(1, 7), rng.randi_range(-3, 0)), Vector2i(rng.randi_range(5, 26), rng.randi_range(-20, 0)), Vector2i(0, -rng.randi_range(4, 18))][i]
			node.cursor_move(at); node.draw_start(at); c = node._control_pts.duplicate(); node.draw_end(at)
		var im = pixels(); var walls = outline(o, c, size); var wanted = walls.duplicate()
		for a in areas(walls):
			var colors = {}
			for q in a: wanted[q] = true; colors[im.get_pixelv(q)] = true
			if colors.size() != 1: bad.append("colors %s %s" % [o, c])
		if not same(set_of(im), wanted): bad.append("holes %s %s" % [o, c])
	ok("filled, edges %s, %s px %s" % [blend, size, bad.slice(0, 2)], bad.is_empty())
func special():
	Tools.straight_line_mode = true; setup({}); var o = Vector2i(20, 50)
	# clicking twice at the same place leaves out the middle side, even if the corner is beside the mouse
	click(o); move(o + Vector2i(17, 6)); click(o + Vector2i(17, 6)); var corner = node._control_pts[0]; ok("the corner is beside the mouse %s" % (corner - o), corner != o + Vector2i(17, 6)); move(o + Vector2i(17, 6)); ok("no middle side", node._last_pixel == corner); click(o + Vector2i(17, 6)); ok("no middle side after the click", node._control_pts == [corner, corner])
	# going back with the key and with the other button
	move(corner + Vector2i(13, -5)); var key = InputEventAction.new(); key.action = "change_tool_mode"; key.pressed = true; node._input(key); show_preview()
	ok("back with the key", node._control_pts == [corner] and node._even_sides.size() == 1 and is_even(node._last_pixel - corner) and node._is_end_allowed(node._last_pixel))
	node._input(key); show_preview(); ok("back to the first side", node._control_pts.is_empty() and is_even(node._last_pixel - o)); click(o + Vector2i(19, 9)); node.draw_start(o + Vector2i(19, 9)); node.cancel_tool(); ok("canceled click", node._control_pts == [o + Vector2i(19, 9)] and node._even_sides.size() == 1)
	# switching the mode or holding the key updates the preview without moving the mouse
	node._clear(); click(o); var at = o + Vector2i(17, 6); move(at); var even_end = node._last_pixel; Tools.straight_line_mode = false; show_preview(); ok("switched off", node._last_pixel == at and same(shown(), to_set(line(o, at, false))))
	Tools.straight_line_mode = true; show_preview(); ok("switched on", node._last_pixel == even_end and same(shown(), to_set(line(o, even_end, true)))); Input.action_press(KEY); show_preview(); var v = node._last_pixel - o + Vector2i.ONE; ok("key %s" % v, v.x == v.y * 2); var seen = node._last_pixel; click(at); ok("click with the key", node._control_pts == [seen]); Input.action_release(KEY)
	# moving the whole box keeps its sides
	node._clear(); click(o); click(o + Vector2i(19, 9)); move(o + Vector2i(24, 7)); var rel = [node._control_pts[0] - node._origin, node._last_pixel - node._origin]; Input.action_press("shape_displace"); for i in 5: move(o + Vector2i(24 + i, 7 - i))
	Input.action_release("shape_displace"); ok("moved", node._origin == o + Vector2i(4, -4) and rel == [node._control_pts[0] - node._origin, node._last_pixel - node._origin]); node._clear()
	# mirrors
	var box = [Vector2i(10, 24), Vector2i(23, 30), Vector2i(26, 29), Vector2i(40, 22), Vector2i(40, 12)]
	for fill in [false, true]:
		setup({"fill_inside": fill, "thickness": 2}); draw(box); var plain = set_of(pixels()); ok("plain", plain.size() > 50)
		for m in MIRRORS:
			Tools.set(m, true); draw(box); var got = set_of(pixels()); var wanted = plain.duplicate()
			for q in plain: for r in Tools.get_mirrored_positions(q): if ALL.has_point(r): wanted[r] = true
			ok("%s, filled %s" % [m, fill], same(got, wanted)); Tools.set(m, false)
func to_set(list): var all = {}; thick(all, list, 1); return all
func undo_and_tiles():
	Tools.straight_line_mode = true; setup({"thickness": 1}); clear(); var before = pixels().get_data(); var box = [Vector2i(10, 44), Vector2i(41, 60), Vector2i(41, 60), Vector2i(77, 41), Vector2i(77, 20)]; draw(box); var after = pixels().get_data()
	await undo(); var undone = pixels().get_data() == before; await redo(); ok("undo and redo", before != after and undone and pixels().get_data() == after)
	var ts = TileSetCustom.new(Vector2i(4, 4), "tiles"); project.tilesets.append(ts); Global.animation_timeline.add_layer(LayerTileMap.new(project, ts, "map"), project); await w(5); var im = Image.create(4, 4, false, Image.FORMAT_RGBA8); im.fill(Color.GREEN); ts.add_tile(im, null)
	TileSetPanel.placing_tiles = true; TileSetPanel.selected_tile_index = 1; Tools.assign_tool("IsometricBoxTool", 1); await w(2); node = Tools.get_tool(1).tool_node
	for fill in [false, true]:
		setup({"fill_inside": fill}); for p in box.slice(0, 4): node.cursor_move(p); click(p)
		node.cursor_move(box[4]); await in_draw(func(): node._clear() if not node._drawing else show_preview()); var preview = shown(); node.draw_start(box[4]); var wanted = {}; var lines = outline(node._origin, node._control_pts, 1); for q in lines: wanted[q / 4] = true
		node.draw_end(box[4]); var got = {}; for y in 24: for x in 24: if cel().get_cell_at(Vector2i(x, y)).index == 1: got[Vector2i(x, y) + cel().offset / 4] = true
		ok("tiles, filled %s: %s %s" % [fill, got.size(), wanted.size()], Tools.is_placing_tiles() and same(got, wanted) and same(preview, lines)); await undo()
	TileSetPanel.placing_tiles = false; await w(2)
	# the search for the nearest allowed end stays fast in a large file
	var slowest = 0.0
	for angle in [0.0, 22.5]: for to in [Vector2i(3900, -1700), Vector2i(1900, 1901), Vector2i(3001, 2)]:
		var t0 = Time.get_ticks_usec(); EvenLine.find_allowed_end(Vector2i.ZERO, to, angle, func(e): return e.x * absi(to.y) < e.y * to.x * signi(to.y) * .98 or e == Vector2i.ZERO); slowest = maxf(slowest, (Time.get_ticks_usec() - t0) / 1000.0)
	ok("search %.1f ms" % slowest, slowest < 60)
