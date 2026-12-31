func right_px(im, r, col):
	var bg = im.get_pixel(int(r.end.x) - 1, int(r.position.y) + 2)
	for x in range(int(r.end.x) - 1, int(r.position.x), -1):
		for y in range(int(r.position.y), int(r.end.y)):
			var c = im.get_pixel(x, y)
			if absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b) > .25: return x
	return -1
func grab(n): await get_tree().create_timer(.3).timeout; get_window().get_texture().get_image().save_png("user://d_%s.png" % n)
func _ready():
	await start(); await full_layouts(); await w(10); var G = Global; var F = InterfaceFont; var th = G.control.theme
	ok("yu gothic", G.theme_font is SystemFont and G.theme_font.get_font_name() == "Yu Gothic UI"); print("DBG ", G.theme_font.get_font_name(), " ", G.theme_font.get_font_style_name())
	var b = F.get_bold_font(); print("DBG bold ", b.get_font_name(), " ", b.get_font_style_name(), " ", b.get_font_weight()); ok("bold", b.get_font_name() == "Yu Gothic UI" and "Bold" in b.get_font_style_name())
	ok("bold in theme", "Bold" in th.get_font("font", "BoldLabel").get_font_style_name() and "Bold" in th.get_font("font", "HeaderSmall").get_font_style_name())
	ok("number font", th.get_font("font", "ValueSlider").get_font_name() == "Yu Gothic UI")
	for n in ["", "Roboto", F.BUNDLED_FONT.get_font_name()]:
		G.theme_font_name = n; await w(3); var nf = F.get_number_font(); var s = {}
		for size in [10, 12, 13, 16]:
			s = {}
			for d in 10: s[snappedf(nf.get_string_size(str(d) + str(d) + str(d), 0, -1, size).x, .01)] = 1
			ok("digits %s %s %s" % [n, size, s.keys()], s.size() == 1)
	G.theme_font_name = ""; await w(3)
	for lang in ["ja"]:
		for s in [1.0, 1.5]:
			G.shrink = s; G.control.set_display_scale(); s = G.shrink; await w(10)
			var sl = []
			for v in get_tree().root.find_children("*", "TextureProgressBar", true, false):
				if v is ValueSlider and v.is_visible_in_tree() and v.get_window() == get_window(): sl.append(v)
			ok("sliders %s" % sl.size(), sl.size() > 5)
			for v in sl:
				if v.name in ["Zoom", "ZoomSlider", "RotationSlider"] or v.max_value - v.min_value < 2: continue
				var old = v.value; var widths = {}; var xs = {}; var line = {}; var sizes = {}
				for val in [v.min_value, 1, 8, 11, 44, 77, 100, 111, v.max_value]:
					v.set_value_no_signal_update_display(val); await w(2); if v.suffix != "": pass
					sizes[v.size] = 1; line[v._get_line_rect()] = 1; var r = v.get_global_rect(); r.size.x -= 14; r = Rect2(r.position * s, r.size * s); var im = get_window().get_texture().get_image(); if v.suffix != "": xs[right_px(im, r.intersection(Rect2(0, 0, im.get_width(), im.get_height())), DesignColors.get_color(&"value"))] = 1
				v.set_value_no_signal_update_display(old); ok("fixed %s %s %s %s line %s" % [s, v.name, v.suffix, xs.keys(), line.size()], sizes.size() == 1 and line.size() == 1 and (xs.is_empty() or xs.keys().max() - xs.keys().min() <= 2)) # the glyph of 1 is narrower than its cell
	G.shrink = 1.0; G.control.set_display_scale(); await w(8)
	var zb = null
	for m in get_tree().root.find_children("*", "MenuButton", true, false): if m.tooltip_text == "Zoom level": zb = m
	var zs = {}; for t in ["1 %", "88 %", "100 %", "1406 %", "50000 %"]: zb.text = t; await w(2); if t != "": zs[zb.get_combined_minimum_size().x] = 1; print("DBG zoom ", t, zb.size, zb.get_minimum_size())
	ok("zoom button %s" % [zs.keys()], zs.size() == 1)
	var tb = Global.control.find_child("Palettes", true, false); await grab("font_main"); done()
