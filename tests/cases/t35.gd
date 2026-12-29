func _ready():
	await start(); var pr = await fresh(Vector2i(16, 16)); var m = Global.top_menu_container.edit_menu; var d = Tools.dithering
	var s = m.get_children().filter(func(c): return c is ToolOptionsMenu)[0]
	var chk = func(id): s.about_to_popup.emit(); return s.is_item_checked(s.get_item_index(id))
	await key("B"); var n = Tools.get_tool(1).tool_node; n.set_brush_size(3)
	await p(m, "Increase the brush size"); ok("size+", n.get_brush_size() == 4); await p(m, "Decrease the brush size"); await p(m, "Decrease the brush size"); ok("size-", n.get_brush_size() == 2); n.set_brush_size(1); await p(m, "Decrease the brush size"); ok("size min", n.get_brush_size() == 1)
	await p(m, "Sparser dithering"); ok("sparser", d.level == 15); await p(m, "Denser dithering"); await p(m, "Denser dithering"); ok("denser", d.level == 16)
	await p(m, "Mix colors"); ok("mix", d.is_mixing_colors and chk.call(s.Options.MIX_COLORS)); await p(m, "Mix colors"); ok("mix off", not d.is_mixing_colors and not chk.call(s.Options.MIX_COLORS))
	for a in [["Horizontal mirroring", "horizontal_mirror", s.Options.HORIZONTAL_MIRROR], ["Vertical mirroring", "vertical_mirror", s.Options.VERTICAL_MIRROR], ["Pixel Perfect", "pixel_perfect", s.Options.PIXEL_PERFECT], ["Lock alpha", "alpha_locked", s.Options.ALPHA_LOCK]]:
		var b = Tools.get(a[1]); await p(m, a[0]); ok(a[0], Tools.get(a[1]) == not b and chk.call(a[2]) == not b); await p(m, a[0]); ok(a[0] + " back", Tools.get(a[1]) == b and chk.call(a[2]) == b)
	await p(m, "Do not draw on areas hidden by the layers above"); ok("hidden", Tools.hidden_area_lock.enabled); await p(m, "Do not draw on areas hidden by the layers above")
	Tools.assign_tool("Zoom", 1); await w(3); s.about_to_popup.emit(); ok("disabled", s.is_item_disabled(0)); await p(m, "Increase the brush size")
	s.popup(Rect2i(300, 100, 10, 10)); await shot("topt"); s.hide()
	done()
