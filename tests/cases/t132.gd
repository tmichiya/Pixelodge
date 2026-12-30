var ui
func grab(n): await get_tree().create_timer(.3).timeout; get_window().get_texture().get_image().save_png("user://d_%s.png" % n)
func panels(): return ui._panel_container.get_children().filter(func(p): return p is TabContainer and p.is_visible_in_tree())
func of(n): for p in panels(): if p.get_contents().any(func(c): return c.name == n): return p
func inkx(im, r: Rect2, bg): # columns with ink
	var s = get_window().get_final_transform().get_scale().x; var out = []
	for x in range(int(r.position.x * s), int(r.end.x * s)):
		for y in range(int(r.position.y * s) + 4, int(r.end.y * s) - 5):
			var c = im.get_pixel(clampi(x, 0, im.get_width() - 1), clampi(y, 0, im.get_height() - 1))
			if absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b) > .35: out.append(x / s - r.position.x); break
	return out
func check(n):
	var last = Input.get_last_mouse_velocity(); await get_tree().create_timer(.2).timeout; var im = get_window().get_texture().get_image(); var xs = {}
	for p in panels():
		var h = p.get_header_rect(); if p.title.side == SIDE_LEFT or not h.has_area(): continue
		var names = p.get_contents().map(func(c): return c.name)
		if h.size.x < 120: continue
		var bg = p.get_theme_stylebox("tabbar_background", "TabContainer").bg_color
		var ink = inkx(im, Rect2(h.position, Vector2(90, h.size.y)), bg); var dots = ink.filter(func(x): return x < 23); var text = ink.filter(func(x): return x >= 23)
		if dots.is_empty() or text.is_empty(): ok("%s %s has dots and text" % [n, names], false); continue
		var gap = text[0] - dots[-1] - 1; ok("%s %s gap %.1f start %.1f" % [n, names, gap, text[0]], gap >= 10.5 and gap <= 14.5)
		if p.tabs_visible:
			var tb = p.get_tab_bar(); var b = tb.get_parent().get_child(-1, true); ok("%s gear beside tabs %s" % [n, b.size], b.get_global_rect().position.x >= tb.get_global_rect().end.x - 1 and b.size.x >= 16 and b.get_global_rect().end.x <= h.end.x + 1)
func find(n): return Global.control.find_children(n, "Control", true, false).filter(func(x): return not x is DockableReferenceControl)[0]
func _ready():
	await start(); await full_layouts(); await w(10); ui = Global.top_menu_container.main_ui; get_window().position = Vector2i(5000, 100); get_window().size = Vector2i(1400, 1000); await w(10)
	for q in ["Palettes", "Layer FX"]: ui.make_docked(find(q)); await w(6)
	for i in 3: Global.top_menu_container.set_layout(i); await w(12); await check("layout %d" % i)
	Global.top_menu_container.set_layout(0); await w(12)
	# gear and its menu
	var p = of("Palettes"); var gear = p.get_tab_bar().get_parent().get_child(-1, true); print("DBG gear ", gear, gear.size, " ", gear.get_class()); ok("click area", gear.size.x >= 32 and gear.size.y >= 28)
	var pos = gear.get_global_rect().get_center()
	for d in [true, false]: var e = InputEventMouseButton.new(); e.button_index = 1; e.pressed = d; e.position = get_window().get_final_transform() * pos; e.global_position = e.position; e.button_mask = 1 if d else 0; Input.parse_input_event(e); await w(4)
	var m = p.get_popup(); ok("menu opens %s" % m.item_count, m.visible and m.item_count >= 2); await grab("menu"); m.hide(); await w(3)
	# reference images
	var r = of("Reference Images"); for i in r.get_tab_count(): if r.get_tab_title(i) == "Reference Images": r.current_tab = i
	await w(5); var c = r.get_contents().filter(func(x): return x.name == "Reference Images")[0]; var im = c.find_child("Images", true, false); ok("no second title", c.find_child("Header", true, false) == null)
	ok("fills %s %s" % [im.get_global_rect(), c.get_global_rect()], absf(im.get_global_rect().end.y - c.get_global_rect().end.y) < 12 or c.get_global_rect().size.y < 260); await grab("ref")
	# narrow panels
	for sp in ui._split_container.get_children(): if sp.layout_split and sp.layout_split.is_horizontal(): print("DBG split ", sp.layout_split.percent)
	get_window().size = Vector2i(900, 600); await w(15); await grab("small"); await check("small")
	for q in panels():
		if q.tabs_visible: var tb = q.get_tab_bar(); var g = tb.get_parent().get_child(-1, true); ok("small tabs do not overlap", g.get_global_rect().end.x <= q.get_global_rect().end.x + 1 and tb.get_global_rect().end.x <= g.get_global_rect().position.x + 1 and tb.get_global_rect().position.x >= q.tabs_grip.get_global_rect().end.x - 1)
	for width in [60, 96, 120, 160]:
		var v = SubViewport.new(); v.size = Vector2i(width, 16); v.disable_3d = true; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(v); var ct = Control.new(); ct.theme = Global.control.theme; v.add_child(ct)
		var src = of("Animation Timeline"); var t = src.title.get_script().new(src); ct.add_child(t); t.size = Vector2(width, 16); await w(4); await get_tree().create_timer(.2).timeout; var img = v.get_texture().get_image(); img.save_png("user://d_title%d.png" % width)
		var bg = src.get_theme_stylebox("tabbar_background", "TabContainer").bg_color; var ink = []
		for x in width:
			for y in 16: var q = img.get_pixel(x, y); if absf(q.r - bg.r) > .15: ink.append(x); break
		print("DBG title ", width, " ", ink); ok("narrow title %d" % width, ink[-1] < width - 2 and (width >= 96 or ink.filter(func(x): return x < width - 24).size() <= 6)); v.free()
	# scales
	get_window().size = Vector2i(1400, 1000)
	for s in [1.25, 1.5, 2.0]: Global.shrink = s; Global.control.set_display_scale(); await w(15); await check("scale %s" % s); await grab("s%d" % int(s * 100))
	Global.shrink = 1.0; Global.control.set_display_scale(); await w(15)
	# floating
	var pl = find("Palettes"); var fx = find("Layer FX"); var cs: Array[Control] = [pl, fx]; ui.make_group_floating(cs, Vector2i(6500, 100)); await w(15); var f = ui.get_floating_window(pl); ok("floating", f != null and f._tab_bar.visible)
	await get_tree().create_timer(.4).timeout; var fi = f.get_texture().get_image(); fi.save_png("user://d_float.png"); var bg0 = fi.get_pixel(2, 2); var fk = []
	for x in 90:
		for y in range(3, 21): var q = fi.get_pixel(x, y); if absf(q.r - bg0.r) > .2: fk.append(x); break
	var fd = fk.filter(func(x): return x < 23); var ft = fk.filter(func(x): return x >= 23); ok("window gap %s %s" % [fd, ft.slice(0, 3)], ft[0] - fd[-1] - 1 >= 11 and ft[0] - fd[-1] - 1 <= 14)
	ui.make_docked(pl); await w(6); ui.make_docked(fx); await w(12); await check("docked again")
	for i in Themes.themes.size():
		Themes.change_theme(i); await w(3); var ic = Global.control.theme.get_icon("menu", "TabContainer"); var a = ic.get_image(); a.convert(Image.FORMAT_RGBA8); var col = Color(); var best = 0.0
		for y in 16: for x in 16: var q = a.get_pixel(x, y); if q.a > best: best = q.a; col = q
		var bg = Global.control.theme.get_stylebox("tabbar_background", "TabContainer").bg_color; ok("theme %s gear %.1f" % [Themes.themes[i].name, DesignColors.get_contrast(col, bg)], ic is DPITexture and DesignColors.get_contrast(col, bg) >= 2.2 and a.get_pixel(8, 8).a < .3)
	Themes.change_theme(2); await w(5); await grab("light"); Themes.change_theme(11); done()
