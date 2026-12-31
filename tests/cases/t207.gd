# default scale of the interface, and thin lines at scales that are not whole numbers
func gaps(im, r: Rect2i, c): # pixels between the color and the frame of a swatch
	var bad = []; var m = r.get_center(); var s = []; var e = []
	for x in range(r.position.x, r.end.x): s.append(im.get_pixel(x, r.position.y + r.size.y / 6).to_html(false))
	for y in range(r.position.y, r.end.y): e.append(im.get_pixel(r.position.x + r.size.x / 6, y).to_html(false))
	for l in [s, e]:
		if l[0] != "000000" or l[-1] != "000000" or l.count(c.to_html(false)) != l.size() - 2: bad.append(l.count(c.to_html(false)) - l.size())
	return bad
func _ready():
	await start()
	for v in [["Windows", 1.0, 96, 1080, 1.0], ["Windows", 1.0, 192, 1440, 2.0], ["Windows", 1.0, 96, 2160, 1.5], ["Linux", 1.0, 96, 768, 1.0], ["macOS", 1.0, 96, 1080, 1.0], ["macOS", 2.0, 220, 1600, 2.0], ["Web", 2.0, 192, 1640, 1.0], ["Web", 1.0, 96, 1080, 1.0], ["Web", 1.5, 144, 1440, 1.0], ["Web", 3.0, 288, 1170, 1.5], ["iOS", 2.0, 264, 1640, 1.0], ["iOS", 3.0, 460, 1170, 1.5], ["Android", 1.0, 160, 800, 1.0], ["Android", 2.625, 420, 1080, 1.3], ["Android", 4.0, 640, 1440, 2.0]]:
		var x = DisplayScale.calculate(v[0], v[1], v[2], v[3]); ok("%s %s" % [v, x], is_equal_approx(x, v[4]))
	ok("own scale is kept %s" % Global.shrink, Global.shrink == 1.0 and is_equal_approx(Global.auto_content_scale_factor, DisplayScale.get_default()))
	var t = Global.top_menu_container; t.preferences_dialog.popup(); await w(5); var d = t.preferences_dialog.node; var s = d.find_child("ShrinkSlider", true, false); var b = s.get_parent().get_parent().get_children().filter(func(x): return x is RestoreDefaultButton and x.setting_name == "display_scale_percent")[0]
	s.value = 130; await w(1); ok("can be restored", not b.disabled); b.pressed.emit(); await w(3); ok("restored %s" % s.value, s.value == roundf(DisplayScale.get_default() * 100) and is_equal_approx(Global.shrink, DisplayScale.get_default()) and b.disabled); t.preferences_dialog.node.hide()
	Global.dialog_open(false); for i in 300: if Global.control.modulate != Color.WHITE: await w(1)
	ok("not dark %s" % Global.control.modulate, Global.control.modulate == Color.WHITE)
	await fresh(Vector2i(16, 16)); var sw = Global.control.find_children("*", "", true, false).filter(func(x): return x is PaletteSwatch and not x.empty and x.is_visible_in_tree() and not x.show_left_highlight and not x.show_right_highlight and x.color.a == 1 and x.color != Color.BLACK)
	for k in [1.0, 1.1, 1.25, 1.4, 1.5, 2.1]:
		Global.shrink = k; Global.control.set_display_scale(); k = Global.shrink; get_window().size = Vector2i(Vector2(1400, 900) * k); await w(12); var im = get_window().get_texture().get_image(); var bad = []; var n = 0
		for x in sw:
			var g = x.get_global_rect(); var p = Rect2i(Vector2i((g.position * k).round()), Vector2i.ZERO); p.end = Vector2i((g.end * k).round()) + Vector2i.ONE * roundi(k)
			if not Rect2i(Vector2i.ZERO, im.get_size()).encloses(p) or roundi(k) > 1: continue
			n += 1; var q = gaps(im, p, x.color); if q: bad.append([x.index, q])
		if roundi(k) == 1: ok("swatches at %s: %s %s" % [k, n, str(bad).left(200)], n > 20 and bad.is_empty())
		var th = []
		for x in t.main_toolbar.find_children("*", "VSeparator", true, false) if "main_toolbar" in t else []:
			if not x.is_visible_in_tree(): continue
			var g = x.get_global_rect(); var y = int(g.get_center().y * k); var bg = im.get_pixel(int(g.position.x * k), y); var c = 0
			for i in range(int(g.position.x * k), int(g.end.x * k)): if not im.get_pixel(i, y).is_equal_approx(bg): c += 1
			th.append(c)
		ok("separators at %s: %s" % [k, th], th.size() >= 3 and th.all(func(i): return i == roundi(k)))
	Global.shrink = 1.0; Global.control.set_display_scale(); get_window().size = Vector2i(1400, 900); await w(5); done()
