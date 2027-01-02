# Strokes that start where nothing can be drawn: they must not use the values of the previous stroke
const L = MOUSE_BUTTON_LEFT; const SZ = Vector2i(32, 32); const NONE = Color(0, 0, 0, 0); const R = Color.RED; const B = Color.BLUE
var pr; var n; var c
class Errors extends Logger: # counts the errors of the engine
	var n = 0
	func _log_error(_f, _file, _line, _code, _why, _editor, type, _traces): if type == ERROR_TYPE_ERROR: n += 1
var errors = Errors.new()
func step(): return pr.undo_redo.get_current_action()
func pic(): return pr.crop_image_to_project_size(cel().get_image(), cel().offset).get_data()
func use(tool): Tools.assign_tool(tool, L); await w(2); n = Tools.get_tool(L).tool_node
func make(sz = SZ): pr = await fresh(sz)
func drag(points): # like the stroke of head.gd, with more points
	n.draw_start(points[0]); await w(1)
	for q in points.slice(1): n.draw_move(q); await w(1)
	n.draw_end(points[-1]); await w(2)
func off(a, b): # the largest difference of a channel
	if a.size() != b.size(): return 999
	var m = 0
	for i in a.size(): m = maxi(m, absi(a[i] - b[i]))
	return m
func hold(action, down):
	if down: Input.action_press(action)
	else: Input.action_release(action)
func selected(): return pr.selection_map.get_data() if pr.has_selection else []
func rect(): return pr.selection_map.get_selection_rect(pr)
func two(): # a picture with two colors: blue on the left, red on the right
	var i = Image.create(32, 32, false, Image.FORMAT_RGBA8); i.fill_rect(Rect2i(0, 0, 16, 32), B); i.fill_rect(Rect2i(16, 0, 16, 32), R); return i

func gradient():
	await use("Gradient")
	for shape in [0, 1]: for area in [0, 1, 2]: for a in [Vector2i(-10, 16), Vector2i(36, 40)]:
		var name = "gradient %s area %s from %s" % [shape, area, a]; var to = Vector2i(20, 12)
		await make(SZ * 3); n._shape = shape; n._fill_area = area; await drag([a + SZ, to + SZ])
		var wanted = pr.crop_image_to_project_size(cel().get_image(), cel().offset).get_region(Rect2i(SZ, SZ)).get_data()
		await make(); var s = step(); n.draw_start(a); await w(1); ok(name + " waits", not cel().get_image().get_used_rect().has_area())
		n.draw_move(to); await w(1); ok(name + " preview", off(pic(), wanted) <= 2); n.draw_end(to); await w(2)
		ok("%s %s" % [name, off(pic(), wanted)], off(pic(), wanted) <= 2); ok(name + " step", step() == s + 1)
		await undo(); ok(name + " undo", not cel().get_image().get_used_rect().has_area())
	# outside of the selection; the area is the one where the drag enters it
	for area in [0, 1, 2]:
		await make(); paint(two()); await sel(Rect2i(8, 8, 16, 16)); var before = pic(); n._shape = 0; n._fill_area = area; var s = step()
		n.draw_start(Vector2i(2, 12)); n.draw_move(Vector2i(4, 12)); await w(1); ok("selection, area %s, not entered" % area, (pic() == before) == (area != 2))
		n.draw_move(Vector2i(28, 12)); await w(1); n.draw_end(Vector2i(28, 12)); await w(2)
		ok("selection, area %s, left" % area, at(10, 10) != B and at(15, 20) != B); ok("selection, area %s, right" % area, (at(20, 10) != R) == (area == 2))
		ok("selection, area %s, outside" % area, at(2, 12) == B and at(28, 12) == R and at(10, 2) == B); ok("one step", step() == s + 1); await undo(); ok("back", pic() == before)
	for area in [0, 1]: # never enters
		await make(); paint(two()); var before = pic(); n._fill_area = area; var s = step(); await drag([Vector2i(-9, -9), Vector2i(-4, 40), Vector2i(-2, 50)])
		ok("never entered, area %s" % area, pic() == before and step() == s and pr.can_undo and not n.is_moving)
	await make(); n._fill_area = 2; var s1 = step(); await drag([Vector2i(-9, -9)]); ok("click outside", step() == s1 and not cel().get_image().get_used_rect().has_area())
	await make(); paint(two()); var was = pic(); pr.layers[0].locked = true; var s2 = step(); await drag([Vector2i(4, 4), Vector2i(20, 20)]); ok("locked layer", pic() == was and step() == s2 and pr.can_undo)
	pr.layers[0].locked = false; n.draw_start(Vector2i(-5, 4)); n.draw_move(Vector2i(20, 20)); await w(1); ok("before cancel", pic() != was); n.cancel_tool(); await w(2); ok("cancel", pic() == was and step() == s2)
	n._fill_area = 0; n._shape = 0

func bucket():
	await use("Bucket"); n._fill_area = 0; n._fill_with = 0; Tools.assign_color(Color(0, 1, 0), L)
	var results = []; var before = errors.n
	for merged in [true, false]: for a in [Vector2i(-5, 20), Vector2i(0, 20), Vector2i(3, 20)]:
		await make(); var l2 = PixelLayer.new(pr, "top"); Global.animation_timeline.add_layer(l2, pr); await w(4); pr.selected_cels.clear(); pr.change_cel(0, 0); await w(2)
		pr.frames[0].cels[1].image.copy_from_custom(dots({}, SZ)); pr.frames[0].cels[1].image.fill_rect(Rect2i(10, 0, 2, 32), R) # a wall on the other layer
		n._fill_merged_area = merged; await drag([a, Vector2i(5, 20)]); results.append(pic()); ok("bucket %s from %s" % [merged, a], at(5, 5) == Color(0, 1, 0) and (at(20, 5) == NONE) == merged)
	ok("no errors of the bucket %s" % (errors.n - before), errors.n == before); ok("same as inside", results[0] == results[2] and results[1] == results[2] and results[3] == results[5])
	n._fill_merged_area = true; await drag([Vector2i(-5, 20), Vector2i(-2, 20)]); ok("masks are freed", n._sample_masks.is_empty()); n._fill_merged_area = false

func selections():
	for tool in ["RectSelect", "EllipseSelect", "Lasso", "PaintSelect", "MagicWand", "ColorSelect"]:
		await make(); paint(two()); await use(tool); var states = [selected()]
		await sel(Rect2i(1, 1, 2, 2)); n.draw_start(Vector2i(24, 24)); n.draw_move(Vector2i(30, 30)); n.draw_end(Vector2i(30, 30)); await w(2)
		var second = selected(); var r = rect(); pr.layers[0].locked = true; var s = step()
		var inside = Vector2i(28, 28); ok(tool + " hits its selection", pr.selection_map.is_pixel_selected(inside))
		await drag([inside, Vector2i(20, 29), Vector2i(20, 20)]); var third = selected(); ok("%s on a locked layer %s %s" % [tool, r, rect()], step() == s + 1)
		await undo(); ok(tool + " goes back once", selected() == second); await redo(); ok(tool + " redo", selected() == third)
		pr.layers[0].locked = false; await undo()
		# The arrow keys move the selection while the button is pressed
		var h = n.transformation_handles; await sel(Rect2i(2, 2, 4, 4)); var map = selected(); h.arrow_key_move = true; n.draw_start(Vector2i(20, 4)); n.draw_move(Vector2i(24, 9)); await w(1)
		h.arrow_key_move = false; n.draw_move(Vector2i(26, 12)); n.draw_end(Vector2i(26, 12)); await w(2); ok(tool + " ignores the drag", selected() == map and pr.can_undo and not n.is_moving)
		h.arrow_key_move = true; n.draw_start(Vector2i(20, 4)); n.draw_end(Vector2i(22, 6)); h.arrow_key_move = false; await w(1); ok(tool + " can undo", pr.can_undo)
		n.draw_start(Vector2i(20, 20)); n.draw_move(Vector2i(24, 22)); h.arrow_key_move = true; n.draw_end(Vector2i(24, 22)); h.arrow_key_move = false; await w(1); ok(tool + " ends", pr.can_undo and not n.is_moving and selected() == map)
		if tool in ["Lasso", "PaintSelect"]: ok(tool + " has no old points", n._draw_points.is_empty())
		await drag([Vector2i(20, 20), Vector2i(26, 20), Vector2i(26, 26)]); ok("%s afterwards %s" % [tool, rect()], rect().position.x >= 16 and selected() != map)
	# The mirrored place is outside of the canvas
	var before = errors.n
	await use("MagicWand"); Tools.horizontal_mirror = true; Tools.vertical_mirror = true
	await make(); paint(two()); pr.x_symmetry_point = 9; pr.y_symmetry_point = 9; await drag([Vector2i(20, 20)]); ok("wand, mirror outside %s" % rect(), rect() == Rect2i(16, 0, 16, 32))
	pr.x_symmetry_point = 31; pr.y_symmetry_point = 31; Global.canvas.selection.clear_selection(true); await drag([Vector2i(20, 20)]); ok("wand, mirror inside", rect() == Rect2i(0, 0, 32, 32))
	Tools.horizontal_mirror = false; Tools.vertical_mirror = false; ok("no errors %s" % (errors.n - before), errors.n == before)

func double_clicks():
	for tool in ["CurveTool", "PolygonSelect"]:
		await make(); await use(tool); var multi = Tools.active_multi_state_tools; n.get_node("DoubleClickTimer").start(5)
		var s = step(); n.draw_start(Vector2i(4, 4)); n.get_node("DoubleClickTimer").stop(); n.draw_move(Vector2i(9, 9)); await w(1); n.draw_end(Vector2i(9, 9)); await w(2)
		ok(tool + " starts nothing after a double click", Tools.active_multi_state_tools == multi and step() == s and pr.can_undo)
		if tool == "CurveTool": n._clear()
		else: n._clear(); n._move = false
	await use("CurveTool"); ok("curve", not n._drawing); n._bezier_mode = 1 if n._bezier_mode == 0 else 0
	for mode in [0, 1]:
		n._bezier_mode = mode; await drag([Vector2i(4, 4)]); await drag([Vector2i(20, 4)]); n._draw_shape(); n.get_node("DoubleClickTimer").start(5); n.draw_start(Vector2i(20, 4)); n.draw_end(Vector2i(20, 4)); n.get_node("DoubleClickTimer").stop()
		ok("curve %s is closed" % mode, not n._editing_bezier and not n._drawing)
	n._bezier_mode = 0

func others():
	await make(); paint(two()); await use("Move"); pr.layers[0].locked = true; await drag([Vector2i(3, 3), Vector2i(6, 6)]); pr.layers[0].locked = false; await drag([Vector2i(3, 3), Vector2i(4, 4)]); ok("moved", cel().offset == Vector2i.ONE)
	pr.layers[0].locked = true; n.draw_start(Vector2i(20, 20)); pr.layers[0].locked = false; n.draw_move(Vector2i(22, 22)); await w(1); ok("move starts nothing %s" % cel().offset, cel().offset == Vector2i.ONE); n.draw_end(Vector2i(22, 22)); await w(1)
	ok("move afterwards", cel().offset == Vector2i.ONE and pr.can_undo)
	await make(); var ts = TileSetCustom.new(Vector2i(8, 8), "tiles"); pr.tilesets.append(ts); Global.animation_timeline.add_layer(LayerTileMap.new(pr, ts, "map"), pr); await w(5)
	await use("TilesPropertyPainter"); await drag([Vector2i(3, 3)]); ok("no data of an old stroke", n._undo_data.is_empty())

func solid(): # on a 3D layer
	await make(Vector2i(64, 64)); var l3 = Layer3D.new(pr); Global.animation_timeline.add_layer(l3, pr); await w(5)
	var box = l3.create_node(Layer3D.ObjectType.BOX); if not box.is_inside_tree(): l3.add_new_node(box)
	await get_tree().physics_frame; await get_tree().physics_frame; await w(4); await use("Pencil"); Tools.assign_color(R, L)
	var hit = []; for y in 64: for x in 64: if not n.get_3d_node_uvs(Vector2i(x, y), l3.camera).is_empty(): hit.append(Vector2i(x, y))
	print("DBG hit ", hit.size(), " ", hit.front(), " ", hit.back()); ok("the box is in the middle", hit.has(Vector2i(32, 32)) and not hit.has(Vector2i(2, 2)))
	var left = hit.front().x; var right = hit.back().x; var top = hit.front().y; var bottom = hit.back().y
	var texture = func():
		var m = box.mesh.surface_get_material(0); return m.albedo_texture.get_image() if m and m.albedo_texture else null
	var reds = func():
		var i = texture.call(); var r = {}
		if i: for y in i.get_height(): for x in i.get_width(): if i.get_pixel(x, y).is_equal_approx(R): r[Vector2i(x, y)] = true
		return r
	var uv = func(q): var d = n.get_3d_node_uvs(q, l3.camera); return Vector2i(d[1] * 64.0)
	await drag([Vector2i(32, 32)]); ok("a dot", reds.call().size() == 1); var dot = reds.call()
	# The old stroke ends at the bottom right, the new one starts outside and enters at the top left
	await drag([Vector2i(right - 2, bottom - 2), Vector2i(right - 3, bottom - 2)]); var old = reds.call(); await undo(); ok("undo %s" % reds.call().size(), reds.call() == dot)
	var s = step(); await drag([Vector2i(2, 2), Vector2i(4, 3)]); ok("outside only", reds.call() == dot and step() == s and pr.can_undo)
	await drag([Vector2i(left - 6, top + 4), Vector2i(left + 4, top + 4)]); var got = reds.call(); var wanted = dot.duplicate()
	for x in range(left, left + 5): wanted[uv.call(Vector2i(x, top + 4))] = true
	ok("enters %s %s" % [got.size(), wanted.size()], got == wanted); ok("one step", step() == s + 1); await undo(); ok("undo of entering", reds.call() == dot)
	# Lines
	hold("draw_create_line", true); await drag([Vector2i(left + 2, top + 9), Vector2i(left + 8, top + 9)]); wanted = dot.duplicate()
	for x in range(left + 2, left + 9): wanted[uv.call(Vector2i(x, top + 9))] = true
	ok("line inside %s %s" % [reds.call().size(), wanted.size()], reds.call() == wanted); await undo(); s = step()
	await drag([Vector2i(left - 6, top + 4), Vector2i(left + 4, top + 4)]); wanted = dot.duplicate()
	for x in range(left, left + 5): wanted[uv.call(Vector2i(x, top + 4))] = true
	ok("line enters %s %s" % [reds.call().size(), wanted.size()], reds.call() == wanted); await undo(); ok("undo of the line", reds.call() == dot)
	await drag([Vector2i(1, 1), Vector2i(1, 9)]); ok("line outside", reds.call() == dot and step() == s); hold("draw_create_line", false)

func _ready():
	await start(); var t = Global.top_menu_container; c = Global.canvas; if c == null: ok("canvas", t != null)
	OS.add_logger(errors); await gradient(); await bucket(); await selections(); await double_clicks(); await others(); await solid(); OS.remove_logger(errors); done()
