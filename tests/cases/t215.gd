func tips(): return get_tree().root.find_children("*", "PopupPanel", true, false).filter(func(q): return q.theme_type_variation == &"TooltipPanel" and q.visible and not q.is_queued_for_deletion())
func hover(b): # a tooltip closes when another window takes the focus
	for i in 3: var q = await hover_once(b); if q: return q
func hover_once(b):
	var v = b.get_viewport(); var pos = b.get_global_transform_with_canvas() * (b.size / 2); var t0 = Time.get_ticks_msec()
	for q in [Vector2(3, 3), null, pos + Vector2(1, 0), pos]:
		if q == null:
			while tips().size() > 0 and Time.get_ticks_msec() - t0 < 1000: await w(1)
			continue
		var e = InputEventMouseMotion.new(); e.position = q; e.global_position = q; e.relative = Vector2(1, 1); v.push_input(e, true); await w(2)
	t0 = Time.get_ticks_msec()
	await w(3); var id = 0; var n = 0 # the tooltip of the last place can still be there for a moment
	while n < 6 and Time.get_ticks_msec() - t0 < 2000:
		var a = tips(); var i = a[-1].get_instance_id() if a.size() > 0 else 0
		n = n + 1 if i != 0 and i == id else 0; id = i; await w(1)
	return instance_from_id(id) if n >= 6 else null
func texts(c): return c.find_children("*", "Label", true, false).map(func(l): return l.text)
func tip(b): # what the engine creates for a tooltip
	var q = PopupPanel.new(); q.theme_type_variation = &"TooltipPanel"; var l = Label.new(); l.theme_type_variation = &"TooltipLabel"; l.text = b.tooltip_text; q.add_child(l); b.add_child(q); await w(1); return q
func scale(s): get_window().content_scale_factor = s; await w(6)
func grab(): await w(2); return get_viewport().get_texture().get_image()
func near(a, b): return absf(a.r - b.r) < .02 and absf(a.g - b.g) < .02 and absf(a.b - b.b) < .02
func col(n): return DesignColors.get_color(n)
func move(pos):
	var e = InputEventMouseMotion.new(); e.position = pos; e.global_position = pos; e.relative = Vector2(1, 1); get_viewport().push_input(e, true); await w(3)
func px(img, item, pos): return img.get_pixelv(Vector2i((item.get_viewport_transform() * item.get_global_transform() * pos).floor()))
func splits(): return get_tree().root.find_children("*", "BoxContainer", true, false).filter(func(c): return c is SplitButton)
func crop(img, item, n):
	var t = item.get_viewport_transform() * item.get_global_transform(); var r = Rect2i(t * Rect2(Vector2(-90, -6), item.size + Vector2(170, 12))).intersection(Rect2i(Vector2i.ZERO, img.get_size())); var c = img.get_region(r); c.resize(c.get_width() * 3, c.get_height() * 3, Image.INTERPOLATE_NEAREST); c.save_png("user://d_%s.png" % n)
func _ready():
	await start(); await fresh(Vector2i(16, 16)); await w(10); var pan = Global.control.find_child("Palettes", true, false); var tb = Global.top_menu_container.main_toolbar; var g = Global.control.global_tool_options
	var reg = pan.register_colors_button; var rs = reg.get_parent(); var gs = pan.gradient_button.get_parent()
	ok("frames", rs is SplitButton and gs is SplitButton and splits().size() >= 7)
	for s in splits(): ok("parts of %s" % s.list_button.tooltip_text, s.list_button.custom_minimum_size.x == 20 and s.get_children() == s.get_parts() and s.get_combined_minimum_size().y >= 24 and s.buttons.all(func(b): return b.get_combined_minimum_size().x >= 24))
	# the tooltips look like those of the tools
	var preset = Global.theme_preset_index
	var pen = Tools.tools["Pencil"].button_node; var number = 0
	for i in [0, 2, preset]:
		Themes.change_theme(i); await w(3)
		for b in [reg, rs.list_button, tb._buttons["undo"], pen, pan.lock_grid]:
			var q = await hover(b); ok("shown", q != null); if q == null: continue
			var c = q.find_children("*", "VBoxContainer", true, false).filter(func(x): return x is ButtonTooltip)[0]; var h = c.get_node("Header"); number += 1
			ok("like the tools %s" % [texts(q)], h.get_theme_stylebox("panel").bg_color == ButtonTooltip.get_header_color(ButtonTooltip.get_background(b)) and h.position == Vector2.ZERO and h.size.x == c.size.x and c.size.x >= q.size.x / q.content_scale_factor - 3)
			if DisplayServer.get_name() != "headless": q.get_texture().get_image().save_png("user://d_tip_%s_%02d.png" % [i, number])
			if b == reg: ok("text", texts(q)[-1].replace("\n", "") == "描画した色がパレットにない場合に自動で色を追加します" and texts(q)[0] == "使用した色を登録")
	Themes.change_theme(preset); print("DBG ", preset, pan.apply_to_image_button.get_child(0).modulate, pan.lock_grid.get_child(0).modulate, pan.apply_to_image_button.disabled, pan.apply_to_image_button.button_pressed)
	# no other arrow is directly on the right of a button
	for b in get_tree().root.find_children("*", "Button", true, false):
		if b.get_index() == 0 or ButtonTooltip.find_icon(b) != SplitButton.LIST_ICON or b.size.x > 40 or b.name == "HidePickerButton": continue
		var before = b.get_parent().get_child(b.get_index() - 1)
		if before.get_class() in ["Button", "MenuButton"] and b.get_parent().get_child_count() > 1: ok("in a frame %s" % b.get_path(), b.get_parent() is SplitButton)
	var row = rs.get_parent().get_parent(); get_window().size = Vector2i(1600, 900); await w(8)
	ok("gap of 3px %s %s" % [rs.get_global_rect(), gs.get_global_rect()], gs.global_position.x - rs.get_global_rect().end.x == 3 and gs.global_position.y == rs.global_position.y)
	ok("one row", row.get_children().filter(func(c): return c.visible).all(func(c): return absf(c.position.y - row.get_child(0).position.y) < 4))
	# the look
	for i in [preset] + Array(range(Themes.themes.size())):
		Themes.change_theme(i)
		await w(3); ok("icons are equally strong", is_equal_approx(pan.apply_to_image_button.get_child(0).modulate.a, Global.modulate_icon_color.a))
		for s in ([1.0, 1.1, 1.4] if i in [0, preset] else [1.0, 1.1]):
			await scale(s)
			for on in [false, true]:
				reg.set_pressed_no_signal(on); reg.queue_redraw(); await move(Vector2(3, 3)); await w(3); var img = await grab(); var n = "%s %s %s" % [Themes.themes[i].name, s, on]; var frame = col("selected") if on else col("border"); var z = rs.size; var x = rs.list_button.position.x
				var t = rs.get_viewport_transform() * rs.get_global_transform(); var a = Vector2i((t * Vector2.ZERO).round()); var e = Vector2i((t * z).round()) - Vector2i.ONE; var m = (a + e) / 2 + Vector2i(-6, 0)
				ok("frame " + n, [Vector2i(m.x, a.y), Vector2i(m.x, e.y), Vector2i(a.x, m.y), Vector2i(e.x, m.y)].all(func(q): return near(img.get_pixelv(q), frame)))
				ok("line " + n, near(px(img, rs, Vector2(x + .5, z.y / 2)), col("border")) and near(px(img, rs, Vector2(x + 1.6, 3)), px(img, rs, Vector2(x + 3.5, 3))) and not near(px(img, rs, Vector2(x + .5, 3)), col("border")) or near(col("border"), col("band")))
				ok("band " + n, near(px(img, rs, Vector2(x + 3, 4)), col("band")) and near(px(img, rs, Vector2(4, 4)), col("selected_fill") if on and not DesignColors.is_outlined() else col("band")))
				if i in [0, 2, preset]: crop(img, rs, "%s_%s_%s" % [i, s, on])
	reg.set_pressed_no_signal(false); Themes.change_theme(preset); await scale(1.0)
	# only the side below the mouse is filled
	for b in [reg, rs.list_button]:
		await move(b.get_global_transform_with_canvas() * (b.size / 2)); var img = await grab(); var other = rs.list_button if b == reg else reg
		ok("hover %s" % b.tooltip_text.left(9), near(px(img, b, Vector2(4, 4)), col("hover")) and near(px(img, other, Vector2(4, 4)), col("band"))); crop(img, rs, "hover_%s" % (b == reg))
	# several buttons
	var ms = g.mirror_options.get_parent(); ok("mirrors", ms is SplitButton and ms.buttons.size() == 4); g.vertical_mirror.button_pressed = true; await move(Vector2(3, 3)); var im = await grab(); var v = g.vertical_mirror
	ok("one of several", near(px(im, v, Vector2(v.size.x / 2, .5)), col("selected")) and near(px(im, ms, Vector2(5, .5)), col("border"))); crop(im, ms, "mirror"); g.vertical_mirror.button_pressed = false
	# a narrow toolbar
	tb.resized.disconnect(tb._update_split_buttons); ms.vertical = true; await w(3); im = await grab(); var lb = ms.list_button;
	ok("vertical %s" % ms.size, ms.size.x < 40 and lb.position.y >= g.diagonal_x_minus_y_mirror.position.y + 24 and near(px(im, ms, Vector2(ms.size.x / 2, lb.position.y + .5)), col("border")) and near(px(im, ms, Vector2(3, lb.position.y + .5)), col("band"))); crop(im, ms, "vertical"); ms.vertical = false; tb.resized.connect(tb._update_split_buttons); await w(3)
	# the toolbar can be changed
	tb.set_items(PackedStringArray(["edit_unit_options", "edit_unit", "|", "vertical_mirror", "undo", "mirror_options", "horizontal_mirror"])); await w(5)
	ok("not next to each other", [g.edit_unit, g.edit_unit_options, g.mirror_options, g.vertical_mirror].all(func(b): return b.get_parent() == tb._container and b.theme_type_variation == &"IconButton" and b.size.x >= 24))
	tb.set_items(PackedStringArray(["undo", "horizontal_mirror", "mirror_options", "edit_unit", "edit_unit_options"])); await w(5)
	ok("next to each other", g.mirror_options.get_parent().buttons == [g.horizontal_mirror] and g.edit_unit.get_parent() == g.edit_unit_options.get_parent())
	tb.set_items(MainToolbar.DEFAULT_ITEMS); await w(5); ok("default", g.mirror_options.get_parent().buttons.size() == 4)
	# tooltips
	var bad = []; var count = 0
	for lang in ["en_US", "ja_JP"]:
		Global.set_locale(lang); await w(5)
		for b in get_tree().root.find_children("*", "BaseButton", true, false):
			if b.tooltip_text == "" or b is ToolButton: continue
			var q = await tip(b); count += 1
			var c = q.get_child(0); var lines = b.atr(b.tooltip_text).strip_edges().split("\n", true, 1)
			if not c is ButtonTooltip or not c.has_node("Header") or c.has_node("Body") != (lines.size() > 1) or c.find_children("*", "Label", true, false).any(func(l): return l.get_minimum_size().x > (ButtonTooltip.MAX_LINE_WIDTH + 2) * Global.font_size): bad.append([b.name, lines, c, texts(c), c.find_children("*", "Label", true, false).map(func(l): return l.get_minimum_size().x), Global.font_size, Global.control.theme.get_font_size("font_size", "Label")])
			q.free()
	ok("%s tooltips %s" % [count, bad.slice(0, 5)], bad.is_empty() and count > 300)
	ok("paths are wrapped", ButtonTooltip.break_lines("C:/a_very_long_name".repeat(8), Themes.get_font(), 12).count("\n") >= 2)
	ok("wrapped", texts(await tip(reg))[1] != "" and ButtonTooltip.break_lines("あ".repeat(60), Themes.get_font(), 12).count("\n") >= 2 and ButtonTooltip.break_lines("短い", Themes.get_font(), 12) == "短い")
	reg.get_children().filter(func(c): return c is PopupPanel).map(func(c): c.free())
	done()
