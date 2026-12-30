# The gear stays at the right end after the language has changed.
func heads():
	var out = []
	for p in Global.top_menu_container.main_ui._panel_container.get_children():
		if p is TabContainer and p.is_visible_in_tree() and p.tabs_visible: out.append([p.tabs_grip.get_global_rect().position.x, p.get_tab_bar().get_global_rect().position.x, p.get_tab_bar().get_parent().get_children().filter(func(c): return c is Button)[0].get_global_rect().position.x, p.is_layout_rtl()])
	return out
func _ready():
	await start(); await full_layouts(); await w(5); var l0 = TranslationServer.get_locale()
	for l in ["ja_JP", "en_US", "ar_SA", "he_IL", "ja_JP", "de_DE", l0]:
		Global.set_locale(l); await w(6); var h = heads(); ok("%s %s" % [l, h], h.size() > 0 and h.all(func(x): return x[0] < x[1] and x[1] < x[2] if not x[3] else true))
	print("DBG rtl ", get_window().is_layout_rtl()); done()
