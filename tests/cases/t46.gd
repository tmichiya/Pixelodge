func _ready():
	await start(); var t = Global.top_menu_container; var m = t.grid_submenu.get_children().filter(func(c): return c is GridPresetsMenu)[0]
	var G = Global.grids[0]; G.grid_size = Vector2i(8, 8); G.grid_color = Color.RED
	GridPresetsMenu.save_preset("B = 8"); GridPresetsMenu.save_preset(""); ok("names", GridPresetsMenu.get_preset_names() == PackedStringArray(["B  8"])); m.about_to_popup.emit(); ok("checked", m.is_item_checked(0) and m.get_item_text(0) == "B  8")
	t.preferences_dialog.popup(); await w(5); var g = t.preferences_dialog.node.grid_options; t.preferences_dialog.node.hide()
	Global.update_grids({0: {"grid_size": Vector2i(16, 16), "grid_type": Global.GridTypes.ISOMETRIC, "is_pixelated": true, "y_separated": true}, 1: {"grid_size": Vector2i(32, 32), "grid_color": Color.BLUE}}); await w()
	GridPresetsMenu.save_preset("A 16"); m.about_to_popup.emit(); ok("order and check", m.get_item_text(0) == "A 16" and m.is_item_checked(0) and not m.is_item_checked(1))
	m.id_pressed.emit(1); await w(3); ok("apply 1 grid", Global.grids.size() == 1 and Global.grids[0].grid_size == Vector2i(8, 8) and Global.grids[0].grid_color == Color.RED); ok("ui 1", g.grids_select_container.get_child_count() == 1 and g.get_node("GridSizeValue").value == Vector2(8, 8) and g.grids_count_slider.value == 1)
	m.id_pressed.emit(0); await w(3); ok("apply 2 grids", Global.grids.size() == 2 and Global.grids[1].grid_size == Vector2i(32, 32) and "y_separated" in Global.grids[0].special_flags); ok("ui 2", g.grids_select_container.get_child_count() == 2 and g.grids_count_slider.value == 2)
	g.get_node("GridSizeValue").value = Vector2(5, 5); await w(); ok("preset not changed by the preferences", Global.grids[0].grid_size == Vector2i(5, 5) and Global.config_cache.get_value("grid_presets", "A 16")[0]["grid_size"] == Vector2i(16, 16)); m.about_to_popup.emit(); ok("unchecked", not m.is_item_checked(0))
	m.id_pressed.emit(m.SAVE_ID); await w(3); var d = m.get_children().filter(func(c): return c is ConfirmationDialog)[0]; d.find_children("*", "LineEdit", true, false)[0].text = "C"; d.confirmed.emit(); d.hide(); await w(3); ok("dialog", "C" in GridPresetsMenu.get_preset_names())
	var c = ConfigFile.new(); c.load(Global.CONFIG_PATH); ok("on disk", c.get_section_keys("grid_presets").size() == 3)
	for n in GridPresetsMenu.get_preset_names(): GridPresetsMenu.delete_preset(n)
	m.about_to_popup.emit(); ok("deleted", m.item_count == 2 and m.is_item_disabled(1))
	done()
