# the real mouse can not be read on the desktop of the tests, so the pointer is moved with an event
const PROBE = "extends Node2D\nvar at\nfunc _input(e): if e is InputEventMouseMotion: at = get_parent().make_input_local(e).position"
func _ready():
	var code = GDScript.new(); code.source_code = PROBE; code.reload(); var probe = Node2D.new(); probe.set_script(code)
	await start(); Global.canvas.add_child(probe); var t = Global.top_menu_container; var pr = await fresh(Vector2i(16, 16)); t.preferences_dialog.popup(); await w(5); var d = t.preferences_dialog.node; var s = d.find_child("ShrinkSlider", true, false)
	ok("percent", s.value == 100 and s.suffix == "%" and s.step == 1); await shot("scale")
	for v in [115, 131, 85, 177, 100]:
		s.value = v; d._on_shrink_apply_button_pressed(); await w(6)
		ok("%s applied" % v, is_equal_approx(get_window().content_scale_factor, DisplayScale.get_sharp(v / 100.0)) and Global.config_cache.get_value("preferences", "display_scale_percent") == v)
		var c = Global.canvas; var vp = Global.main_viewport; var real = ((vp.get_global_rect().get_center() + Vector2(31, 17)) * get_window().content_scale_factor).round()
		probe.at = Vector2.INF; var e = InputEventMouseMotion.new(); e.position = real; e.global_position = real; e.relative = Vector2.ONE; d.hide(); await w(2); get_window().push_input(e); await w(2)
		var back = (vp.get_global_transform() * (c.get_viewport().canvas_transform * (c.get_global_transform() * probe.at))) * get_window().content_scale_factor
		ok("%s canvas pointer error %s" % [v, back - real], back.distance_to(real) < 1.5)
	probe.free(); d._on_shrink_apply_button_pressed(); d.hide()
	Global.set("shrink", 1.25); ok("old setting", Global.display_scale_percent == 125); done()
