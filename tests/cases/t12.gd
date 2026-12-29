func _ready():
	await start()
	var t = Global.top_menu_container; var m = t.background_menu; var I = BackgroundMenu.Items
	m.id_pressed.emit(I.EXTRA_LIGHT); m.about_to_popup.emit();  ok("light", Global.checker_color_1 == Color.WHITE and m.is_item_checked(0)); await shot("bg")
	m.size_submenu.id_pressed.emit(I.SIZE_16); m.about_to_popup.emit(); ok("size", Global.checker_size == 16 and m.size_submenu.is_item_checked(1) and Global.config_cache.get_value("preferences", "checker_size") == 16)
	var pr = await fresh(Vector2i(8,6), true); var pal = Palettes.current_palette
	m.id_pressed.emit(I.TRANSPARENT_INDEX); ok("no index yet", Global.checker_color_1 == Color.WHITE)
	pal.set_transparent_index(5); await w(); ok("index %s" % Global.checker_color_1, Global.checker_color_1.is_equal_approx(pal.colors[5].color))
	pal.set_transparent_index(6); await w(); ok("index changes", Global.checker_color_2.is_equal_approx(pal.colors[6].color))
	await fresh(); ok("rgba project", Global.checker_color_1 == Color.WHITE)
	m.id_pressed.emit(I.CUSTOM); await w(5); ok("prefs", t.preferences_dialog.node.visible); await shot("prefs"); t.preferences_dialog.node.hide()
	m.id_pressed.emit(I.DEFAULT); m.about_to_popup.emit(); ok("default", Global.checker_size == 10 and Global.checker_color_1 == BackgroundMenu.DEFAULT_COLORS[0] and m.is_item_checked(m.get_item_index(I.CUSTOM)))
	done()
