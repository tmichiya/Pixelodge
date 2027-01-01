# The opacity of layers that are not the current one, and moving layers with the Move tool
const SZ = Vector2i(24, 20); var pr
func blank(c = Color(0, 0, 0, 0)): var i = Image.create(SZ.x, SZ.y, false, Image.FORMAT_RGBA8); i.fill(c); return i
func draw_with(mat): var i = blank(); ShaderImageEffect.new().generate_image(i, DrawingAlgos.blend_layers_shader, {"layers": mat.get_shader_parameter("layers"), "metadata": mat.get_shader_parameter("metadata")}, SZ); return i
func canvas(): await w(3); return draw_with(Global.canvas.material)
func exported(f): var i = blank(); DrawingAlgos.blend_layers(i, pr.frames[f], Vector2i.ZERO, pr); return i
func far(a, b): # the biggest difference of a channel
	var d = 0.0
	for y in SZ.y: for x in SZ.x: var p = a.get_pixel(x, y); var q = b.get_pixel(x, y); d = maxf(d, maxf(absf(p.a - q.a), maxf(absf(p.r * p.a - q.r * q.a), absf(p.b * p.a - q.b * q.a))))
	return d
func same(n, a, b): var d = far(a, b); ok("%s %.3f" % [n, d], d < .012)
func pick(list, current): Global.transform_content_confirmed.emit(); pr.selected_cels = list.duplicate(true); pr.change_cel(current[0], current[1]); await w(3)
func image(l, f = 0): var c = pr.frames[f].cels[l]; return pr.crop_image_to_project_size(c.get_image(), c.offset)
func look(f = 0): return range(3).map(func(l): return image(l, f).get_data())
func box(l, by = Vector2i.ZERO): var i = blank(); i.fill_rect(Rect2i(Vector2i(4, 4) + Vector2i(l * 2, l) + by, Vector2i(6, 6)), [Color.RED, Color.GREEN, Color.BLUE][l]); return i
func build(tiles = false):
	pr = Project.new([], "P", SZ); var ts = TileSetCustom.new(Vector2i(4, 4), "A"); pr.tilesets.append(ts)
	for i in 3: pr.layers.append(LayerTileMap.new(pr, ts, "T") if tiles and i == 1 else PixelLayer.new(pr, "L%s" % i)); pr.layers[i].index = i
	for f in 3: pr.frames.append(pr.new_empty_frame()); for l in 3: pr.frames[f].cels[l].blit_image_to_cel(box(l)); if tiles and l == 1: pr.frames[f].cels[l].update_tilemap(TileSetPanel.TileEditingMode.AUTO)
	pr.order_layers(); Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); await w(5)
func steps(): return pr.undo_redo.get_current_action()
func move_tool(): Tools.assign_tool("Move", MOUSE_BUTTON_LEFT); await w(2); return Tools._slots[MOUSE_BUTTON_LEFT].tool_node
func drag(by, end = true): var t = await move_tool(); t.draw_start(Vector2i(6, 6)); await w(1); t.draw_move(Vector2i(6, 6) + by / 2); await w(1); t.draw_move(Vector2i(6, 6) + by); await w(1); if end: t.draw_end(Vector2i(6, 6) + by); await w(2)
func selected(r): pr.selection_map.clear(); pr.selection_map.select_rect(r); pr.selection_map_changed(); await w(2)
func confirm(): Global.canvas.selection.transform_content_confirm(); await w(2)
func _ready():
	await start(); OS.low_processor_usage_mode = false; await build()
	# keyframes of a layer that is not the current one
	var a = pr.layers[0]; a.add_keyframe("opacity", 0, pr, .2); a.add_keyframe("opacity", 2, pr, .8)
	for l in [0, 1, 2]: for f in [0, 1, 2, 0]: await pick([[f, l]], [f, l]); same("frame %s, layer %s" % [f, l], await canvas(), exported(f))
	for f in [2, 1, 0]: await pick([[f, 1]], [f, 1]); same("backwards, %s" % f, await canvas(), exported(f))
	# a layer that is clipped to it
	pr.layers[1].clipping_mask = true
	for l in [1, 2, 0]: for f in [2, 0, 1]: await pick([[f, l]], [f, l]); Global.canvas.queue_redraw_all_layers(); same("clipped, frame %s, layer %s" % [f, l], await canvas(), exported(f))
	pr.layers[1].clipping_mask = false; Global.canvas.queue_redraw_all_layers()
	# a change that is not recorded yet is shown, and forgotten with the next layer
	var d = Global.control.find_child("LayerProperties"); var ed = d.editor; await pick([[0, 0]], [0, 0]); var recorded = exported(0); set_key(a, .6); var wanted = exported(0); set_key(a, .2)
	d.layer_indices = PackedInt32Array([0]); ed.opacity_slider.value = 60; same("not recorded", await canvas(), wanted); same("is not exported", exported(0), recorded); d.layer_indices = PackedInt32Array(); await pick([[0, 1]], [0, 1]); same("forgotten", await canvas(), recorded); await pick([[0, 0]], [0, 0]); same("also later", await canvas(), recorded)
	# of several layers, all are shown
	await pick([[0, 0], [0, 1]], [0, 1]); pr.layers[1].opacity = 1; d.layer_indices = PackedInt32Array([0, 1]); ed.opacity_slider.value = 60; var got = await canvas(); set_key(a, .6); same("several", got, exported(0)); set_key(a, .2); d.layer_indices = PackedInt32Array(); pr.layers[1].opacity = 1; await pick([[0, 2]], [0, 2]); same("several, forgotten", await canvas(), recorded)
	# undoing a keyframe while another layer is the current one
	await pick([[1, 0]], [1, 0]); a.add_keyframe_undo_redo("opacity", 1, pr, 1.0); await pick([[1, 2]], [1, 2]); same("recorded", await canvas(), exported(1)); got = exported(1); await undo(); same("undone", await canvas(), exported(1)); ok("is different", far(got, exported(1)) > .1); await redo(); same("redone", await canvas(), got)
	# moving the selected part is one step
	for list in [[[0, 1]], [[0, 0], [0, 1]], [[0, 1], [1, 1]]]:
		await build(); await pick(list, list[0]); await selected(Rect2i(0, 0, 9, 20)); var before = [look(0), look(1)]; var s = steps(); var outline = pr.selection_map.get_used_rect(); await drag(Vector2i(4, 2)); await confirm(); var after = [look(0), look(1)]; var n = "%s cels %s: " % [list.size(), list[-1]]
		ok(n + "moved, one step %s" % (steps() - s), after != before and steps() == s + 1); got = image(list[0][1]); var want = box(list[0][1]); want.fill_rect(Rect2i(0, 0, 9, 20), Color(0, 0, 0, 0)); var part = box(list[0][1]).get_region(Rect2i(0, 0, 9, 20)); want.blend_rect(part, Rect2i(0, 0, 9, 20), Vector2i(4, 2)); ok(n + "pixels", got.get_data() == want.get_data())
		await undo(); ok(n + "undone", [look(0), look(1)] == before and steps() == s and pr.selection_map.get_used_rect() == outline); same(n + "shown", await canvas(), exported(0)); await redo(); ok(n + "redone", [look(0), look(1)] == after); same(n + "redo is shown", await canvas(), exported(0)); await undo(); ok(n + "again", [look(0), look(1)] == before)
	# twice before it is confirmed, canceled, and undone while it is active
	await build(); await pick([[0, 1]], [0, 1]); await selected(Rect2i(0, 0, 9, 20)); var b = look(); var s = steps(); await drag(Vector2i(4, 2)); await drag(Vector2i(0, 3)); await confirm(); ok("two drags, one step", steps() == s + 1 and look() != b); await undo(); ok("both undone", look() == b)
	await drag(Vector2i(4, 2)); Global.canvas.selection.transform_content_cancel(); await w(2); ok("canceled leaves nothing", look() == b and steps() == s); var t = await move_tool(); await drag(Vector2i(4, 2), false); t.cancel_tool(); await w(2); await confirm(); ok("canceled while dragging", look() == b)
	await build(); await pick([[0, 1]], [0, 1]); await selected(Rect2i(0, 0, 9, 20)); await drag(Vector2i(4, 2)); await undo(); ok("undo while it is active", look() == b and not Global.canvas.selection.transformation_handles.is_transforming()); await redo(); await confirm(); await undo(); ok("nothing is lost", look() == b)
	# tiles
	await build(true); await pick([[0, 1]], [0, 1]); await selected(Rect2i(0, 0, 9, 20)); b = look(); s = steps(); await drag(Vector2i(4, 4)); await confirm(); var moved = look(); ok("tiles %s %s %s" % [moved != b, steps() - s, Tools.is_placing_tiles()], moved != b and steps() == s + 1); await undo(); ok("tiles undone", look() == b); await redo(); ok("tiles redone", look() == moved)
	# locked layers stay, with and without a selection
	for r in [null, Rect2i(0, 0, 24, 20)]:
		await build(); pr.layers[0].locked = true; await pick([[0, 0], [0, 1], [0, 2]], [0, 1]); if r: await selected(r)
		b = look(); s = steps(); var at_first = pr.frames[0].cels[0].offset; await drag(Vector2i(3, 2)); await confirm(); var n = "locked%s: " % (" with a selection" if r else ""); ok(n + "stays", image(0).get_data() == b[0] and pr.frames[0].cels[0].offset == at_first); ok(n + "the others move", image(1).get_data() == box(1, Vector2i(3, 2)).get_data() and image(2).get_data() == box(2, Vector2i(3, 2)).get_data() and steps() == s + 1); await undo(); ok(n + "undone", look() == b); await redo(); ok(n + "redone", image(0).get_data() == b[0] and image(1).get_data() == box(1, Vector2i(3, 2)).get_data()); await undo()
	await build(); var g = GroupLayer.new(pr, "G"); for f in pr.frames: f.cels.append(g.new_empty_cel())
	pr.layers.append(g); g.index = 3; pr.layers[0].parent = g; g.locked = true; pr.order_layers(); pr.change_project(); await w(4); await pick([[0, 0], [0, 1]], [0, 1]); b = look(); await drag(Vector2i(3, 2)); ok("in a locked folder", look()[0] == b[0] and look()[1] != b[1]); await undo()
	await build(); pr.layers[2].visible = false; await pick([[0, 1], [0, 2]], [0, 1]); await drag(Vector2i(3, 2)); ok("hidden layers still move", image(2).get_data() == box(2, Vector2i(3, 2)).get_data()); await undo(); done()
func set_key(a, value): a.animated_params["opacity"][0]["value"] = value
