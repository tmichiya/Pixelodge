# Moving a selected folder moves all of the layers inside of it
const SIZE = Vector2i(24, 20); const BOX = Rect2i(4, 4, 4, 4); const COLORS = [Color.RED, Color.GREEN, Color.BLUE, Color.YELLOW, Color.CYAN, Color.MAGENTA]
enum { OUT, PLAIN, TILES, HIDDEN, LOCKED, DEEP, INNER, FOLDER }
const MOVED = [PLAIN, TILES, HIDDEN, DEEP]; const DRAWN = [OUT, PLAIN, TILES, HIDDEN, LOCKED, DEEP]
var pr; var start_look
func choose(list, current = null):
	Global.transform_content_confirmed.emit(); pr.selected_cels = list.duplicate(true); var c = current if current else list[-1]; pr.change_cel(c[0], c[1]); await w(2)
func image(f, l): var c = pr.frames[f].cels[l]; return pr.crop_image_to_project_size(c.get_image(), c.offset)
func look(): # every pixel of every cel, on the canvas
	var d = {}
	for f in pr.frames.size(): for l in DRAWN: d[[f, l]] = image(f, l).get_data()
	return d
func shifted(f, l, by): var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8); im.blit_rect(Image.create_from_data(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8, start_look[[f, l]]), Rect2i(Vector2i.ZERO, SIZE), by); return im.get_data()
func wrong(by, frames = [0], moved = MOVED): # the cels that are not where they should be
	var now = look(); return now.keys().filter(func(k): return now[k] != shifted(k[0], k[1], by if k[0] in frames and k[1] in moved else Vector2i.ZERO))
func shown(): # the canvas shows the current images
	Global.canvas.queue_redraw(); await w(2); var f = pr.current_frame; var bad = []
	for l in DRAWN + [FOLDER]:
		var layer = pr.layers[l]; if layer is GroupLayer and not layer.is_blender() or layer.is_blended_by_ancestor(): continue
		var want = layer.blend_children(pr.frames[f], false) if layer is GroupLayer else image(f, l); want.convert(Image.FORMAT_RGBA8)
		if Global.canvas.layer_texture_array.get_layer_data(pr.ordered_layers.find(l)).get_data() != want.get_data(): bad.append(l)
	return bad
func build(blend = BaseLayer.BlendModes.PASS_THROUGH, linked = []):
	pr = Project.new([], "folders", SIZE); pr.layers.append(PixelLayer.new(pr, "out")); pr.frames.append(pr.new_empty_frame()); var ts = TileSetCustom.new(Vector2i(4, 4), "tiles"); pr.tilesets.append(ts)
	var g = GroupLayer.new(pr, "folder"); var inner = GroupLayer.new(pr, "inner"); var tiles = LayerTileMap.new(pr, ts, "tiles"); g.blend_mode = blend
	var all = [PixelLayer.new(pr, "plain"), tiles, PixelLayer.new(pr, "hidden"), PixelLayer.new(pr, "locked"), PixelLayer.new(pr, "deep"), inner, g]
	for l in all: if l != g: l.parent = inner if l.name == "deep" else g
	pr.frames.append(pr.new_empty_frame())
	for l in all: pr.layers.append(l); for f in pr.frames: f.cels.append(l.new_empty_cel())
	for f in 2:
		for l in DRAWN:
			var c = pr.frames[f].cels[l]; var im = Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8); im.fill_rect(Rect2i(BOX.position + (Vector2i(0, 0) if l == TILES else Vector2i(l, f)), BOX.size), COLORS[DRAWN.find(l)])
			if l == TILES: im.set_pixel(5, 5, Color.WHITE)
			c.blit_image_to_cel(im); if l == TILES: c.update_tilemap(TileSetPanel.TileEditingMode.AUTO)
			c.update_texture()
	for l in linked: var set = {}; for f in 2: pr.layers[l].link_cel(pr.frames[f].cels[l], set); if f: pr.frames[1].cels[l].set_content(pr.frames[0].cels[l].get_content(), pr.frames[0].cels[l].image_texture)
	for i in pr.layers.size(): pr.layers[i].index = i
	Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.tabs.tab_count - 1; await w(5)
	pr.layers[HIDDEN].visible = false; pr.layers[LOCKED].locked = true; await w(2); start_look = look()
func input(pos, pressed = null):
	var e = InputEventMouseMotion.new() if pressed == null else InputEventAction.new()
	if pressed != null: e.action = &"activate_left_tool"; e.pressed = pressed
	Global.canvas.sprite_changed_this_frame = false; Tools.handle_draw(pos, e)
	if Global.canvas.sprite_changed_this_frame: Global.canvas.show_drawn_pixels()
	await w(2)
func drag(by, from = Vector2i(6, 6)): await input(from, true); await input(from + Vector2i.ONE); await input(from + by)
func drop(by, from = Vector2i(6, 6)): await input(from + by, false)
func undo_steps(n = 1): for i in n: await undo()
func use(tool): Tools.assign_tool(tool, MOUSE_BUTTON_LEFT); await w(2)
func count(): return pr.undo_redo.get_current_action()
func tiles_ok(f = 0): # the cells show the image
	var c = pr.frames[f].cels[TILES]; var im = c.get_image(); var before = im.get_data(); c.update_cel_portions(true); return im.get_data() == before
func arrow(action, on):
	var e = InputEventKey.new()
	for x in InputMap.action_get_events(action): if x is InputEventKey: e.keycode = x.keycode; e.physical_keycode = x.physical_keycode; break
	e.pressed = on # the handles get the event directly, because the canvas only gets keys while the cursor is over it
	if on: Input.action_press(action)
	else: Input.action_release(action)
	Global.canvas.selection.transformation_handles._input(e); await w(1)
func _ready():
	await start(); OS.low_processor_usage_mode = false; var by = Vector2i(5, 3); await use("Move"); var P = BaseLayer.BlendModes.PASS_THROUGH; var N = BaseLayer.BlendModes.NORMAL
	for blend in [P, N]:
		await build(blend); var t = "" if blend == P else " (not passing through)"
		await choose([[0, FOLDER]]); var n = count(); await drag(by); ok("the drag shows all layers%s %s" % [t, wrong(by)], wrong(by).is_empty()); var s = await shown(); ok("canvas%s %s" % [t, s], s.is_empty())
		await drop(by); ok("dropped%s %s" % [t, wrong(by)], wrong(by).is_empty()); ok("one undo step" + t, count() == n + 1); ok("tiles" + t, tiles_ok())
		await undo(); s = await shown(); ok("undo%s %s %s" % [t, wrong(Vector2i.ZERO), s], look() == start_look and s.is_empty()); ok("tiles after undo" + t, tiles_ok())
		await redo(); s = await shown(); ok("redo%s %s %s" % [t, wrong(by), s], wrong(by).is_empty() and s.is_empty()); await undo()
		await choose([[0, OUT]]); await redo(); s = await shown(); ok("redo with another layer%s %s" % [t, s], wrong(by).is_empty() and s.is_empty()); await undo(); await choose([[0, FOLDER]])
		await drag(by); Tools.get_tool(1).tool_node.cancel_tool(); await w(2); s = await shown(); ok("cancel%s %s" % [t, s], look() == start_look and s.is_empty()); await drop(by); ok("nothing after the cancel" + t, look() == start_look)
		await choose([[0, PLAIN], [0, DEEP], [0, INNER], [0, FOLDER]]); await drag(by); await drop(by); ok("folder and children%s %s" % [t, wrong(by)], wrong(by).is_empty()); await undo(); ok("one undo for these" + t, look() == start_look)
		await choose([[0, INNER]]); await drag(by); await drop(by); ok("the inner folder" + t, wrong(by, [0], [DEEP]).is_empty()); await undo()
		await choose([[0, FOLDER], [1, FOLDER]]); await drag(by); await drop(by); ok("two frames" + t, wrong(by, [0, 1]).is_empty()); await undo(); ok("undo two frames" + t, look() == start_look)
		await choose([[0, PLAIN]]); await drag(by); await drop(by); ok("an ordinary layer" + t, wrong(by, [0], [PLAIN]).is_empty()); await undo()
		for l in [INNER, FOLDER]: pr.layers[l].locked = true; await choose([[0, FOLDER]]); await drag(by); await drop(by); ok("locked %s%s" % [l, t], wrong(by, [0], [PLAIN, TILES, HIDDEN] if l == INNER else []).is_empty()); pr.layers[l].locked = false; if l == INNER: await undo()
		await choose([[0, FOLDER]])
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			n = count(); ImageCommands.move(d); s = await shown(); ok("1 pixel %s%s %s" % [d, t, s], wrong(d).is_empty() and s.is_empty() and count() == n + 1); await choose([[0, OUT]]); await undo(); s = await shown(); ok("undo 1 pixel %s%s" % [d, s], look() == start_look and s.is_empty()); await choose([[0, FOLDER]])
		ImageCommands.move_to_center(); ok("the center is unchanged" + t, look() == start_look)
	# the tool is still there after selecting a folder, and after going back
	for tool in ["Move", "RectSelect", "Pencil"]:
		await choose([[0, PLAIN]]); await use(tool); await choose([[0, FOLDER]]); var name_in_folder = Tools.get_tool(1).tool_node.name; await choose([[0, PLAIN]])
		ok("the tool of a folder %s %s" % [tool, name_in_folder], (name_in_folder == tool) == (tool != "Pencil") and Tools.get_tool(1).tool_node.name == tool)
	await use("Move")
	# shared cels
	await build(P, [PLAIN, TILES, DEEP])
	for frames in [[0], [0, 1]]:
		await choose(frames.map(func(f): return [f, FOLDER])); await drag(by); await drop(by); var now = look(); var bad = []
		for k in now: if now[k] != shifted(k[0], k[1], by if k[1] in [PLAIN, TILES, DEEP] or k[1] == HIDDEN and k[0] in frames else Vector2i.ZERO): bad.append(k)
		ok("shared cels %s %s" % [frames, bad], bad.is_empty()); await undo(); ok("undo shared cels %s" % [frames], look() == start_look)
	# with a selection
	var area = Rect2i(4, 4, 6, 9); by = Vector2i(8, 4); await build()
	var cut = func(f, l, d): # the image of a cel after the area has been moved
		var old = Image.create_from_data(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8, start_look[[f, l]]); var new = old.duplicate(); new.fill_rect(area, Color(0, 0, 0, 0)); var part = old.get_region(area); new.blit_rect_mask(part, part, Rect2i(Vector2i.ZERO, area.size), area.position + d); return new.get_data()
	var off = func(d, frames, moved): var now = look(); return now.keys().filter(func(k): return now[k] != (cut.call(k[0], k[1], d) if k[0] in frames and k[1] in moved else start_look[k]))
	for tool in ["Move", "RectSelect"]:
		for blend in [P, N]:
			for frames in [[0], [0, 1]]:
				for linked in [false, true]:
					if blend == N and (linked or frames != [0]): continue
					await build(blend, [PLAIN, DEEP] if linked else []); var t = " %s %s %s %s" % [tool, blend, frames, linked]; await choose(frames.map(func(f): return [f, FOLDER])); await use(tool); await sel(area)
					var n = count(); await drag(by); var s = await shown(); ok("the canvas during the drag %s%s" % [s, t], s.is_empty())
					if frames == [0]:
						var h = Global.canvas.selection.transformation_handles; var want = pr.new_empty_image(); for l in [PLAIN, TILES, DEEP]: var im = Image.create_from_data(SIZE.x, SIZE.y, false, Image.FORMAT_RGBA8, start_look[[0, l]]); want.blend_rect(im, area, area.position)
						ok("preview" + t, h.transformed_image.get_data() == want.get_region(area).get_data() and Vector2i(h.preview_transform.origin) == area.position + by)
					await drop(by); Global.transform_content_confirmed.emit(); await w(3); var b = off.call(by, [0, 1] if linked else frames, MOVED)
					if linked: b = b.filter(func(k): return k[1] not in [TILES, HIDDEN] or k[0] in frames or look()[k] != start_look[k])
					ok("selection %s%s" % [b, t], b.is_empty()); s = await shown(); ok("the canvas after it %s%s" % [s, t], s.is_empty()); ok("one undo step" + t, count() == n + 1)
					await undo_steps(count() - n); s = await shown(); ok("undo the selection %s%s" % [s, t], look() == start_look and s.is_empty())
					await drag(by); Global.transform_content_canceled.emit(); await w(3); s = await shown(); ok("cancel the selection %s%s" % [s, t], s.is_empty() and look() == start_look); await drop(by); Global.transform_content_confirmed.emit(); await w(2)
	# arrow keys, and copying while dragging
	await build()
	for l in [PLAIN, FOLDER]:
		await choose([[0, l]]); await use("RectSelect"); await sel(area); await arrow("ui_right", true); await arrow("ui_right", false); Global.transform_content_confirmed.emit(); await w(2); var b = off.call(Vector2i.RIGHT, [0], MOVED if l == FOLDER else [PLAIN]); ok("arrow key %s %s" % [l, b], b.is_empty()); await undo(); ok("undo the arrow key", look() == start_look)
	await choose([[0, FOLDER]]); await sel(area); ImageCommands.move(Vector2i.DOWN); Global.transform_content_confirmed.emit(); await w(2); ok("1 pixel with a selection", off.call(Vector2i.DOWN, [0], MOVED).is_empty()); await undo(); ok("undo it", look() == start_look)
	# pasting does not put the image into the layers of a folder
	await choose([[0, PLAIN]]); await sel(BOX); Global.canvas.selection.copy(); await choose([[0, FOLDER]]); Global.canvas.selection.paste(true); await w(2); Global.transform_content_confirmed.emit(); await w(2); ok("paste", look() == start_look); await undo(); ok("undo paste", look() == start_look)
	# a selected folder does not change what is drawn on
	await choose([[0, FOLDER]]); await sel(Rect2i(Vector2i.ZERO, SIZE))
	for tool in ["Pencil", "Bucket", "Eraser"]: await stroke_with(tool); ok("nothing is drawn with " + tool, look() == start_look)
	done()
func stroke_with(tool): await use(tool); await stroke(1, Vector2i(5, 5), Vector2i(9, 9))
