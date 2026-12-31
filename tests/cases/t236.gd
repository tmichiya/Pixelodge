# the scales of the interface with which the text is a whole number of pixels
func shape_count(size, scale): # different shapes of the same letter at different places
	var views = []; var shapes = {}
	for i in 16:
		var v = SubViewport.new(); v.size = Vector2i(40, 40); v.render_target_update_mode = SubViewport.UPDATE_ONCE; v.canvas_item_default_texture_filter = 0; v.oversampling_override = scale; add_child(v)
		v.canvas_transform = Transform2D(0, Vector2(scale, scale), 0, Vector2(4 + i / 16.0 + .01, 3 + (i * 5 % 16) / 16.0 + .01)); var bg = ColorRect.new(); bg.color = Color.BLACK; bg.position = Vector2(-20, -20); bg.size = Vector2(99, 99); v.add_child(bg)
		var l = Label.new(); l.text = "E"; l.add_theme_font_override("font", InterfaceFont.get_text_font()); l.add_theme_font_size_override("font_size", size); v.add_child(l); views.append(v)
	OS.low_processor_usage_mode = false; await w(3); await RenderingServer.frame_post_draw
	for v in views:
		var im = v.get_texture().get_image(); var r = Rect2i()
		for y in 40: for x in 40: if im.get_pixel(x, y).r > 0: r = r.merge(Rect2i(x, y, 1, 1)) if r.has_area() else Rect2i(x, y, 1, 1)
		if not r.has_area(): shapes["empty"] = 1; v.free(); continue
		shapes[im.get_region(r).get_data()] = 1; v.free()
	return shapes.size()
func click(s, button, pressed = true): var e = InputEventMouseButton.new(); e.button_index = button; e.pressed = pressed; e.position = Vector2(5, 5); s._gui_input(e)
func _ready():
	await start(); var D = DisplayScale; var c = Global.control; Global.font_size = 13; Global.shrink = 1.0; c.set_display_scale()
	for f in range(8, 33):
		var all = Array(D.get_percents(f)); var whole = all.all(func(x): var p = D.get_sharp(x / 100.0, f) * f; return is_equal_approx(p, roundf(p)) and roundf(D.get_sharp(x / 100.0, f) * 100) == x)
		var unique = {}; for x in all: unique[x] = 1
		var sorted = all.duplicate(); sorted.sort(); ok("font size %s: %s values" % [f, all.size()], whole and all == sorted and unique.size() == all.size() and 100.0 in all and all[0] >= 50 and all[-1] <= 400)
	ok("the values for 13", Array(D.get_percents(13)).slice(3, 10) == [77.0, 85.0, 92.0, 100.0, 108.0, 115.0, 123.0])
	for v in [[90, 92], [75, 77], [80, 77], [95, 92], [110, 108], [125, 123], [100, 100], [200, 200]]:
		Global.display_scale_percent = v[0]; ok("%s becomes %s" % v, Global.display_scale_percent == v[1]); Global.display_scale_percent = Global.display_scale_percent; ok("and stays", Global.display_scale_percent == v[1])
	Global.shrink = .9; c.set_display_scale(); ok("applied %s" % get_window().content_scale_factor, is_equal_approx(get_window().content_scale_factor, 12 / 13.0) and is_equal_approx(Global.shrink, 12 / 13.0))
	for k in [10, 11, 12, 14, 15, 16, 20]: var n = await shape_count(13, k / 13.0); ok("letters keep their shape at %s px: %s" % [k, n], n == 1)
	var before = await shape_count(13, .9); ok("they did not with 90%%: %s" % before, before > 1)
	# windows
	Global.shrink = 1.0; c.set_display_scale(); var t = Global.top_menu_container; t.preferences_dialog.popup(); await w(5); var d = t.preferences_dialog.node; var popup = t.file_menu
	var old = [d.canvas_item_default_texture_filter, popup.canvas_item_default_texture_filter, get_window().canvas_item_default_texture_filter]; ok("blended at 100%% like before %s" % [old], old == [1, Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_PARENT_NODE, 0])
	Global.shrink = 12 / 13.0; c.set_display_scale(); var later = AcceptDialog.new(); c.add_child(later); await w(2)
	ok("not blended at 92%", [d, popup, later, get_window()].all(func(x): return x.canvas_item_default_texture_filter == 0))
	Global.shrink = 2.0; c.set_display_scale(); ok("like before at 200%", [d.canvas_item_default_texture_filter, popup.canvas_item_default_texture_filter, 0] == old and later.canvas_item_default_texture_filter == 1)
	Global.shrink = 1.0; c.set_display_scale(); ok("like before at 100%", [d.canvas_item_default_texture_filter, popup.canvas_item_default_texture_filter, get_window().canvas_item_default_texture_filter] == old and later.canvas_item_default_texture_filter == 1); later.free()
	# slider
	var s = d.find_child("ShrinkSlider", true, false); s.value = 100; click(s, MOUSE_BUTTON_WHEEL_UP); ok("wheel up %s" % s.value, s.value == 108 and is_equal_approx(Global.shrink, 14 / 13.0)); for i in 3: click(s, MOUSE_BUTTON_WHEEL_DOWN)
	ok("wheel down %s" % s.value, s.value == 85); s._on_value_button_down(1); s._on_value_button_up(); ok("arrow up %s" % s.value, s.value == 92); s._on_value_button_down(-1); s._on_timer_timeout(); s._on_value_button_up(); ok("held arrow down %s" % s.value, s.value == 77)
	s.value = 90; s._on_value_button_down(1); s._on_value_button_up(); ok("from another value %s" % s.value, s.value == 92); s.value = 400; click(s, MOUSE_BUTTON_WHEEL_UP); ok("greatest", s.value == 400); s.value = 54; click(s, MOUSE_BUTTON_WHEEL_DOWN); ok("smallest", s.value == 54)
	for v in [["90", 92], ["110", 108], ["100", 100], ["9999", 400], ["1", 54]]: s.state = s.TYPING; s._line_edit.text = v[0]; s._confirm_text(); s.state = s.NORMAL; ok("typed %s gives %s" % [v[0], s.value], s.value == v[1])
	# another font size
	s.value = 92; Global.font_size = 10; d._on_font_size_apply_button_pressed(); await w(3); ok("font size 10 %s %s" % [s.value, get_window().content_scale_factor], s.value == 90 and is_equal_approx(get_window().content_scale_factor, .9) and 110.0 in s.allowed_values)
	Global.font_size = 13; d._on_font_size_apply_button_pressed(); await w(3); ok("back to 13 %s" % s.value, s.value == 92 and is_equal_approx(get_window().content_scale_factor, 12 / 13.0))
	s.value = 100; d._on_shrink_apply_button_pressed(); await w(3); d.hide(); Global.dialog_open(false)
	# other sliders are the same as before
	var o = ValueSlider.new(); o.max_value = 50; o.step = 1; o.snap_step = 5; c.add_child(o); await w(1); o.value = 10; o._change_value(1, false); ok("step", o.value == 11); o._change_value(-1, true); ok("snap step", o.value == 6); ok("any value", o._get_allowed_value(7.3) == 7.3); o.free()
	done()
