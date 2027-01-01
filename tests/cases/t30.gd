func _ready():
	await start()
	var m = Global.top_menu_container.project_menu; var R = Color.RED; var B = Color.BLUE
	var pr = await fresh(Vector2i(10, 8)); paint(dots({Vector2i(4,3): R, Vector2i(5,3): B}, Vector2i(10,8)))
	await sel(Rect2i(4,3,2,1)); await p(m, "Scale..."); var d = m.find_children("*", "ConfirmationDialog", true, false).filter(func(x): return x is ScaleDialog)[0]
	d.width_slider.value = 300; ok("ratio", d.height_slider.value == 300); ok("label " + d.size_label.text, d.size_label.text == "2×1 → 6×3"); await shot("scale"); d.get_ok_button().pressed.emit(); await w(4)
	Global.transform_content_confirmed.emit(); await w(); ok("scaled", at(2,2) == R and at(4,4) == R and at(5,2) == B and at(7,4) == B and at(8,3).a == 0 and pr.size == Vector2i(10,8)); await undo(); ok("undo", at(4,3) == R and at(2,2).a == 0)
	await p(m, "Scale..."); d.ratio_button.button_pressed = false; d.width_slider.value = 200; ok("free ratio", d.height_slider.value == 100); d.interpolation_button.select(1); d.get_ok_button().pressed.emit(); await w(4); Global.transform_content_confirmed.emit(); await w(); var c = at(4,3); ok("bilinear mixes %s" % c, c.r > .1 and c.b > .1); await undo()
	await p(m, "Enlarge to 2x"); Global.transform_content_confirmed.emit(); await w(); ok("2x", at(3,3) == R and at(6,4) == B or at(3,2) == R); await undo(); await p(Global.top_menu_container.select_menu, "Deselect")
	await p(m, "Scale..."); d.ratio_button.button_pressed = true; d.interpolation_button.select(0); d.width_slider.value = 150; d.get_ok_button().pressed.emit(); await w(4); ok("canvas %s" % pr.size, pr.size == Vector2i(15, 12)); await undo(); ok("undo canvas", pr.size == Vector2i(10, 8))
	pr = await fresh(Vector2i(8, 6), true); paint(dots({Vector2i(2,2): Color.WHITE, Vector2i(3,2): Color.BLACK})); await sel(Rect2i(2,2,2,1)); ImageCommands.scale_to(Vector2i(4,1), 1); Global.transform_content_confirmed.emit(); await w(); var used = {}; for i in 4: used[at(1 + i, 2)] = 1
	var pal = Palettes.current_palette.colors.values().map(func(s): return s.color.to_rgba32()); ok("indexed stays in palette %s" % used.size(), used.size() >= 2 and used.keys().all(func(x): return x.to_rgba32() in pal))
	done()
