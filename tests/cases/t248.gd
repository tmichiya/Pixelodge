
# Flipping, rotating and scaling what floats, without confirming it
const SZ = Vector2i(24, 20); const AREA = Rect2i(4, 3, 6, 5); const HOW = ["flip h", "flip v", "right", "left", "double", "half"]
var pr; var node; var hd; var menu
func run(n): menu.id_pressed.emit({"flip h": Global.ProjectMenu.FLIP_HORIZONTALLY, "flip v": Global.ProjectMenu.FLIP_VERTICALLY, "right": Global.ProjectMenu.ROTATE_RIGHT, "left": Global.ProjectMenu.ROTATE_LEFT, "double": Global.ProjectMenu.SCALE_DOUBLE, "half": Global.ProjectMenu.SCALE_HALF}[n]); await w(2)
func apply(i, n): # the same with the methods of the engine
	match n:
		"flip h": i.flip_x()
		"flip v": i.flip_y()
		"right": i.rotate_90(CLOCKWISE)
		"left": i.rotate_90(COUNTERCLOCKWISE)
		"double": i.resize(i.get_width() * 2, i.get_height() * 2, Image.INTERPOLATE_NEAREST)
		"half": i.resize(ceili(i.get_width() / 2.0), ceili(i.get_height() / 2.0), Image.INTERPOLATE_NEAREST)
func noise(l, f = 0): # different in every cel, and not symmetric
	var i = Image.create(SZ.x, SZ.y, false, Image.FORMAT_RGBA8); var pal = [Color.RED, Color.GREEN, Color.BLUE, Color.WHITE, Color.BLACK, Color(0, 0, 0, 0)]
	for y in SZ.y: for x in SZ.x: i.set_pixel(x, y, pal[(x * 7 + y * y * 3 + x * y + l * 5 + f * 11) % pal.size()])
	return i
func image(l = 0, f = 0): var c = pr.frames[f].cels[l]; return pr.crop_image_to_project_size(c.get_image(), c.offset)
func clean(i): # transparent pixels are all the same
	for y in i.get_height(): for x in i.get_width(): if i.get_pixel(x, y).a == 0: i.set_pixel(x, y, Color(0, 0, 0, 0))
	return i.get_data()
func look():
	var all = []
	for f in pr.frames.size(): for l in pr.layers.size(): if pr.layers[l] is PixelLayer: all.append(clean(image(l, f)))
	return all
func at_(i, r): return i.get_region(r)
func expected(base, part, how, by = Vector2i.ZERO, cuts = true, area = AREA): # what should be there
	var i = base.duplicate(); var p = part.duplicate(); if cuts: i.fill_rect(area, Color(0, 0, 0, 0))
	var pos = area.position; for n in how: var s = p.get_size(); apply(p, n); pos += (s - p.get_size()) / 2
	i.blit_rect_mask(p, p, Rect2i(Vector2i.ZERO, p.get_size()), pos + by); return clean(i)
func build(layers = 1, frames = 1, indexed = false):
	pr = Project.new([], "P", SZ); if indexed: pr.color_mode = Project.INDEXED_MODE
	for l in layers: pr.layers.append(PixelLayer.new(pr, "L%s" % l)); pr.layers[l].index = l
	for f in frames: pr.frames.append(pr.new_empty_frame())
	pr.order_layers(); Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); await w(4)
	for f in frames: for l in layers: pr.frames[f].cels[l].blit_image_to_cel(noise(l, f))
	Global.canvas.update_all_layers = true; Global.canvas.queue_redraw()
	await w(2)
func choose(r = AREA): pr.selection_map.clear(); pr.selection_map.select_rect(r); pr.selection_offset = Vector2i.ZERO; pr.selection_map_changed(); await w(2)
func confirm(): Global.transform_content_confirmed.emit(); await w(2)
func steps(): return pr.undo_redo.get_current_action() + 1
func floats(): return hd.is_transforming()
func picked(): return pr.selection_map.get_selection_rect(pr)
func _ready():
	await start(); OS.low_processor_usage_mode = false; node = Global.canvas.selection; hd = node.transformation_handles; menu = Global.top_menu_container.project_menu; Tools.assign_tool("RectSelect", MOUSE_BUTTON_LEFT); await w(2)
	# what was wrong: copy, paste, flip, move, confirm
	await build(); await choose(); var base = image(); var part = at_(base, AREA); var b = look(); node.copy(); node.paste(true); await w(3); await run("flip h")
	ok("pasted pixels still float", floats() and node.is_pasting and steps() == 0 and look() == b); await shot("fl_paste"); hd.move_transform(Vector2(9, 7)); await w(2); await confirm()
	ok("nothing below is lost", clean(image()) == expected(base, part, ["flip h"], Vector2i(9, 7), false) and not floats() and steps() == 1); ok("selection", picked() == Rect2i(AREA.position + Vector2i(9, 7), AREA.size)); await undo(); ok("one step", look() == b); await redo(); ok("redo", clean(image()) == expected(base, part, ["flip h"], Vector2i(9, 7), false)); await undo()
	# every command, pasted and lifted, also several of them
	for how in HOW.map(func(n): return [n]) + [["flip h", "flip h"], ["flip h", "flip v"], ["right", "flip h"], ["right", "right", "right", "right"], ["double", "left"], ["double", "half"]]:
		for pastes in [true, false]:
			await choose(); var s = steps(); if pastes: node.copy(); node.paste(true); await w(1)
			for n in how: await run(n)
			ok("%s floats %s" % [how, pastes], floats() and steps() == s); hd.move_transform(Vector2(3, 2)); await confirm(); ok("%s pixels %s" % [how, pastes], clean(image()) == expected(base, part, how, Vector2i(3, 2), not pastes) and steps() == s + 1); await undo(); ok("%s undone %s" % [how, pastes], look() == b)
	# canceling
	for pastes in [true, false]:
		await choose(); var s = steps(); if pastes: node.copy(); node.paste(true)
		await run("right"); hd.move_transform(Vector2(3, 2)); await run("double"); Global.transform_content_canceled.emit(); await w(2); ok("canceled %s" % pastes, look() == b and not floats() and steps() == s)
	# a selection with holes keeps its shape
	await choose(); pr.selection_map.select_rect(Rect2i(4, 3, 3, 2), false); pr.selection_map_changed(); await run("flip h"); ok("shape while it floats", not node.preview_selection_map.is_pixel_selected(Vector2i(9, 3)) and node.preview_selection_map.is_pixel_selected(Vector2i(4, 3))); await confirm(); var i = base.duplicate()
	for y in 5: for x in 6: if not (x < 3 and y < 2): i.set_pixel(4 + x, 3 + y, Color(0, 0, 0, 0))
	for y in 5: for x in 6: if not (x < 3 and y < 2) and base.get_pixel(4 + x, 3 + y).a > 0: i.set_pixel(9 - x, 3 + y, base.get_pixel(4 + x, 3 + y))
	ok("shape", clean(image()) == clean(i) and not pr.selection_map.is_pixel_selected(Vector2i(9, 3)) and pr.selection_map.is_pixel_selected(Vector2i(4, 3))); await undo(); ok("shape undone", look() == b)
	# after the handles: exactly the mirrored picture of what was shown
	for turn in [0.0, .6, PI / 2]:
		await choose(); node.copy(); node.paste(true); hd.resize_transform(Vector2(4, 3)); hd.rotate_transform(turn); await w(2); var shown = hd.transformed_image.duplicate(); var top = hd.get_transform_top_left(); var map = at_(node.preview_selection_map, node.preview_selection_map.get_used_rect()); await run("flip h"); shown.flip_x(); map.flip_x()
		ok("handles, turned %s" % turn, clean(hd.transformed_image.duplicate()) == clean(shown) and hd.get_transform_top_left() == top); ok("its selection", at_(node.preview_selection_map, node.preview_selection_map.get_used_rect()).get_data() == map.get_data())
		await confirm(); i = base.duplicate(); i.blit_rect_mask(shown, shown, Rect2i(Vector2i.ZERO, shown.get_size()), Vector2i(top)); ok("and confirmed", clean(image()) == clean(i)); await undo()
	# and the other way around
	await choose(); await run("right"); var d = hd.transformed_image.get_size(); ok("turned size %s" % d, d == Vector2i(5, 6)); hd.resize_transform(Vector2(5, 6)); await w(2); await confirm(); i = base.duplicate(); i.fill_rect(AREA, Color(0, 0, 0, 0)); var q = part.duplicate(); q.rotate_90(CLOCKWISE); q.resize(10, 12, Image.INTERPOLATE_NEAREST); i.blit_rect_mask(q, q, Rect2i(0, 0, 10, 12), AREA.position); ok("handles afterwards", clean(image()) == clean(i)); await undo()
	# dragging and keys
	await choose(); await run("flip v"); var t = Tools._slots[MOUSE_BUTTON_LEFT].tool_node; t.draw_start(Vector2i(6, 5)); t.draw_move(Vector2i(9, 6)); await w(1); ok("a drag moves it", floats() and steps() == 0); await run("flip h"); t.draw_move(Vector2i(10, 7)); t.draw_end(Vector2i(10, 7)); await w(2); ok("flipped while it is dragged", floats())
	for p in [true, false]: var e = InputEventKey.new(); e.keycode = KEY_RIGHT; e.physical_keycode = KEY_RIGHT; e.pressed = p; Input.parse_input_event(e); await w(3)
	await confirm(); ok("moved by both", clean(image()) == expected(base, part, ["flip v", "flip h"], Vector2i(5, 2))); await undo()
	await choose(); await run("flip h"); t.draw_start(Vector2i(6, 5)); t.draw_move(Vector2i(9, 6)); await w(1); t.cancel_tool(); await w(1); ok("a canceled drag keeps the flip", floats()); await confirm(); ok("at its place", clean(image()) == expected(base, part, ["flip h"])); await undo()
	await choose(); await run("flip h"); t.draw_start(Vector2i(20, 17)); t.draw_end(Vector2i(20, 17)); await w(2); ok("a click outside confirms", not floats() and clean(image()) == expected(base, part, ["flip h"])); while steps() > 0: await undo()
	# only the selection
	await choose(); hd.begin_transform(null, pr, false, true); hd.move_transform(Vector2(2, 1)); await run("right"); ok("only the selection floats", floats() and hd.only_transforms_selection and look() == b); await confirm(); ok("only the selection %s" % picked(), look() == b and picked() == Rect2i(6, 4, 5, 6)); await undo(); ok("selection undone", picked() == AREA)
	# over the edge
	await choose(); await run("flip h"); hd.move_transform(Vector2(-7, 0)); await run("flip v"); await confirm(); ok("outside of the canvas", clean(image()) == expected(base, part, ["flip h", "flip v"], Vector2i(-7, 0))); await undo(); ok("outside undone", look() == b)
	# the dialog
	await choose(); await run("flip h"); var dlg = menu.find_children("*", "ScaleDialog", true, false); if dlg.is_empty(): dlg = menu.get_children().filter(func(x): return x is ScaleDialog)
	dlg = dlg[0]; dlg.popup_centered(); await w(4); ok("the dialog does not confirm %s" % dlg._original_size, floats() and dlg._original_size == AREA.size); dlg.ratio_button.button_pressed = false; dlg.width_slider.value = 200; dlg.confirmed.emit(); dlg.hide(); await w(3); ok("scaled, floats", floats() and hd.transformed_image.get_size() == Vector2i(12, 5)); await confirm(); i = base.duplicate(); i.fill_rect(AREA, Color(0, 0, 0, 0)); q = part.duplicate(); q.flip_x(); q.resize(12, 5, Image.INTERPOLATE_NEAREST); i.blit_rect_mask(q, q, Rect2i(0, 0, 12, 5), Vector2i(1, 3)); ok("scaled", clean(image()) == clean(i)); await undo()
	await choose(); ImageCommands.scale_to(Vector2i(12, 10), 1); await w(2); ok("smooth", floats()); await confirm(); ok("new colors", look() != b); await undo(); ok("smooth undone", look() == b)
	# no selection: all at once, as before
	pr.selection_map.clear(); pr.selection_map_changed(); await run("flip h"); i = base.duplicate(); i.flip_x(); ok("everything", not floats() and clean(image()) == clean(i) and steps() == 1); await undo()
	# several cels, and a locked layer
	await build(3, 2); pr.layers[2].locked = true; await choose(); pr.selected_cels = [[0, 0], [0, 1], [0, 2], [1, 1]]; pr.change_cel(0, 0); await w(2); b = look(); var old = [image(0, 0), image(1, 0), image(1, 1)]; await run("left"); hd.move_transform(Vector2(2, 2)); await confirm()
	for k in 3: var c = [[0, 0], [1, 0], [1, 1]][k]; ok("cel %s" % [c], clean(image(c[0], c[1])) == expected(old[k], at_(old[k], AREA), ["left"], Vector2i(2, 2)))
	ok("the others stay", look()[2] == b[2] and look()[3] == b[3] and look()[5] == b[5]); await undo(); ok("cels undone", look() == b)
	await choose(); await run("right"); Global.transform_content_canceled.emit(); await w(2); ok("cels canceled", look() == b)
	pr.selected_cels = [[0, 2]]; pr.change_cel(0, 2); await w(2); await run("flip h"); ok("locked", not floats() and look() == b and steps() == 0)
	# a folder
	await build(2); var g = GroupLayer.new(pr, "F"); pr.layers.append(g); g.index = 2; pr.frames[0].cels.append(g.new_empty_cel()); for l in 2: pr.layers[l].parent = g
	pr.order_layers(); pr.change_project(); await choose(); pr.selected_cels = [[0, 2]]; pr.change_cel(0, 2); await w(3); b = look(); old = [image(0), image(1)]; await run("flip h"); ok("folder floats", floats()); await confirm(); for k in 2: ok("in the folder %s" % k, clean(image(k)) == expected(old[k], at_(old[k], AREA), ["flip h"]))
	await undo(); ok("folder undone", look() == b)
	await indexed(); await tiles(); done()
func idx(): var c = pr.frames[0].cels[0]; var i = Image.create(SZ.x, SZ.y, false, Image.FORMAT_R8); i.blit_rect(c.image.indices_image, Rect2i(Vector2i.ZERO, c.image.get_size()), c.offset); return i
func indexed(): # the indices move along, even if two of them have the same color
	var pal = Palettes.current_palette; var was = pal.colors[1].color; pal.set_color(1, pal.colors[2].color); await w(2); await build(1, 1, true); var c = pr.frames[0].cels[0]; c.resize_cel_image(SZ, -c.offset) if c.image.get_size() != SZ else null
	c.offset = Vector2i.ZERO; for y in SZ.y: for x in SZ.x: c.image.set_palette_index(Vector2i(x, y), 1 + (x * 3 + y * 5 + x * y) % 4)
	Global.canvas.update_all_layers = true; await w(2); var base = idx(); var b = look()
	for how in [["flip h"], ["right", "flip v"], ["double"]]:
		await choose(); for n in how: await run(n)
		hd.move_transform(Vector2(2, 2)); await confirm(); var i = base.duplicate(); i.fill_rect(AREA, Color(0, 0, 0)); var p = at_(base, AREA); var pos = AREA.position + Vector2i(2, 2)
		for n in how: var s = p.get_size(); apply(p, n); pos += (s - p.get_size()) / 2
		i.blit_rect(p, Rect2i(Vector2i.ZERO, p.get_size()), pos); ok("indices %s" % [how], idx().get_data() == i.get_data()); await undo(); ok("indices undone", idx().get_data() == base.get_data() and look() == b)
	await choose(); await run("flip h"); Global.transform_content_canceled.emit(); await w(2); ok("indices canceled", idx().get_data() == base.get_data() and look() == b); pal.set_color(1, was); await w(2)
func tiles():
	pr = Project.new([], "T", SZ); var ts = TileSetCustom.new(Vector2i(4, 4), "A"); pr.tilesets.append(ts); pr.layers.append(LayerTileMap.new(pr, ts, "T")); pr.layers[0].index = 0; pr.frames.append(pr.new_empty_frame()); pr.order_layers(); Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); await w(4)
	var c = pr.frames[0].cels[0]; c.blit_image_to_cel(noise(3)); c.update_tilemap(TileSetPanel.TileEditingMode.AUTO); await w(3); var base = image(); var b = look(); var area = Rect2i(4, 4, 12, 8); var part = at_(base, area)
	for place in [false, true]:
		TileSetPanel.placing_tiles = place; await w(2)
		for how in [["flip h"], ["flip v"], ["right"], ["left", "flip h"]]:
			await choose(area); var s = steps(); var count = ts.tiles.size(); for n in how: await run(n)
			ok("tiles float %s %s" % [how, place], floats()); var turned = part.duplicate(); var pos = area.position
			for n in how: var z = turned.get_size(); apply(turned, n); pos += (z - turned.get_size()) / 2 / (4 if place else 1) * (4 if place else 1)
			ok("tiles shown %s %s" % [how, place], clean(hd.transformed_image.duplicate()) == clean(turned.duplicate())); await confirm(); var i = base.duplicate(); i.fill_rect(area, Color(0, 0, 0, 0))
			if place: i.blit_rect(turned, Rect2i(Vector2i.ZERO, turned.get_size()), pos)
			else: i.blit_rect_mask(turned, turned, Rect2i(Vector2i.ZERO, turned.get_size()), pos)
			ok("tiles %s %s, %s tiles" % [how, place, ts.tiles.size() - count], clean(image()) == clean(i) and steps() == s + 1); ok("no new tiles", not place or ts.tiles.size() == count); var bad = c.cells.keys().filter(func(k): var cell = c.cells[k]; return clean(c.get_image_portion(Rect2i(c.get_pixel_coords(k), Vector2i(4, 4)))) != clean(c.transform_tile(ts.tiles[cell.index].image, cell.flip_h, cell.flip_v, cell.transpose))); ok("cells fit the pixels %s" % [bad], bad.is_empty())
			c.update_tilemap(TileSetPanel.TileEditingMode.AUTO) if not place else null; await undo(); ok("tiles undone", look() == b)
		await choose(area); await run("double"); await confirm(); ok("scaled tiles %s" % place, look() != b); while steps() > 0: await undo()
		ok("scaled tiles undone", look() == b)
	TileSetPanel.placing_tiles = false
