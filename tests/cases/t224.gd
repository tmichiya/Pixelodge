# the isometric box is drawn in all mirrors, like the pixels of the pencil, and the preview shows the same
const SIZE = Vector2i(48, 48); const RED = Color(.9, .1, .2); const MIRRORS = ["horizontal_mirror", "vertical_mirror", "diagonal_xy_mirror", "diagonal_x_minus_y_mirror"]
const BOX = [Vector2i(4, 14), Vector2i(12, 18), Vector2i(13, 18), Vector2i(21, 14), Vector2i(21, 8)]; const EDGE = [Vector2i(-4, 10), Vector2i(4, 14), Vector2i(5, 14), Vector2i(13, 10), Vector2i(13, 4)]
var node
func pixels(): var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8); var c = cel(); im.blit_rect(c.image, Rect2i(Vector2i.ZERO, c.image.get_size()), c.offset); return im
func clear(): cel().image.fill(Color(0, 0, 0, 0)); cel().update_texture()
func mirror(on): for m in MIRRORS: Tools.set(m, m in on)
func click(points): for p in points: node.draw_start(p); node.draw_end(p)
func box(points = BOX): clear(); click(points); return pixels()
func points_of(im):
	var list = []; for y in SIZE.y: for x in SIZE.x: if im.get_pixel(x, y).a > 0: list.append(Vector2i(x, y))
	return list
func pencil(list): # the same pixels, drawn with the pencil
	clear(); var pen = Tools.get_tool(2).tool_node; pen.update_mask(); pen._prepare_tool(); for p in list: pen._set_pixel(p)
	pen._reset_stroke(); return pixels()
func preview(): # what is shown before the last click
	clear(); click(BOX.slice(0, 4)); node.cursor_move(BOX[4]); Global.canvas.current_pixel = Vector2(BOX[4]); var shown = []
	Global.canvas.previews.draw.connect(func(): node.draw_preview(); var s = Global.canvas.previews_sprite; for p in points_of_preview(s): shown.append(p), CONNECT_ONE_SHOT); Global.canvas.previews.queue_redraw(); await w(2); node._clear(); return shown
func points_of_preview(s): var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_LA8); var t = s.texture.get_image(); im.blit_rect(t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i(s.position)); return points_of(im)
func _ready():
	await start(); var p = await fresh(SIZE); Tools.assign_tool("IsometricBoxTool", 1); Tools.assign_tool("Pencil", 2); await w(2); node = Tools.get_tool(1).tool_node; Tools.assign_color(RED, 1); Tools.assign_color(RED, 2)
	var pen = Tools.get_tool(2).tool_node; pen.set_config({"brush_type": 0, "brush_index": 0, "brush_size": 1, "brush_density": 100, "overwrite": false, "effect": 0, "fill_inside": false, "spacing_mode": false}); pen.update_config()
	var all = [["horizontal_mirror"], ["vertical_mirror"], ["horizontal_mirror", "vertical_mirror"], ["diagonal_xy_mirror"], ["diagonal_x_minus_y_mirror"], ["diagonal_xy_mirror", "diagonal_x_minus_y_mirror"], ["horizontal_mirror", "diagonal_xy_mirror"], MIRRORS]
	for thickness in [1, 3]:
		node.set_config({"fill_inside": false, "thickness": thickness}); node.update_config()
		for place in ["center", "edge", "selection", "off center"]:
			var points = EDGE if place == "edge" else BOX
			if place == "selection": p.selection_map.select_rect(Rect2i(8, 3, 36, 40)); p.selection_map_changed()
			if place == "off center": p.x_symmetry_point = 37; p.y_symmetry_point = 58
			mirror([]); var plain = box(points); var list = points_of(plain)
			for m in all:
				mirror(m); var n = "%s, %s px, %s" % [place, thickness, "+".join(m)]; var wanted = pencil(list); var got = box(points); ok("both sides: " + n, got.get_data() == wanted.get_data() and points_of(got).size() > list.size())
				if place == "center" and m == ["horizontal_mirror"]: var flipped = plain.duplicate(); flipped.flip_x(); flipped.blend_rect(plain, Rect2i(Vector2i.ZERO, SIZE), Vector2i.ZERO); ok("flipped: " + n, got.get_data() == flipped.get_data())
			if place == "selection": p.selection_map.clear(); p.selection_map_changed()
			p.x_symmetry_point = SIZE.x - 1; p.y_symmetry_point = SIZE.y - 1
		for m in all.slice(0, 3): mirror(m); var shown = await preview(); ok("preview: %s px, %s" % [thickness, "+".join(m)], shown == points_of(box()) and shown.size() > 0)
	# one undo removes both sides
	node.set_config({"thickness": 1}); node.update_config()
	for m in all: mirror(m); clear(); var before = pixels().get_data(); click(BOX); var after = pixels().get_data(); await undo(); var undone = pixels().get_data() == before; await redo(); ok("undo and redo: " + "+".join(m), before != after and undone and pixels().get_data() == after)
	for place in [BOX, EDGE]: for fill_thickness in [1, 3]:
		node.set_config({"fill_inside": true, "thickness": fill_thickness}); node.update_config(); mirror([]); var plain = box(place)
		for m in all.slice(0, 3):
			mirror(m); var got = box(place); var wanted = plain.duplicate()
			for q in points_of(plain): for r in Tools.get_mirrored_positions(q): if Rect2i(Vector2i.ZERO, SIZE).has_point(r): wanted.set_pixelv(r, plain.get_pixelv(q))
			ok("filled: %s, %s px, %s" % ["edge" if place == EDGE else "center", fill_thickness, "+".join(m)], got.get_data() == wanted.get_data())
	mirror([]); done()
