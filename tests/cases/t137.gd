var pp; var pg
func setpal(cols, w_ := 8, h := 4):
	var p = Palettes.current_palette; var r = PaletteEditor.create_result(p); r.colors = {} as Dictionary[int, Palette.PaletteColor]; r.width = w_; r.height = h
	for i in cols: r.colors[i] = Palette.PaletteColor.new(cols[i], i)
	Palettes.editor.apply("x", r); pg.selected_indices = []; await w(3)
func col(i): var c = Palettes.current_palette.get_color(i); return "-" if c == null else c.to_html(false)
func err():
	var v = Global.error_dialog.visible; Global.error_dialog.hide(); return v
func ver(): return Global.current_project.undo_redo.get_version()
func _ready():
	await start(); pp = Global.top_menu_container.palette_panel; pg = pp.palette_grid; await fresh(); await w(10); await shot("g0")
	ok("buttons", pp.gradient_button.is_visible_in_tree() and pp.gradient_button.size.x >= 24 and pp.gradient_button.size.y >= 24 and pp.gradient_list_button.size.x >= 20); print("TIP ", pp.gradient_button.tooltip_text)
	ok("first rgb", pp._gradient_mode == 0 and pp.gradient_menu.is_item_checked(0))
	# selection
	await setpal({0: Color.BLACK, 4: Color.WHITE, 8: Color.RED, 24: Color.BLUE}); var v = ver()
	pg.select_range(0, 4); pp.gradient_button.pressed.emit(); await w(); ok("rgb " + col(2), col(2) == "808080" or col(2) == "7f7f7f"); ok("one step", ver() == v + 1); ok("kept selection", pg.selected_indices.size() == 5); await shot("g1")
	await undo(); ok("undo", col(2) == "-")
	pg.select_range(8, 24); pp.gradient_menu.id_pressed.emit(2); await w(); ok("column oklab " + col(16), col(16) != "-" and col(9) == "-" and col(23) == "-"); ok("remembered", pp._gradient_mode == 2 and Global.config_cache.get_value("palettes", "gradient_mode") == 2 and pp.gradient_menu.is_item_checked(2) and pp.context_menu.gradient_menu.is_item_checked(2) and not pp.gradient_menu.is_item_checked(0)); ok("tip", "Oklab" in pp.gradient_button.tooltip_text)
	var ok16 = col(16); await undo(); pg.selected_indices = PackedInt32Array(); pg.select_range(8, 24); pp.gradient_button.pressed.emit(); await w(); ok("button uses last", col(16) == ok16)
	# main to secondary
	await setpal({0: Color.BLACK, 4: Color.WHITE, 8: Color.RED, 24: Color.BLUE}); Palettes.current_palette_select_color(1, 0); Palettes.current_palette_select_color(2, 4); await w(); ok("sel %s %s" % [Palettes.left_selected_color, Palettes.right_selected_color], Palettes.left_selected_color == 0 and Palettes.right_selected_color == 4); pp.create_gradient(0); await w(); ok("main to secondary", col(1) != "-" and col(5) == "-" and Tools.get_assigned_color(1) == Color.BLACK)
	await setpal({0: Color.BLACK, 4: Color.WHITE, 8: Color.RED, 24: Color.BLUE}); Palettes.current_palette_select_color(1, 24); Palettes.current_palette_select_color(2, 8); await w(); pp.create_gradient(0); await w(); ok("column upwards", col(16) in ["800080", "7f007f"] and col(17) == "-" and col(8) == "ff0000" and col(24) == "0000ff")
	pg.select_range(9, 11); v = ver(); pp.create_gradient(1); await w(); ok("error for empty ends", err() and ver() == v); pg.selected_indices = PackedInt32Array([0]); pp.create_gradient(1); await w(); ok("error single", err() and ver() == v)
	# four corners
	var base = {1: Color.RED, 4: Color.YELLOW, 17: Color.BLUE, 20: Color.WHITE, 10: Color.GREEN, 13: Color.PINK}
	await setpal(base); v = ver(); pg.select_range(1, 20); pp.gradient_menu.id_pressed.emit(11); await w(); ok("corners", col(1) == "ff0000" and col(4) == "ffff00" and col(17) == "0000ff" and col(20) == "ffffff" and range(1, 21).all(func(i): return (col(i) != "-") == (i % 8 in [1, 2, 3, 4] or i == 13)) and col(13) == Color.PINK.to_html(false)); ok("one step", ver() == v + 1); ok("rect selected", pg.selected_indices.size() == 12); await shot("g2")
	var mid = Palettes.current_palette.get_color(9); var e1 = PaletteColorTools.create_gradient(2, Color.RED, Color.BLUE, 3)[1]; ok("edge is a gradient", mid.is_equal_approx(e1))
	await undo(); ok("undo corners", col(2) == "-" and col(10) == Color.GREEN.to_html(false))
	pg.selected_indices = PackedInt32Array([20, 1, 4, 17]); pp.mix_corner_colors(); await w(); ok("ctrl corners", col(11) != "-" and col(12) != "-" and col(5) == "-")
	await setpal({4: Color.RED, 1: Color.YELLOW, 17: Color.BLUE, 20: Color.WHITE}); pg.select_range(4, 17); pp.mix_corner_colors(); await w(); ok("other diagonal", col(11) != "-" and col(5) == "-" and col(4) == "ff0000")
	await setpal({0: Color.RED, 7: Color.YELLOW, 24: Color.BLUE, 31: Color.WHITE}); pg.select_range(0, 31); pp.mix_corner_colors(); await w(); ok("all", range(32).all(func(i): return col(i) != "-")); await shot("g3")
	v = ver(); pg.select_range(0, 5); pp.mix_corner_colors(); await w(); ok("row is an error", err() and ver() == v); pg.select_range(0, 9); pp.mix_corner_colors(); await w(); ok("2x2 is an error", err() and ver() == v)
	await setpal({0: Color.RED, 31: Color.WHITE}); v = ver(); pg.select_range(0, 31); pp.mix_corner_colors(); await w(); ok("empty corners", err() and ver() == v)
	# shades
	for c in [Color.RED, Color.BLACK, Color.WHITE, Color.GRAY, Color("3a7d44"), Color("f0c080"), Color(.2, .4, .9, .5)]:
		for n in range(3, 16):
			var s = PaletteColorTools.create_shades(c, n, .5, 40); var good = s.size() == n and s[PaletteColorTools.get_original_shade_index(n)] == c
			for i in n: good = good and is_finite(s[i].r) and is_equal_approx(s[i].a, c.a) and (i == 0 or s[i].ok_hsl_l >= s[i - 1].ok_hsl_l - .02) and (c.s > 0 or s[i].s < .02)
			if not good: ok("shades %s %s %s" % [c, n, s], false)
	var s0 = PaletteColorTools.create_shades(Color("3a7d44"), 7, .5, 0); ok("no shift", s0.size() == 7 and range(7).all(func(i): return absf(angle_difference(s0[i].ok_hsl_h * TAU, Color("3a7d44").ok_hsl_h * TAU)) < .06))
	var s4 = PaletteColorTools.create_shades(Color("3a7d44"), 7, .5, 40);
	var h = func(c): return rad_to_deg(c.ok_hsl_h * TAU)
	print("HUES ", Array(s4).map(h)); ok("shift", h.call(s4[0]) > h.call(s4[3]) + 30 and h.call(s4[6]) < h.call(s4[3]) - 20 and h.call(s4[6]) > 105)
	var sb = PaletteColorTools.create_shades(Color("3a7d44"), 7, 0, 0); ok("range 0", range(7).all(func(i): return absi(sb[i].g8 - 0x7d) <= 2))
	await setpal({0: Color("3a7d44"), 1: Color.RED, 9: Color.BLUE}); pg.selected_indices = PackedInt32Array([0]); pp.gradient_menu.id_pressed.emit(10); await w(10); var d = pp.shades_dialog; ok("dialog", d.visible and d.color == Color("3a7d44") and d.preview.colors.size() == 7 and d.preview.framed_index == 3); print("DLG ", d.size, d.title); d.get_texture().get_image().save_png("user://shot_dlg.png") if not d.is_embedded() else null; await shot("g4")
	d.count_slider.value = 5; await w(); ok("live", d.preview.colors.size() == 5); d.range_slider.value = 80; await w(); var want = d.preview.colors.duplicate(); v = ver(); d.get_ok_button().pressed.emit(); await w(5); ok("added in a row", ver() == v + 1 and range(5).all(func(i): return col(2 + i) == want[i].to_html(false)) and not d.visible); await shot("g5")
	await undo(); ok("undo shades", col(2) == "-")
	pp.context_menu.open(1, PackedInt32Array()); await w(5); await shot("ctx"); ok("ctx items", pp.context_menu.item_count == 9); pp.context_menu.hide(); pp.context_menu.gradient_menu.id_pressed.emit(10); await w(5); ok("clicked color", d.color == Color.RED); d.get_cancel_button().pressed.emit(); await w(5); ok("cancel", not d.visible and col(2) == "-")
	pg.selected_indices = PackedInt32Array(); Tools.assign_color(Color("123456"), 1); pp.gradient_menu.id_pressed.emit(10); await w(5); ok("chosen color", d.color == Color("123456")); d.hide(); await w(3)
	var full = {}; for i in 32: full[i] = Color.from_hsv(i / 32.0, 1, 1)
	await setpal(full); ok("grows", Palettes.editor.add_colors(PackedColorArray([Color.RED, Color.BLUE])) == 32 and Palettes.current_palette.height == 5); await undo(); ok("shrinks", Palettes.current_palette.height == 4)
	await setpal({0: Color.RED}, 4, 2); ok("longer than a row", Palettes.editor.add_colors(PackedColorArray([Color.RED, Color.BLUE, Color.GREEN, Color.WHITE, Color.BLACK])) == 4 and col(8) == "000000"); await setpal({}, 4, 2); ok("empty", Palettes.editor.add_colors(PackedColorArray([Color.RED])) == 0)
	# popup of the arrow
	await setpal(base); var b = pp.gradient_list_button; b.pressed.emit(); await w(5); ok("popup", pp.gradient_menu.visible); await shot("menu"); pp.gradient_menu.hide(); await w(3); ok("released", not b.button_pressed)
	var sub = pp.sort_button_popup; ok("old menu stays", range(sub.item_count).any(func(i): return sub.get_item_text(i) == "Create Gradient"))
	# gradient map
	var gm = load("res://src/UI/Dialogs/ImageEffects/GradientMapDialog.tscn").instantiate(); Global.control.add_child(gm); pg.selected_indices = PackedInt32Array([1, 4, 17]); gm.popup_centered_clamped(); await w(8); ok("gm on", not gm.palette_button.disabled); gm.palette_button.pressed.emit(); await w(5); ok("gm colors %s %s" % [gm.gradient_edit.gradient.offsets, gm.gradient_edit.gradient.colors.size()], gm.gradient_edit.gradient.colors == PackedColorArray([Color.RED, Color.YELLOW, Color.BLUE]) and gm.gradient_edit.gradient.offsets == PackedFloat32Array([0, .5, 1]) and gm.gradient_edit.get_sorted_cursors().size() == 3); await w(10)
	if not gm.is_embedded(): gm.get_texture().get_image().save_png("user://shot_gm.png")
	await shot("gm2"); gm.hide(); await w(3); pg.selected_indices = PackedInt32Array([1]); gm.popup_centered_clamped(); await w(5); ok("gm off", gm.palette_button.disabled); gm.hide()
	# indexed
	await fresh(Vector2i(8, 6), true); await setpal({0: Color.BLACK, 1: Color.RED, 5: Color.WHITE}); pg.select_range(1, 5); v = ver(); pp.create_gradient(0); await w(); ok("indexed", ver() == v + 1 and col(3) != "-"); ok("indexed shades", Palettes.editor.add_colors(PackedColorArray([Color.RED, Color.BLUE, Color.GREEN])) == 8); await undo(); await undo(); ok("indexed undo", col(3) == "-" and col(8) == "-")
	pp.create_gradient(0); Global.set_locale("en_US"); await w(5); ok("english " + pp.gradient_button.tooltip_text, pp.gradient_button.tooltip_text.begins_with("RGB gradient")); await shot("en"); Global.set_locale("ja_JP")
	done()
