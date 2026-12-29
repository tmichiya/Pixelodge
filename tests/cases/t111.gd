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
func dlg(): return m.save_sprite_dialog
func begin(): await start(); t = Global.top_menu_container; m = Global.control; U = ProjectSettings.globalize_path("user://sv"); DirAccess.make_dir_recursive_absolute(U); for f in DirAccess.get_files_at(U): rm(f)
func typed(d, name, enter = true):
	var le = d.get_line_edit(); le.text = name; le.text_changed.emit(name)
	if enter: le.text_submitted.emit(name)
	await w(6)
func filt(d): var b = SaveFormats._get_filter_button(d); return b.get_item_text(b.selected)
func sums(n): return FileAccess.get_md5(file(n))
func _ready():
	await begin(); var pr = await fresh(Vector2i(16, 16)); put(pr, 0, 0, noise(pr.size, 5)); pr.has_changed = true; var item = func(id): t.file_menu_id_pressed(id)
	# the types in the dialog
	item.call(Global.FileMenu.SAVE_AS); await w(6); var d = dlg(); d.current_dir = U; ok("dialog", d.visible); ok("starts with pxo " + filt(d) + d.current_file, ".pxo" in filt(d) and d.current_file.ends_with(".pxo")); await shot("save_dialog")
	var b = SaveFormats._get_filter_button(d); for e in [".edg3", ".aseprite", ".pxo", ".edg3"]:
		for i in b.item_count: if b.get_item_text(i).ends_with("(*%s)" % e): b.select(i); b.item_selected.emit(i)
		await w(2); ok("name follows the type " + d.current_file, d.current_file.ends_with(e) and d.current_file.count(".") == 1)
	await typed(d, "one.aseprite", false); ok("type follows the name " + filt(d), ".aseprite" in filt(d)); await typed(d, "one.aseprite"); ok("typed extension " + pr.save_path, pr.save_path == file("one.aseprite") and not pr.has_changed and not d.visible)
	item.call(Global.FileMenu.SAVE_AS); await w(6); d.current_dir = U; ok("starts with the last one " + filt(d) + d.current_file, ".aseprite" in filt(d) and d.current_file == "one.aseprite"); await typed(d, "two"); ok("without extension " + pr.save_path, pr.save_path == file("two.aseprite") and pr.name == "two")
	item.call(Global.FileMenu.SAVE_AS); await w(6); d.canceled.emit(); d.hide(); await w(4); ok("canceled", pr.save_path == file("two.aseprite") and t.can_save)
	for n in [["x.edg3.pxo", "pxo", "x.edg3"], ["x.PXO", "edg3", "x.PXO"], ["x", "edg3", "x.edg3"], ["a.b", "pxo", "a.b.pxo"], ["x.ase.aseprite", "aseprite", "x.ase"]]: ok("fix " + n[0], SaveFormats.fix_path(n[0], n[1]) == n[2])
	# what would be lost
	pr.layers[0].clipping_mask = true; pr.palettes["B"] = Palette.new("B", 4, 4); pr.file.create_asset(); await w(3); pr = Global.current_project; ok("losses %s" % [SaveFormats.find_losses(pr.file, "aseprite")], SaveFormats.find_losses(pr.file, "aseprite").size() >= 2); ok("edg3 keeps them %s" % [SaveFormats.find_losses(pr.file, "edg3")], SaveFormats.find_losses(pr.file, "edg3").is_empty())
	pr = pr.file.assets[0]; pr.file.set_active_asset(pr); await w(3); pr.has_changed = true; var old = sums("two.aseprite")
	item.call(Global.FileMenu.SAVE); await w(8); var q = warn(); ok("asks", q != null); if q == null: done(); return
	print("DBG ", q.dialog_text); await shot("warning"); ok("nothing saved yet", sums("two.aseprite") == old and pr.has_changed); q.get_cancel_button().pressed.emit(); q.hide(); await w(8); ok("cancel keeps the file", sums("two.aseprite") == old and pr.has_changed and warn() == null and t.can_save)
	item.call(Global.FileMenu.SAVE); await w(8); warn()._pxo_button.pressed.emit(); await w(8); ok("asks for a pxo path " + filt(d) + d.current_file, d.visible and ".pxo" in filt(d) and d.current_file == "two.pxo"); d.current_dir = U; await typed(d, "two.pxo"); ok("saved as pxo", pr.save_path == file("two.pxo") and FileAccess.file_exists(file("two.pxo")) and sums("two.aseprite") == old)
	pr.has_changed = true; m.save_project(file("three.aseprite"), pr); await w(8); warn().get_ok_button().pressed.emit(); await w(8); ok("saved anyway", pr.save_path == file("three.aseprite") and not pr.has_changed)
	pr.has_changed = true; item.call(Global.FileMenu.SAVE); await w(5); ok("does not ask twice", warn() == null and not pr.has_changed)
	pr.guides.clear(); pr.reference_images.clear(); pr.frames[0].user_data = "note"; pr.has_changed = true; item.call(Global.FileMenu.SAVE); await w(8); ok("asks about something new", warn() != null); warn().get_ok_button().pressed.emit(); await w(8); ok("saved", not pr.has_changed)
	# a file that cannot be replaced
	var good = sums("three.aseprite"); var lock = FileAccess.open(file("three.aseprite") + "1", FileAccess.WRITE) ; lock = null; DirAccess.remove_absolute(file("three.aseprite1")); DirAccess.make_dir_absolute(file("three.aseprite1")); pr.has_changed = true; item.call(Global.FileMenu.SAVE); await w(8)
	ok("error is shown", Global.error_dialog.visible); ok("the old file is kept", sums("three.aseprite") == good and pr.has_changed); Global.error_dialog.hide(); DirAccess.remove_absolute(file("three.aseprite1")); await w(3)
	pr.save_path = ""; m.save_project(file("gone/x.edg3"), pr); await w(6)
	if warn(): warn().get_ok_button().pressed.emit(); await w(8)
	ok("missing folder", pr.has_changed and pr.save_path == "" and Global.error_dialog.visible)
	Global.error_dialog.hide(); OpenSave.save_pxo_file(file("p.pxo"), true, pr); good = sums("p.pxo"); DirAccess.make_dir_absolute(file("p.pxo1")); ok("pxo fails", not OpenSave.save_pxo_file(file("p.pxo"), false, pr) and sums("p.pxo") == good and pr.has_changed and pr.save_path == ""); DirAccess.remove_absolute(file("p.pxo1")); Global.error_dialog.hide()
	done()
