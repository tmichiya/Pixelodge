func _ready():
	await start(); await full_layouts(); var F = InterfaceFont; var G = Global; var tm = G.top_menu_container
	for n in ["", "Pixelodge UI JP", "Roboto", "Arial"]:
		G.theme_font_name = n; await w(4); var th = G.control.theme; var d = th.default_font; var num = th.get_font("font", "ValueSlider"); var b = th.get_font("font", "BoldLabel"); var thin = n in ["", "Pixelodge UI JP"]
		ok("text " + n, (d is FontVariation and is_equal_approx(d.variation_embolden, .4) and d.base_font == G.theme_font) if thin else d == G.theme_font); ok("numbers " + n, is_equal_approx(num.variation_embolden, .4 if thin else 0.0))
		ok("raw font is not changed " + n, not G.theme_font is FontVariation and (not G.theme_font is FontFile or G.theme_font.get_embolden(0) == 0.0) and (not G.theme_font is SystemFont or G.theme_font.font_weight == 400))
		ok("bold %s %s" % [n, b.variation_embolden], is_equal_approx(b.variation_embolden, {"": .4, "Pixelodge UI JP": .8}.get(n, .6)) and (n != "" or b.base_font.font_weight == 700)); ok("digits " + n, range(10).all(func(i): return is_equal_approx(num.get_string_size(str(i), 0, -1, 12).x, num.get_string_size("0", 0, -1, 12).x)))
	G.theme_font_name = ""; await w(3)
	# windows, tooltips and dialogs use the same font
	var want = G.control.theme.default_font
	tm.preferences_dialog.popup(); await w(5); var l = tm.preferences_dialog.node.find_children("*", "CheckBox", true, false)[0]; ok("dialog", l.get_theme_font("font") == want); tm.preferences_dialog.node.hide()
	var pop = PopupPanel.new(); pop.theme_type_variation = "TooltipPanel"; var tl = Label.new(); tl.theme_type_variation = "TooltipLabel"; pop.add_child(tl); G.control.add_child(pop); ok("tooltip", tl.get_theme_font("font") == want); pop.queue_free()
	var win = Window.new(); var wl = Label.new(); win.add_child(wl); G.control.add_child(win); ok("window", wl.get_theme_font("font") == want and win.get_theme_font("title_font") != null); print("DBG title ", win.get_theme_font("title_font") == want); win.queue_free()
	for i in [0, 2, 7]: Themes.change_theme(i); await w(3); ok("theme %s" % i, G.control.theme.default_font is FontVariation)
	# the text tool: the same picture as with a font without changes
	for f in G.loaded_fonts: ok("tool font " + f.get_font_name(), not f is FontFile or f.get_embolden(0) == 0.0)
	var a = G.find_font_from_name("Yu Gothic UI"); ok("tool system font", not a is FontVariation or a.variation_embolden == 0.0)
	Themes.change_theme(11); await w(4)
	for n in ["Roboto", ""]:
		G.theme_font_name = n; await w(4); var tb = get_tree().root.find_children("*", "TabBar", true, false).filter(func(x): return x.is_visible_in_tree()); ok("selected titles are drawn once %s" % tb.size(), tb.size() > 3 and tb.all(func(x): return x.get_theme_color("font_selected_color").a == 0 and x.get_theme_color("font_hovered_selected_color").a == 0))
	done()
