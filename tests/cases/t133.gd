func grab(n): await get_tree().create_timer(.3).timeout; get_window().get_texture().get_image().save_png("user://d_%s.png" % n)
func sliders(): return get_tree().root.find_children("*", "TextureProgressBar", true, false).filter(func(s): return s is ValueSlider)
func vis(): return sliders().filter(func(s): return s.is_visible_in_tree() and s.get_window() == get_window())
func info(n):
	for s in vis():
		var a = s._get_text_area(); var v = s._create_value_line(s.value).get_line_width(); var nm = tr(s.prefix).trim_suffix(":").trim_suffix("：")
		var nw = s.get_theme_font("font", "Label").get_string_size(nm, 0, -1, s.get_theme_font_size("font_size", "Label")).x
		print("DBG %s %s [%s] w %.0f value %.0f name %.0f/%.0f%s" % [n, s.get_path().get_concatenated_names().right(45), nm, s.size.x, v, nw, a.size.x - v - 8, " CUT" if nw > 0 and a.size.x - v - 8 < nw else ""])
func arrows(s): return [s._value_up_button.get_global_rect(), s._value_down_button.get_global_rect()]
func _ready():
	await start(); await full_layouts(); await w(10); await fresh(Vector2i(48, 32)); await w(5); var top = Global.top_menu_container; var ui = top.main_ui; get_window().position = Vector2i(5000, 100); get_window().size = Vector2i(1400, 1000); top.set_layout(0); await w(15)
	Global.shrink = 1.0; Global.control.set_display_scale(); await w(5)
	await info("100"); await grab("n100")
	if not "_needed_minimum_width" in vis()[0]: done(); return
	for s in sliders():
		var longest = 0.0
		for v in [s.min_value, s.max_value, s.value]: longest = maxf(longest, s._create_value_line(v).get_line_width())
		if s.is_visible_in_tree(): ok("fits %s %s" % [s.name, s.size.x], longest <= s._get_text_area().size.x + .5)
		if s.custom_minimum_size.x > 110: print("DBG wide ", s.get_path().get_concatenated_names().right(70), " ", s.custom_minimum_size.x, " ", s.min_value, " ", s.max_value)
	for s in vis(): if s.show_arrows:
		var r = s.get_global_rect(); var a = arrows(s); ok("arrows %s %s" % [s.name, a], a[1].size.x * a[1].size.y >= 144 and r.grow(1).encloses(a[1]) and absf(a[1].position.y) > 0 and s.show_arrows)
		ok("8px %s" % s.name, absf((r.size.x - 16 + 5 - .75) - s._get_text_area().end.x - 8) < 1.1)
	# measure the pixels
	var s = Tools.get_tool(1).tool_node.find_child("DensityValueSlider", true, false); if not s or not s.is_visible_in_tree(): s = vis()[0]
	s.value = s.max_value; await get_tree().create_timer(.3).timeout; var im = get_window().get_texture().get_image(); var r = s.get_global_rect(); var cols = []
	for x in range(int(r.end.x) - 40, int(r.end.x)):
		for y in range(int(r.position.y) + 2, int(r.end.y) - 2): var q = im.get_pixel(x, y); if q.get_luminance() > .3: cols.append(x - int(r.end.x)); break
	var gap = 0; for i in cols.size() - 1: gap = maxi(gap, cols[i + 1] - cols[i] - 1)
	ok("pixels %s %s" % [gap, cols], gap >= 7 and gap <= 10)
	# values that are long or negative
	var v = ValueSlider.new(); v.suffix = "px"; v.min_value = -12345; v.max_value = 12345; Global.control.add_child(v); await w(3); var ww = v.size.x; v.value = -12345; await w(2); ok("long %s" % ww, v._get_text_area().size.x >= v._create_value_line(-12345).get_line_width() and v.size.x == ww); v.allow_greater = true; v.value = 123456789; await w(2); ok("greater", v._get_text_area().size.x >= v._create_value_line(v.value).get_line_width()); v.value = 1; await w(2); ok("smaller again", v.custom_minimum_size.x == ww); v.free()
	# dithering
	var d = top.dithering_toolbar; var sl = d._offset_sliders; ok("dithering y %s" % (sl[1].global_position.x + 2 - (sl[0].get_global_rect().end.x - 5)), sl[1].global_position.x + 2 - (sl[0].get_global_rect().end.x - 5) >= 11.5 or sl[1].global_position.y > sl[0].global_position.y + 5)
	# titles
	for p in ui._panel_container.get_children():
		if p is TabContainer and p.is_visible_in_tree() and p.title.side == SIDE_TOP and p.size.x > 100: ok("height %s %s" % [p.get_contents().map(func(c): return c.name), p.get_header_rect().size.y], absf(p.get_header_rect().size.y - 22) < 1)
	var tools = ui._panel_container.get_children().filter(func(p): return p is TabContainer and p.get_contents().any(func(c): return c.name == "Tools"))[0]; ok("tools title %s" % tools.title.size, tools.title.size.y == 16); ok("toolbar width", ui._panel_container.get_children().any(func(p): return p.title.side == SIDE_LEFT and p.title.size.x == 17))
	for l in [1, 2, 0]: top.set_layout(l); await w(12); await grab("nl%d" % l)
	var pl = ui.get_children().filter(func(c): return c.name == "Palettes")[0]; ui.make_floating(pl, Vector2i(6500, 100)); await w(15); var f = ui.get_floating_window(pl); ok("window header %s" % f._get_header_height(), f._get_header_height() == 28); await get_tree().create_timer(.3).timeout; f.get_texture().get_image().save_png("user://d_nfloat.png"); ui.make_docked(pl); await w(10)
	ui.make_floating(top.dithering_toolbar, Vector2i(6500, 100)); await w(15); f = ui.get_floating_window(top.dithering_toolbar); ok("toolbar window header %s" % f._get_header_height(), f._get_header_height() == (28 if f.force_native else 10)); ui.make_docked(top.dithering_toolbar); await w(10); top.set_layout(0); await w(10)
	for z in [1.25, 1.5, 2.0]:
		Global.shrink = z; Global.control.set_display_scale(); await w(15); await grab("n%d" % int(z * 100)); await info(str(z)); for x in vis(): ok("fits at %s" % z, x._create_value_line(x.value).get_line_width() <= x._get_text_area().size.x + .5)
	Global.shrink = 1.0; Global.control.set_display_scale(); get_window().size = Vector2i(900, 600); await w(15); await info("small"); await grab("nsmall")
	for p in ui._panel_container.get_children(): for q in ui._panel_container.get_children(): if p != q and p is TabContainer and q is TabContainer and p.is_visible_in_tree() and q.is_visible_in_tree(): var o = p.get_full_rect().intersection(q.get_full_rect()); if o.size.x > 2 and o.size.y > 2: ok("overlap %s %s %s" % [p.get_contents()[0].name, q.get_contents()[0].name, o], false)
	get_window().size = Vector2i(1400, 1000); await w(15); var an = ui._panel_container.get_children().filter(func(p): return p.title.visible and p.title.side == SIDE_TOP and p.size.x > 100)[0]; ok("high again", an.title.size.y == 28); done()
