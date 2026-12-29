func old(i): # the name an old index is converted to
	var c = ConfigFile.new(); if i != null: c.set_value("preferences", "theme_font_index", i)
	InterfaceFont.convert_old_setting(c); ok("index is gone %s" % str(i), not c.has_section_key("preferences", "theme_font_index")); return c.get_value("preferences", "theme_font_name", "")
func _ready():
	await start(); var G = Global; var F = InterfaceFont; var tm = G.top_menu_container
	ok("default", G.theme_font_name == "" and G.theme_font.get_font_name() == "Yu Gothic UI" and G.control.theme.default_font in [G.theme_font, G.control.theme.default_font] and (G.control.theme.default_font == G.theme_font or G.control.theme.default_font.base_font == G.theme_font))
	var names = PackedStringArray([ThemeDB.fallback_font.get_font_name(), "Roboto"]); var sys = OS.get_system_fonts(); sys.sort(); for n in sys: if n not in names: names.append(n)
	ok("old default", old(null) == "" and old(1) == ""); ok("old fallback", old(0) == names[0]); for i in [2, 5, names.size() - 1]: ok("old %s %s" % [i, names[i]], old(i) == names[i]); ok("out of range", old(99999) == "" and old(-1) == "")
	var c = ConfigFile.new(); c.set_value("preferences", "theme_font_index", 3); c.set_value("preferences", "theme_font_name", "Arial"); F.convert_old_setting(c); ok("new one wins", c.get_value("preferences", "theme_font_name") == "Arial")
	# the preferences
	tm.preferences_dialog.popup(); await w(5); var pd = tm.preferences_dialog.node; var ob = pd.find_child("FontOptionButton", true, false); var pref = pd.preferences.filter(func(p): return p.prop_name == "theme_font_name")[0]; var rb = pref.default_button
	ok("automatic is selected", ob.selected == 0 and tr(ob.text) == "自動" and rb.disabled)
	for n in ["Roboto", "Arial", "Pixelodge UI JP", names[0]]:
		var i = RestoreDefaultButton.find_option(ob, n); ob.select(i); ob.item_selected.emit(i); await w(2)
		ok("select " + n, G.theme_font_name == n and G.theme_font.get_font_name() == n and G.control.theme.default_font in [G.theme_font, G.control.theme.default_font] and (G.control.theme.default_font == G.theme_font or G.control.theme.default_font.base_font == G.theme_font) and G.config_cache.get_value("preferences", "theme_font_name") == n and not rb.disabled)
	rb.pressed.emit(); await w(2); ok("restore", G.theme_font_name == "" and G.theme_font.get_font_name() == "Yu Gothic UI" and ob.selected == 0 and G.config_cache.get_value("preferences", "theme_font_name") == "")
	# a font that is not there anymore
	G.theme_font_name = "Not installed"; pd._add_fonts(); ok("missing", G.theme_font.get_font_name() == "Yu Gothic UI" and ob.get_item_metadata(ob.selected) == "Not installed" and G.theme_font_name == "Not installed"); G.theme_font_name = ""; pd._add_fonts()
	# extensions
	var api = get_node("/root/ExtensionsApi").theme; var x = F.ROBOTO.duplicate(); x = FontFile.new(); x.data = F.ROBOTO.data; x.font_name = "Ext"
	api.add_font(x); api.set_font(x); ok("extension", G.theme_font == x and G.theme_font_name == "Ext" and RestoreDefaultButton.find_option(ob, "Ext") > 0); api.remove_font(x); ok("extension removed", G.theme_font_name == "" and G.theme_font.get_font_name() == "Yu Gothic UI" and ob.selected == 0)
	G.theme_font_name = "Ext"; api.add_font(x); ok("extension comes later", G.theme_font == x); api.remove_font(x)
	# reset, and other themes
	var i2 = RestoreDefaultButton.find_option(ob, "Roboto"); ob.select(i2); ob.item_selected.emit(i2); Themes.change_theme(0) if Themes.has_method("change_theme") else null; await w(3); ok("other theme keeps the font", G.control.theme.default_font.get_font_name() == "Roboto")
	pd.get_node("%ResetPreferences").button_pressed = true; pd._on_reset_options_confirmation_confirmed(); await w(5); ok("reset", G.theme_font_name == "" and ob.selected == 0); pd.hide()
	# other languages keep their characters
	for f in [F.get_font(""), F.BUNDLED_FONT]:
		var ts = TextServerManager.get_primary_interface(); for s in ["한국어 설정", "设置图层们", "設定圖層", "Настройки", "Ρυθμίσεις", "Türkçe ığş", "日本語かな"]:
			var line = TextLine.new(); line.add_string(s, f, 14); var gl = ts.shaped_text_get_glyphs(line.get_rid()); ok(f.get_font_name() + " " + s, gl.all(func(g): return g.font_rid.is_valid() and g.index != 0))
	# the text tool
	Tools.assign_tool("Text", MOUSE_BUTTON_LEFT); await w(3); var tt = Tools.get_tool(MOUSE_BUTTON_LEFT).tool_node; print("DBG text ", tt.font_name, " ", tt.font_option_button.text); ok("text tool", tt.font_name == "Roboto" and tt.font_option_button.text == "Roboto")
	var ab = tm.about_dialog; ab.popup(); await w(3); var n = ab.node if "node" in ab else ab; ok("licenses", n.third_party_license_tabs.tab_count == n.licenses.size() and Array(n.licenses.slice(-2, -1)).all(func(l): return "SIL OPEN FONT LICENSE" in l) and "Noto Sans JP" in n.licenses[-2]); done()
