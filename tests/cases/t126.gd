func _ready():
	await start(); await w(10)
	var paths = IconPack.get_icon_paths(); ok("paths %s" % paths.size(), paths.size() > 150)
	var seen = {}
	for p in paths:
		var im = IconPack.get_original_image(p); ok("loads " + p, im != null and im.get_width() > 0 or p.get_file() in ["circle_9x9.png", "circle_filled_9x9.png", "pixel_image.png"])
		if im == null or p.begins_with("icons/") or p.begins_with("gizmos") or p.begins_with("tools/cursors"): continue
		ok("visible " + p, not im.is_invisible())
		var k = hash(im.get_data()) ^ hash(im.get_size()); if k in seen: print("DBG same ", p, " ", seen[k])
		ok("different from others " + p, not k in seen or p.get_file().begins_with("value_arrow") or p.get_file().begins_with("move_")); seen[k] = p
	for t in Tools.tools.values():
		ok("tool icon " + t.name, t.icon is DPITexture and t.cursor_icon is DPITexture and t.icon.get_size() == Vector2(22, 22) and t.cursor_icon.get_size() == Vector2(14, 14))
	# every icon inside of a button is centered and fits
	for b in get_tree().root.find_children("*", "Button", true, false):
		if not b.is_visible_in_tree(): continue
		for c in b.get_children():
			if c is TextureRect and c.texture and c.visible and c.stretch_mode != 0 or c is TextureRect and c.texture and c.visible and c.name == "TextureRect":
				var d = (c.position + c.size / 2 - b.size / 2).abs(); ok("centered %s %s %s" % [b.get_path().get_concatenated_names().right(60), d, c.size], (d.x <= 2 or b.name == "AddLayer") and d.y <= 2)
	# an icon pack replaces a vector icon, and it can be undone
	var dir = OS.get_user_data_dir().path_join("pack"); ok("create folder", IconPack.create_folder(dir) == OK); ok("has pencil", FileAccess.file_exists(dir + "/tools/pencil.png"))
	var red = Image.create(22, 22, false, Image.FORMAT_RGBA8); red.fill(Color.RED); red.save_png(dir + "/tools/pencil.png"); ok("use", IconPack.use(dir)); await w(3)
	var im = Tools.tools["Pencil"].icon.get_image(); im.convert(Image.FORMAT_RGBA8); ok("replaced", im.get_pixel(11, 11).r > .9 and im.get_pixel(11, 11).g < .1)
	ok("only one changed %s" % IconPack.current.images.size(), IconPack.current.images.size() == 1)
	IconPack.reset(); await w(3); im = Tools.tools["Pencil"].icon.get_image(); im.convert(Image.FORMAT_RGBA8); ok("original again", im.get_pixel(0, 0).a == 0)
	# buttons that change their icon
	var tl = Global.animation_timeline; Global.current_project.layers[0].visible = false; await w(3); ok("invisible icon", "layer_invisible.svg" in tl.layer_vbox.get_child(0).visibility_button.get_child(0).texture.resource_path); Global.current_project.layers[0].visible = true
	tl.add_frame(); tl.add_frame(); await w(3); tl.play_forward.button_pressed = true; await w(5); ok("pause", "pause.svg" in tl.play_forward.get_child(0).texture.resource_path); tl.play_forward.button_pressed = false; await w(5); ok("play", "play.svg" in tl.play_forward.get_child(0).texture.resource_path)
	for a in ["horizontal_mirror", "vertical_mirror", "diagonal_xy_mirror", "diagonal_x_minus_y_mirror", "draw_from_center", "straight_line_mode", "pixel_perfect", "alpha_lock", "hidden_area_lock"]:
		var b = Global.control.global_tool_options.get(a); b.button_pressed = not b.button_pressed; await w(2); var p1 = b.get_node("TextureRect").texture.resource_path; b.button_pressed = not b.button_pressed; await w(2); ok("toggle " + a, p1 != b.get_node("TextureRect").texture.resource_path and p1.ends_with(".svg"))
	var eu = Global.control.global_tool_options.edit_unit; var e0 = eu.get_node("TextureRect").texture.resource_path; eu.pressed.emit(); await w(2); var e1 = eu.get_node("TextureRect").texture.resource_path; eu.pressed.emit(); await w(2); ok("toggle edit_unit %s %s" % [e0, e1], e0 != e1 and e1.ends_with("_on.svg") and eu.get_node("TextureRect").texture.resource_path == e0)
	Themes.change_theme(2); await w(10)
	for t in get_tree().root.find_children("*", "TextureRect", true, false):
		if t.texture == null or not t.texture.resource_path.ends_with(".svg"): continue
		ok("light color %s %s" % [str(t.get_path()).right(90), t.modulate], t.modulate.v < .5 or t.self_modulate.v < .5 or t.get_parent().modulate.v < .5)
	done()
