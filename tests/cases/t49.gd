func _ready():
	await start(); var t = Global.top_menu_container; var pr = await fresh(Vector2i(16, 16)); t.preferences_dialog.popup(); await w(5); var d = t.preferences_dialog.node; var s = d.find_child("ShrinkSlider", true, false)
	ok("percent", s.value == 100 and s.suffix == "%" and s.step == 5); await shot("scale")
	for v in [115, 130, 85, 175, 100]:
		s.value = v; d._on_shrink_apply_button_pressed(); await w(6)
		ok("%s applied" % v, is_equal_approx(get_window().content_scale_factor, v / 100.0) and Global.config_cache.get_value("preferences", "display_scale_percent") == v)
		var real = Vector2(DisplayServer.mouse_get_position() - DisplayServer.window_get_position(0)); var c = Global.canvas; var vp = Global.main_viewport
		var back = (vp.get_global_transform() * (c.get_viewport().canvas_transform * (c.get_global_transform() * c.get_local_mouse_position()))) * get_window().content_scale_factor
		ok("%s canvas pointer error %s" % [v, back - real], back.distance_to(real) < 1.5)
	d._on_shrink_apply_button_pressed(); d.hide()
	Global.set("shrink", 1.25); ok("old setting", Global.display_scale_percent == 125); done()
