var U; var t; var m
func file(n): return U.path_join(n)
func rm(n): DirAccess.remove_absolute(file(n))
func render(pr):
	var out = []
	for f in pr.frames: var im = Image.create_empty(pr.size.x, pr.size.y, false, Image.FORMAT_RGBA8); DrawingAlgos.blend_layers(im, f, Vector2i.ZERO, pr); out.append(im)
	return out
func same(a, b): # visually equal
	if a.size() != b.size(): return "frames %s %s" % [a.size(), b.size()]
	for i in a.size():
		if a[i].get_size() != b[i].get_size(): return "size"
		for y in a[i].get_height(): for x in a[i].get_width():
			var p = a[i].get_pixel(x, y); var q = b[i].get_pixel(x, y)
			if (p.a > .02 or q.a > .02) and (absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b) + absf(p.a - q.a)) > .05: return "frame %s px %s %s %s" % [i, Vector2i(x, y), p, q]
	return ""
func noise(sz, s):
	var im = Image.create_empty(sz.x, sz.y, false, Image.FORMAT_RGBA8); var r = RandomNumberGenerator.new(); r.seed = s;
	for y in sz.y: for x in sz.x: if r.randf() < .6: im.set_pixel(x, y, Color.from_rgba8(r.randi() % 256, r.randi() % 256, r.randi() % 256))
	return im
func put(pr, f, l, im): var c = pr.frames[f].cels[l]; c.image.copy_from_custom(im); c.offset = Vector2i.ZERO; c.update_texture()
func warn(): var d = t.file_commands._warning_dialog; return d if is_instance_valid(d) and d.visible else null
func reopen(n): OpenSave.handle_loading_file(file(n)); await w(6); return Global.current_project
func rich():
	var pr = await fresh(Vector2i(20, 14)); var tl = Global.animation_timeline
	for i in 3: tl.add_frame(); await w(2)
	tl.on_add_layer_list_id_pressed(0); await w(2); tl.on_add_layer_list_id_pressed(0); await w(2)
	for f in 4: for l in 3: put(pr, f, l, noise(pr.size, f * 10 + l))
	pr.layers[1].visible = false; pr.layers[2].opacity = .5; pr.layers[2].blend_mode = BaseLayer.BlendModes.MULTIPLY; pr.layers[0].user_data = "" ; pr.frames[1].duration = 2.5; pr.frames[2].cels[2].opacity = .5
	# frames 3 and 4 are linked
	var set = {}; pr.layers[0].link_cel(pr.frames[2].cels[0], set); pr.layers[0].link_cel(pr.frames[3].cels[0], set); pr.frames[3].cels[0].set_content(pr.frames[2].cels[0].get_content(), pr.frames[2].cels[0].image_texture)
	pr.file.pixel_aspect_ratio = Vector2i(2, 1); pr.animation_tags.append(AnimationTag.new("run", Color.RED, 2, 3)); return pr
func cellmap(c):
	var d = {}
	for k in c.cells: if c.cells[k].index: d[k + Vector2i(c.offset) / 8] = [c.cells[k].index, c.cells[k].flip_h, c.cells[k].flip_v, c.cells[k].transpose]
	d.sort(); return d
func cyc(pr, n, e):
	if pr in Global.projects: Global.tabs.current_tab = Global.projects.find(pr)
	await w(5); var a = render(pr); await m.save_project(file(n + "." + e), pr); await w(4); if warn(): print("DBG asked ", warn().dialog_text.replace("\n", " | ")); warn().get_ok_button().pressed.emit(); await w(6)
	var q = pr
	for k in 3:
		q = await reopen(n + "." + e);
		if n == "tiles" and k == 0: a = render(q); var A = cellmap(pr.frames[0].cels[1]); var B = cellmap(q.frames[0].cels[1]); print("DBG cells ", A.size(), " ", B.size(), " off ", q.frames[0].cels[1].offset, " ", A.keys().slice(0, 3).map(func(k): return [k, A[k], B.get(k)]), " tiles ", ts_n(pr), " ", ts_n(q)); ok("cells", cellmap(q.frames[0].cels[1]) == cellmap(pr.frames[0].cels[1])); ok("not empty", a[0].get_used_rect() == Rect2i(16, 24, 144, 136))
		var s = same(a, render(q)); ok("%s.%s round %s %s colors %s" % [n, e, k, s, q.palettes.values().map(func(p): return [p.colors.size(), p.transparent_index])], s == ""); q.has_changed = true; await m.save_project(q.save_path, q); await w(3); ok("saved again", not q.has_changed)
	return q
func _ready():
	await start(); t = Global.top_menu_container; m = Global.control; U = ProjectSettings.globalize_path("user://sv"); DirAccess.make_dir_recursive_absolute(U)
	# indexed
	for ti in [-1, 0, 2]:
		var pr = await fresh(Vector2i(16, 16), true); if pr.color_mode != Project.INDEXED_MODE: pr.color_mode = Project.INDEXED_MODE
		var p = Palette.new("P", 4, 4); p.is_project_palette = true; for i in 9: p.add_color(Color.from_hsv(i / 9.0, .8, .9), i)
		p.transparent_index = ti; pr.palettes.clear(); pr.palettes["P"] = p; pr.project_current_palette_name = "P"; Palettes.select_palette("P"); await w(4)
		var im = Image.create_empty(16, 16, false, Image.FORMAT_R8); for y in 16: for x in 16: im.set_pixel(x, y, Color.from_rgba8((x + y) % 10, 0, 0))
		pr.frames[0].cels[0].image.copy_from_custom(Image.create_empty(16, 16, false, Image.FORMAT_RGBA8), true); pr.frames[0].cels[0].image.indices_image.copy_from(im); pr.frames[0].cels[0].image.convert_indexed_to_rgb(); pr.frames[0].cels[0].update_texture()
		for e in ["aseprite", "edg3"]:
			var q = await cyc(pr, "idx%s" % ti, e); ok("still indexed", q.is_indexed())
	# tilemap whose first tiles are empty, with more than 256 tiles
	var pr = await fresh(Vector2i(160, 160)); var ts = TileSetCustom.new(Vector2i(8, 8), "tiles"); var tl = LayerTileMap.new(pr, ts, "map"); pr.tilesets.append(ts); pr.add_layers([tl], PackedInt32Array([1]), [[tl.new_empty_cel()]]); await w(4); var cel = pr.frames[0].cels[1]
	for i in 300: ts.add_tile(noise(Vector2i(8, 8), i + 1), null, 0)
	for y in range(3, 20): for x in range(2, 20): var cell = cel.get_cell_at(Vector2i(x, y)); cel.set_index(cell, 1 + (x * 17 + y) % 299, false, x % 2 == 0, y % 3 == 0, x % 5 == 0)
	cel.update_texture(); await w(4); await cyc(pr, "tiles", "aseprite")
	done()
func ts_n(p): return p.tilesets.map(func(x): return x.tiles.size())
