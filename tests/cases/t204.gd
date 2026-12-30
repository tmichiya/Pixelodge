# the corners of thin frames are not brighter than their sides
func shape(sb): var r = [sb.border_color, sb.radius, sb.bg_color]; return r
func boxes(th):
	var res = {}
	for ty in th.get_stylebox_type_list(): for n in th.get_stylebox_list(ty):
		var sb = th.get_stylebox(n, ty)
		if sb is SharpFrame: res[shape(sb)] = [sb, "%s/%s" % [ty, n]]
	return res.values()
func grab(): await get_tree().create_timer(.15).timeout; return get_window().get_texture().get_image()
func theme_frames(i, scales):
	Themes.change_theme(i); await w(4); var th = Global.control.theme; var list = boxes(th); var layer = CanvasLayer.new(); layer.layer = 120; add_child(layer); var bg = ColorRect.new(); bg.set_anchors_preset(Control.PRESET_FULL_RECT); layer.add_child(bg); var ps = []
	for k in list.size(): var p = Panel.new(); p.position = Vector2(10 + k % 8 * 60, 10 + k / 8 * 45); p.size = Vector2(43, 31); p.add_theme_stylebox_override("panel", list[k][0]); layer.add_child(p); ps.append(p)
	var bad = []
	for s in scales:
		get_window().content_scale_factor = s; await w(3)
		for back in [Color("101012"), Color("8a8a8a")]:
			bg.color = back; await w(2); var im = await grab()
			for k in list.size():
				var sb = list[k][0]; var r = Rect2i(Vector2i((ps[k].position * s).round()), Vector2i.ZERO); r.end = Vector2i((ps[k].get_rect().end * s).round()); var lum = func(c): return Color(back.lerp(Color(c, 1), c.a), 1)
				var line = im.get_pixel(r.get_center().x, r.position.y); var fill = im.get_pixelv(r.get_center()); var want = lum.call(sb.border_color)
				if absf(line.v - want.v) > .012: bad.append("%s side %s, not %s at %s" % [list[k][1], line, want, s])
				if absf(fill.v - lum.call(sb.bg_color).v) > .012: bad.append("%s fill %s at %s" % [list[k][1], fill, s])
				# every pixel of the corners is between the colors of the line, the fill and the background
				var lo = minf(minf(line.v, fill.v), back.v) - .012; var hi = maxf(maxf(line.v, fill.v), back.v) + .012; var reach = int((sb.radius + 3) * s)
				for x in range(-1, reach): for y in range(-1, reach):
					for p in [Vector2i(r.position.x + x, r.position.y + y), Vector2i(r.end.x - 1 - x, r.position.y + y), Vector2i(r.position.x + x, r.end.y - 1 - y), Vector2i(r.end.x - 1 - x, r.end.y - 1 - y)]:
						var v = im.get_pixelv(p).v; if v < lo or v > hi: bad.append("%s %s: %.3f is not between %.3f and %.3f at %s" % [list[k][1], p - r.position, v, lo, hi, s])
				# the line has the same thickness on all of its sides, without blurry pixels beside it
				var n = maxi(roundi(s), 1); for d in [n, -1]: var c = im.get_pixel(r.get_center().x, r.position.y + d); var e = fill if d == n else back; if absf(c.v - e.v) > .012: bad.append("%s blurry %s at %s" % [list[k][1], d, s])
	get_window().content_scale_factor = 1.0; layer.free(); await w(2)
	ok("theme %s: %s frames, wrong %s: %s" % [Themes.themes[i].name if "name" in Themes.themes[i] else i, list.size(), bad.size(), bad.slice(0, 4)], list.size() > 6 and bad.is_empty())
## menus and popups keep their shadows, which need space around the panel
func popup(p, n, s):
	var root = get_window(); root.content_scale_factor = s; await w(6); var before = await grab(); var at = Vector2i(260, 180); p.popup(Rect2i(at, Vector2i(10, 10))); await w(6); var im = await grab(); var panel = p.get_child(0, true)
	var r = Rect2i(Vector2i(((Vector2(p.position) + panel.position) * s).round()), Vector2i((panel.size * s).round())); var c = r.get_center(); var line = im.get_pixel(c.x, r.position.y); var fill = im.get_pixel(c.x, r.position.y + 2 * roundi(s)); var sb = Global.control.theme.get_stylebox("panel", p.theme_type_variation if p.theme_type_variation else p.get_class())
	ok("%s %s: space for the shadow %s" % [n, s, panel.position], panel.position.x >= 2 and panel.position.y >= 2 and sb is StyleBoxFlat and sb.shadow_size == 3 and sb.border_color.a > 0)
	ok("%s %s: fill %s" % [n, s, fill], absf(fill.v - sb.bg_color.v) < .02); var over = 0; var dark = 0
	for x in range(-2, int(12 * s)): for y in range(-2, int(12 * s)):
		for q in [Vector2i(r.position.x + x, r.position.y + y), Vector2i(r.end.x - 1 - x, r.position.y + y), Vector2i(r.position.x + x, r.end.y - 1 - y), Vector2i(r.end.x - 1 - x, r.end.y - 1 - y)]:
			if not Rect2i(Vector2i.ZERO, im.get_size()).has_point(q): continue
			over += int(im.get_pixelv(q).v > maxf(maxf(line.v, fill.v), before.get_pixelv(q).v) + .012)
	for y in range(r.position.y + 20, r.end.y - 20): dark += int(im.get_pixel(r.position.x - 1, y).v < before.get_pixel(r.position.x - 1, y).v)
	ok("%s %s: corners %s" % [n, s, over], over == 0); ok("%s %s: shadow %s" % [n, s, dark], dark > 20); p.hide(); await w(2); root.content_scale_factor = 1.0
func _ready():
	await start(); var before = Global.theme_preset_index
	for i in Themes.themes.size(): await theme_frames(i, [1.0, 1.25, 1.5, 2.0] if i == before else [1.0, 1.25])
	Themes.change_theme(before); await w(4); var bright = ColorRect.new(); bright.color = Color("505050"); bright.set_anchors_preset(Control.PRESET_FULL_RECT); Global.control.add_child(bright)
	for s in [1.0, 1.5]: await popup(Global.top_menu_container.file_menu, "menu", s); await popup(Global.animation_timeline.timeline_settings, "settings", s)
	bright.free()
	# a frame that only moves stays sharp at 125%
	var layer = CanvasLayer.new(); layer.layer = 120; add_child(layer); var bg = ColorRect.new(); bg.color = Color.BLACK; bg.set_anchors_preset(Control.PRESET_FULL_RECT); layer.add_child(bg); var box = Control.new(); layer.add_child(box); var p = Panel.new(); p.size = Vector2(43, 31); p.add_theme_stylebox_override("panel", SharpFrame.new(Color.WHITE, 4)); box.add_child(p); get_window().content_scale_factor = 1.25; var soft = []
	for at in [20, 21, 22, 23]:
		box.position = Vector2(at, at); await w(3); var im = await grab(); var mid = roundi((at + 15) * 1.25)
		for i in range(roundi(at * 1.25) - 3, roundi(at * 1.25) + 4): for v in [im.get_pixel(i, mid).v, im.get_pixel(mid, i).v]: if v > .02 and v < .98: soft.append([at, i, v])
	ok("moved frames are sharp %s" % [soft], soft.is_empty()); get_window().content_scale_factor = 1.0; layer.free(); await w(2); done()
