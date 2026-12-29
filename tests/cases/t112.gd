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
	await begin(); var pr = await fresh(Vector2i(16, 16)); put(pr, 0, 0, noise(pr.size, 5)); var item = func(id): t.file_menu_id_pressed(id)
	await m.save_project(file("a.edg3"), pr)
	# a copy
	SaveFormats.set_last_format("aseprite"); pr.has_changed = true; item.call(Global.FileMenu.SAVE_COPY); await w(6); var c = t.file_commands._copy_dialog; c.current_dir = U; ok("copy dialog " + filt(c) + c.current_file, ".aseprite" in filt(c) and c.current_file.ends_with(".aseprite")); await typed(c, "copy.aseprite"); ok("copy", FileAccess.file_exists(file("copy.aseprite")) and pr.save_path == file("a.edg3") and pr.has_changed)
	item.call(Global.FileMenu.SAVE_COPY); await w(6); c.current_dir = U; await typed(c, "copy2.pxo"); ok("copy as pxo", FileAccess.file_exists(file("copy2.pxo")) and pr.save_path == file("a.edg3"))
	pr.layers[0].mask_mode = BaseLayer.MaskModes.SHOW; item.call(Global.FileMenu.SAVE_COPY); await w(6); c.current_dir = U; await typed(c, "copy3.aseprite"); await w(4); ok("copy asks", warn() != null and not FileAccess.file_exists(file("copy3.aseprite"))); warn()._pxo_button.pressed.emit(); await w(8); ok("copy dialog again", c.visible and ".pxo" in filt(c)); c.hide(); await w(3); pr.layers[0].mask_mode = BaseLayer.MaskModes.NONE
	# the export menu
	var texts = range(t.export_submenu.item_count).map(func(i): return t.export_submenu.get_item_text(i)); ok("no EDGE3 export %s" % [texts], not texts.any(func(x): return "EDGE3" in x or "EDG" in x))
	# saving all files
	await m.save_project(file("a.edg3"), pr); var p2 = await fresh(Vector2i(8, 8)); await m.save_project(file("b.aseprite"), p2); var p3 = await fresh(Vector2i(8, 8)); await m.save_project(file("c.pxo"), p3)
	for p in [pr, p2, p3]: p.has_changed = true
	p2.layers[0].clipping_mask = true; ok("tab dots", Global.tabs.get_tab_title(Global.projects.find(pr)).contains("*") or Global.tabs.get_tab_title(Global.projects.find(pr)) != "a"); print("DBG tab ", Global.tabs.get_tab_title(Global.projects.find(pr)))
	item.call(Global.FileMenu.SAVE_ALL); await w(10); ok("save all asks for one", warn() != null and Global.current_project == p2 and not pr.has_changed and p3.has_changed); warn().get_ok_button().pressed.emit(); await w(12); ok("all saved %s" % [[pr, p2, p3].map(func(p): return p.has_changed)], not pr.has_changed and not p2.has_changed and not p3.has_changed and Global.current_project == p3)
	# backups
	OpenSave._on_Autosave_timeout(); await w(3); var bk = pr.backup_path; var z = ZIPReader.new(); ok("backup is pxo", z.open(bk) == OK and "data.json" in z.get_files()); z.close(); ok("path is kept", pr.save_path == file("a.edg3"))
	# recent files
	ok("recent %s" % [t.recent_projects], file("a.edg3") in t.recent_projects and file("b.aseprite") in t.recent_projects)
	# contents that could not be read
	var by = FileAccess.get_file_as_bytes(file("b.aseprite")); var sl = PackedByteArray(); sl.resize(6 + 12 + 2 + 1 + 20); sl.encode_u32(0, sl.size()); sl.encode_u16(4, 0x2022); sl.encode_u32(6, 1); sl.encode_u16(18, 1); sl[20] = 65; var fs = by.decode_u32(128); var ins = 128 + fs; by = by.slice(0, ins) + sl + by.slice(ins); by.encode_u32(0, by.size()); by.encode_u32(128, fs + sl.size()); by.encode_u32(128 + 12, by.decode_u32(140) + 1)
	var fa = FileAccess.open(file("slice.aseprite"), FileAccess.WRITE); fa.store_buffer(by); fa.close(); var q = await reopen("slice.aseprite"); ok("unread %s" % [q.file.unread_contents], q.file.unread_contents == PackedStringArray(["Slices"])); q.has_changed = true; item.call(Global.FileMenu.SAVE); await w(8); ok("asks before removing them", warn() != null); print("DBG ", warn().dialog_text); await shot("warn_unread"); warn().hide(); warn(); t.file_commands._warning_dialog.answered.emit(0); await w(5); ok("kept", FileAccess.get_file_as_bytes(file("slice.aseprite")) == by); q.has_changed = false
	# leaving
	pr.has_changed = true; p2.has_changed = true; p2.frames[0].user_data = "x"; m.show_quit_dialog(); await w(5); ok("quit dialog", m.quit_and_save_dialog.visible and "a" in m.quit_and_save_dialog.dialog_text); m.quit_and_save_dialog.get_ok_button().pressed.emit(); await w(10); ok("saved to its own path", not pr.has_changed and not dlg().visible and m.quit_and_save_dialog.visible and p2.has_changed)
	m.quit_and_save_dialog.get_ok_button().pressed.emit(); await w(10); ok("asks while leaving", warn() != null); warn().get_cancel_button().pressed.emit(); warn(); t.file_commands._warning_dialog.hide(); await w(12); ok("does not quit after canceling", m.modulate != Color(.5, .5, .5) and p2.has_changed and not m.quit_and_save_dialog.visible and t.can_save)
	done()
