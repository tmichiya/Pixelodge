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
func _ready():
	await start(); t = Global.top_menu_container; m = Global.control; U = ProjectSettings.globalize_path("user://sv"); DirAccess.make_dir_recursive_absolute(U)
	for f in DirAccess.get_files_at(U): rm(f)
	var pr = await rich(); var before = render(pr); var secs = pr.frames.map(func(f): return snappedf(f.get_duration_in_seconds(pr.fps), .01))
	for e in ["pxo", "edg3", "aseprite", "ase"]:
		pr.has_changed = true; ok(e + " losses %s" % [SaveFormats.find_losses(pr.file, SaveFormats.get_format("a." + e))], SaveFormats.find_losses(pr.file, SaveFormats.get_format("a." + e)).is_empty())
		ok(e + " saved", await m.save_project(file("pic." + e), pr)); ok(e + " state", pr.name == "pic" and pr.save_path == file("pic." + e) and not pr.has_changed and get_window().title.begins_with("pic -") and t.recent_projects[-1] == file("pic." + e) and Global.tabs.get_tab_title(Global.tabs.current_tab) == "pic" and warn() == null)
		var item = t.file_menu.get_item_text(t.file_menu.get_item_index(Global.FileMenu.SAVE)); ok(e + " menu " + item, item.ends_with("pic." + e)); ok("no temporary file", not FileAccess.file_exists(file("pic." + e + "1")))
		var q = await reopen("pic." + e); ok(e + " same picture " + same(before, render(q)), same(before, render(q)) == ""); ok(e + " path " + q.save_path, q != pr and q.save_path == file("pic." + e) and not q.has_changed and not q.was_exported and q.name == "pic")
		ok(e + " times", q.frames.map(func(f): return snappedf(f.get_duration_in_seconds(q.fps), .01)) == secs); ok(e + " details %s" % [q.layers.map(func(l): return [l.name, l.visible, l.locked, l.opacity])], q.layers.size() == 3 and not q.layers[1].visible and not q.layers.any(func(l): return l.locked) and q.file.pixel_aspect_ratio == Vector2i(2, 1) and q.animation_tags[0].name == "run")
		# edit and overwrite, several times
		for k in 3:
			q.frames[0].cels[0].image.set_pixel(k, 0, Color.RED); q.has_changed = true; var im = render(q); t.file_menu_id_pressed(Global.FileMenu.SAVE); await w(3); ok(e + " overwritten", not q.has_changed and q.save_path == file("pic." + e) and warn() == null)
			var q2 = await reopen("pic." + e); ok(e + " still the same %s %s" % [k, same(im, render(q2))], same(im, render(q2)) == ""); q = q2
	done()
