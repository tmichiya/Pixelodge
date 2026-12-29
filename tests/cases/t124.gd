func con(a, b): var x = DesignColors.get_color(a).srgb_to_linear().get_luminance() + .05; var y = DesignColors.get_color(b).srgb_to_linear().get_luminance() + .05; return maxf(x, y) / minf(x, y)
func _ready():
	await start(); await w(5)
	var th = Global.control.theme; ok("default theme", Global.theme_preset_index == 11 and Themes.themes[11].name == "Pixelodge"); ok("size", th.default_font_size == 13)
	for c in DesignColors.PIXELODGE: ok("color " + c, th.get_color(c, "Design").is_equal_approx(DesignColors.PIXELODGE[c]))
	ok("tools", Global.left_tool_color.is_equal_approx(Color("6e6e74")) and Global.right_tool_color.is_equal_approx(Color("47474b")))
	ok("font", th.default_font.get_font_name() == "Yu Gothic UI" and th.get_font("font", "ValueSlider").get_font_name() == "Yu Gothic UI")
	for s in ["あ", "漢", "Ω", "Ж", "ア", "、", "한"]: ok("glyph " + s, th.default_font.has_char(s.unicode_at(0)))
	ok("bold", th.get_font("font", "BoldLabel").has_char("漢".unicode_at(0)))
	Global.theme_font_name = "Yu Gothic UI"; await w(3); ok("yu gothic " + th.default_font.get_font_name(), th.default_font.get_font_name().begins_with("Yu Gothic"))
	for n in ["Roboto", ""]: Global.theme_font_name = n; await w(2); ok("font " + n, Global.control.theme.default_font.get_font_name() == ("Yu Gothic UI" if n == "" else n))
	Global.font_size = 18; Themes.apply_font_size(Global.control.theme); ok("sizes", Global.control.theme.get_font_size("font_size", "ValueSlider") == 17); Global.font_size = 13; Themes.apply_font_size(Global.control.theme)
	for i in Themes.themes.size():
		Global.theme_preset_index = i; await w(2);
		ok("%s text %.1f sub %.1f value %.1f" % [Themes.themes[i].name, con("text", "panel"), con("text_sub", "panel"), con("value", "panel")], con("text", "panel") > 3.8 and con("text_sub", "panel") > 2.8 and con("value", "panel") > 2.8)
		if i != 11: ok("base kept", Global.theme_base_color.is_equal_approx(Themes.themes[i].get_base_color()))
	Global.theme_preset_index = 11; done()
