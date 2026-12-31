# images as brushes are drawn in the diagonal mirrors, and one undo removes all sides
const MIRRORS = ["horizontal_mirror", "vertical_mirror", "diagonal_xy_mirror", "diagonal_x_minus_y_mirror"]
var node; var size: Vector2i; var project; var back = Color(.2, .4, .8)
func mirror(on): for m in MIRRORS: Tools.set(m, m in on)
func pixels(): var im = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8); var c = cel(); im.blit_rect(c.image, Rect2i(Vector2i.ZERO, c.image.get_size()), c.offset); return im
func dab(p, end = null): # one spot of the brush, or a line, on a filled cel
	var full = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8); full.fill(back); paint(full); node.draw_start(p); if end != null: node.draw_move(end)
	node.draw_end(p if end == null else end); return pixels()
func _ready():
	await start(); var all = [[MIRRORS[2]], [MIRRORS[3]], [MIRRORS[2], MIRRORS[3]], [MIRRORS[0], MIRRORS[2]], [MIRRORS[1], MIRRORS[3]], MIRRORS]
	var stamp = Image.create(7, 5, false, Image.FORMAT_RGBA8); for y in 5: for x in 7: if (x + 2 * y) % 5: stamp.set_pixel(x, y, Color(x / 6.0, y / 4.0, .5))
	for s in [Vector2i(48, 48), Vector2i(41, 32), Vector2i(30, 47)]:
		size = s; project = await fresh(size); project.x_minus_y_symmetry_point += Vector2(2, 0)
		for tool in ["Pencil", "Eraser", "Shading"]:
			if Tools.get_tool(1).tool_node.name != tool: Tools.assign_tool(tool, 1); await w(2)
			node = Tools.get_tool(1).tool_node
			for strength in ([1.0, .5] if tool == "Eraser" else [1.0]):
				node.set_config({"brush_size": 1, "strength": strength, "overwrite": false, "effect": 0, "fill_inside": false, "spacing_mode": false, "shading_mode": 0, "mode": 0, "amount": 30}); node.update_config()
				var b = Brushes.Brush.new(); b.type = Brushes.CUSTOM; b.image = stamp; node._brush = b; node.update_brush()
				for place in ["center", "edge", "selection", "alpha lock"]:
					var p = Vector2i(9, 7) if place != "edge" else Vector2i(1, 6)
					if place == "selection": project.selection_map.select_rect(Rect2i(8, 3, size.x - 12, size.y - 6)); project.selection_map_changed()
					Tools.alpha_locked = place == "alpha lock"; mirror([]); var plain = dab(p); var empty = pixels(); empty.fill(plain.get_pixel(size.x - 1, size.y - 1))
					for m in all if place != "selection" else all.slice(0, 3):
						mirror(m); var got = dab(p); var wanted = plain.duplicate(); var counts = {}; var changed = []
						for y in size.y: for x in size.x: if plain.get_pixel(x, y) != empty.get_pixel(x, y): changed.append(Vector2i(x, y)); counts[Vector2i(x, y)] = 1
						for q in changed: for r in Tools.get_mirrored_positions(q): counts[r] = counts.get(r, 0) + 1; if project.can_pixel_get_drawn(r): wanted.set_pixelv(r, plain.get_pixelv(q))
						var wrong = 0; for y in size.y: for x in size.x: if counts.get(Vector2i(x, y), 0) < 2 and got.get_pixel(x, y) != wanted.get_pixel(x, y): wrong += 1
						var n = "%s %s, %s, %s, %s" % [tool, strength, place, size, "+".join(m)]; ok("all sides: " + n, wrong == 0 and changed.size() > 5)
						project.undo_redo.undo(); var undone = pixels(); undone.convert(Image.FORMAT_RGBA8); project.undo_redo.redo(); ok("one undo: " + n, undone.get_data() == empty.get_data() and pixels().get_data() == got.get_data())
					if place == "selection": project.selection_map.clear(); project.selection_map_changed()
				Tools.alpha_locked = false; node._brush = Brushes.get_default_brush(); node.update_brush()
	# turning the brush also turns the copies
	Tools.assign_tool("Pencil", 1); await w(2); node = Tools.get_tool(1).tool_node; size = Vector2i(48, 48); project = await fresh(size); node.set_stamp(stamp); mirror([MIRRORS[3]]); var first = dab(Vector2i(20, 7)); node._on_rotate_pressed(true); var turned = dab(Vector2i(20, 7)); var flipped = turned.duplicate(); flipped.rotate_90(CLOCKWISE); flipped.flip_x()
	ok("a turned brush", first.get_data() != turned.get_data() and flipped.get_data() == turned.get_data()); node._on_rotate_pressed(false); node.clear_stamp()
	mirror([]); done()
