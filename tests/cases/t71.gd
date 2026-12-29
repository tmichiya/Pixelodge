func demo():
	var pr = await fresh(Vector2i(48, 32)); pr.name = "sample"
	var im = Image.create(48, 32, false, Image.FORMAT_RGBA8); im.fill_rect(Rect2i(8, 8, 20, 12), Color("5b6ee1")); paint(im); Global.animation_timeline.add_frame(); await w(); Global.animation_timeline.on_add_layer_list_id_pressed(0); await w(3); Global.camera.fit_to_frame(pr.size); await w(5)
func _ready():
	await start(); get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1920, 1080); await w(20); await demo(); Tools.assign_tool("Pencil", MOUSE_BUTTON_LEFT); await w(10)
	var before = Global.theme_preset_index
	for i in Themes.themes.size():
		Global.theme_preset_index = i; await w(6); var t = Global.control.theme; var b = t.get_stylebox("normal", "Button"); ok("%s has the shapes" % Themes.themes[i].name, b.corner_radius_top_left == ThemeShapes.BUTTON_RADIUS and t.get_type_variation_base("IconButton") == &"Button")
		for pair in [["font_color", "normal"], ["font_pressed_color", "pressed"], ["font_hover_color", "hover"]]:
			var bsb = t.get_stylebox(pair[1], "Button"); var bg = bsb.bg_color if bsb is StyleBoxFlat else Color.TRANSPARENT; bg = t.get_stylebox("panel", "PanelContainer").bg_color.lerp(Color(bg, 1), bg.a); var fg = t.get_color(pair[0], "Button"); fg = bg.lerp(Color(fg, 1), fg.a); var L = func(c): c = c.srgb_to_linear(); return .2126 * c.r + .7152 * c.g + .0722 * c.b
			var r = (maxf(L.call(bg), L.call(fg)) + .05) / (minf(L.call(bg), L.call(fg)) + .05); print("DBG ", Themes.themes[i].name, " ", pair[1], " %.1f" % r); ok("contrast", r >= 2.9) # Caramel, a theme of Pixelorama, has 2.98
		if i in [2, 3, 7, 10]:
			Global.top_menu_container.new_image_dialog.popup(); await w(6); await shot("theme_%d" % i); Global.top_menu_container.new_image_dialog.node.hide(); await w()
	Global.theme_preset_index = before; await w(3); print("DBG font ", Global.font_size); ok("icon buttons", get_tree().get_nodes_in_group("UIButtons").filter(func(n): return n is Button and n.theme_type_variation == &"IconButton").size() > 30); done()
