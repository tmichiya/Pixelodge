var cp; var ui
func rects(n):
	return n.get_global_rect()
func overlap():
	var l = []; var items = cp._sliders + [cp.color_buttons.get_node("Squares")] + cp.tools_container.get_children() + cp._model_buttons + [cp.hex_edit]; if cp.shapes_container.is_visible_in_tree(): items.append(cp.shapes_container)
	for i in items.size(): for j in range(i + 1, items.size()):
		var r = rects(items[i]).intersection(rects(items[j])); if items[i].is_visible_in_tree() and items[j].is_visible_in_tree() and r.size.x > .5 and r.size.y > .5: l.append(str(items[i].name) + "+" + items[j].name)
	return l
func click(at, up = true, shift = false):
	var win = cp.get_window(); for d in ([true, false] if up else [true]):
		var e = InputEventMouseButton.new(); e.button_index = 1; e.pressed = d; e.position = win.get_final_transform() * at; e.global_position = e.position; e.shift_pressed = shift; win.push_input(e); await w(1)
func hexof(b := 1): return Tools.get_assigned_color(b).to_html()
func _ready():
	await start(); ui = Global.top_menu_container.main_ui; cp = ui.get_node("Color Picker"); ui.set_control_as_current_tab(cp); await fresh(); await w(10); await shot("p0")
	ok("hsv first", cp._channels.model == 0 and cp.color_picker.picker_shape == ColorPicker.SHAPE_HSV_WHEEL); ok("band 20", cp._sliders[0].get_band_rect().size.y == 20 and cp._sliders[0].size.y == 28); ok("overlap " + str(overlap()), overlap().is_empty())
	ok("letters", cp._sliders.map(func(s): return s.channel_name) == ["H", "S", "V", "A"] and cp._sliders[0].max_value == 360 and cp._sliders[1].max_value == 255)
	# values
	cp._on_color_picker_color_changed(Color("fff5be")); await w(); ok("hsv values %s" % [cp._sliders.map(func(s): return s.value)], cp._sliders.map(func(s): return s.value) == [51.0, 65.0, 255.0, 255.0]); ok("hex " + cp.hex_edit.text, cp.hex_edit.text == "#FFF5BE")
	await shot("p1")
	var g = func(): return cp._sliders.map(func(s): return int(s.value))
	cp._model_buttons[1].pressed.emit(); await w(); ok("rgb %s" % [g.call()], g.call() == [255, 245, 190, 255] and hexof() == "fff5beff" and cp._sliders[0].channel_name == "R"); await shot("p2")
	cp._sliders[2].value = 100; await w(); ok("rgb set " + hexof(), hexof() == "fff564ff")
	cp.set_model(2); await w(); ok("hsl %s" % [g.call()], hexof() == "fff564ff"); cp._sliders[2].value = 128; await w(); ok("hsl set " + hexof(), absf(Tools.get_assigned_color(1).get_luminance() - .9) < .2); await shot("p3")
	cp.set_model(3); await w(); await shot("p4"); ok("okhsl %s" % [g.call()], g.call()[3] == 255)
	# round trips
	seed(3); var bad = 0
	for m in 4:
		cp.set_model(m)
		for i in 150:
			var c = Color.from_rgba8(randi() % 256, randi() % 256, randi() % 256, randi() % 256); if i < 12: c = Color.from_rgba8([0, 255, 128][i % 3], [0, 255, 128][i % 3], [0, 255, 128][i % 3], 255)
			var ch = ColorChannels.new(); ch.model = m; ch.set_color(c); var r = ch.get_color(); if maxi(maxi(absi(r.r8 - c.r8), absi(r.g8 - c.g8)), absi(r.b8 - c.b8)) > 1 or r.a8 != c.a8 or not Array(ch.values).all(is_finite): bad += 1; if bad < 5: print("BAD ", m, c.to_html(), r.to_html(), ch.values)
	ok("round trips %s" % bad, bad == 0)
	# keeps hue
	cp.set_model(0); cp._on_color_picker_color_changed(Color.from_hsv(.5, .6, .8)); await w(); cp._sliders[2].value = 0; await w(); ok("black keeps hue %s" % [g.call()], g.call()[0] == 180 and hexof() == "000000ff"); cp._sliders[0].value = 240; await w(); cp._sliders[2].value = 255; await w(); ok("hue changed while black " + hexof(), Tools.get_assigned_color(1).b8 == 255 and Tools.get_assigned_color(1).r8 < 120)
	cp._sliders[1].value = 0; await w(); cp._sliders[0].value = 120; await w(); ok("gray keeps", g.call()[0] == 120); cp._sliders[1].value = 255; await w(); ok("green " + hexof(), hexof() == "00ff00ff"); cp._sliders[0].value = 360; await w(); ok("360", g.call()[0] == 360 and hexof() == "ff0000ff")
	# alpha
	cp._sliders[3].value = 128; await w(); ok("alpha " + cp.hex_edit.text, hexof() == "ff000080" and cp.hex_edit.text == "#FF000080"); cp._sliders[3].value = 0; await w(); cp._sliders[0].value = 100; await w(); ok("alpha comes back", Tools.get_assigned_color(1).a8 == 255 and g.call()[3] == 255)
	# click and drag in the band
	var s = cp._sliders[0]; var b = s.get_band_rect(); var o = s.global_position; await click(o + b.position + Vector2(b.size.x * .5, 3), false); ok("click sets %s" % s.value, absf(s.value - 180) < 4)
	var mv = InputEventMouseMotion.new(); s.state = s.state; ok("sliding", s.state == 2); var e2 = InputEventMouseButton.new(); e2.button_index = 1; e2.pressed = false; e2.position = o * get_window().content_scale_factor; get_window().push_input(e2); await w(); s.state = 0
	await click(o + Vector2(b.end.x + 14, 14)); await w(); ok("typing", s.state == 3); s._line_edit.text = "200"; s._line_edit.release_focus(); await w(); ok("typed", s.value == 200)
	s._on_value_button_down(1); s._on_value_button_up(); ok("arrow", s.value == 201)
	# hex
	cp._on_hex_edit_text_submitted("#336699"); await w(); ok("hex set", hexof() == "336699ff" and cp.color_picker.color.to_html(false) == "336699"); cp._on_hex_edit_text_submitted("nonsense!"); await w(); ok("hex wrong", hexof() == "336699ff" and cp.hex_edit.text == "#336699"); cp._on_hex_edit_text_submitted("11223344"); await w(); ok("hex alpha", hexof() == "11223344")
	# main and secondary
	Tools.assign_color(Color.RED, 1); Tools.assign_color(Color.BLUE, 2); await w(); ok("red", g.call().slice(0, 3) == [0, 255, 255]); cp.right_color_rect.get_parent().button_pressed = true; await w(); ok("secondary", Tools.picking_color_for == 2 and g.call()[0] == 240 and cp.right_color_rect.get_parent().get_index() > cp.left_color_rect.get_parent().get_index()); await shot("p5")
	cp._sliders[0].value = 60; await w(); ok("changes secondary", hexof(2) == "ffff00ff" and hexof(1) == "ff0000ff"); cp._on_ColorSwitch_pressed(); await w(); ok("switch", hexof(1) == "ffff00ff" and g.call()[0] == 0); cp.left_color_rect.get_parent().button_pressed = true; await w()
	cp._on_ColorDefaults_pressed(); await w(); ok("defaults", hexof(1) == "000000ff" and hexof(2) == "ffffffff"); ok("average", cp.average_color.color.r8 in [127, 128]); ok("menu of colors", cp._color_usage_menu != null)
	ok("pipette", cp.tools_container.get_child(0) is Button and cp.tools_container.get_child(0).is_visible_in_tree()); for t in cp.tools_container.get_children(): ok("size " + t.name, t.size.x >= 24 and t.size.y >= 24)
	# gear menu and shapes
	var m = PopupMenu.new(); add_child(m); var a: Array[Control] = [cp]; ui._fill_menu(m, a); var tx = range(m.item_count).map(func(i): return tr(m.get_item_text(i))); ok("menu " + str(tx), "HSV" in tx and "OKHSL" in tx and "色相の輪と四角" in tx); m.id_pressed.connect(ui._on_menu_id_pressed)
	for k in [1, 2, 3, 0]: m.id_pressed.emit(50 + k); await w(); ok("menu model %s" % k, cp._channels.model == k and cp._model_buttons.filter(func(b): return b.button_pressed) == [cp._model_buttons[k]] and Global.config_cache.get_value("color_picker", "model") == k)
	for round in 2:
		for k in ColorPickerPanel.SHAPE_NAMES:
			m.id_pressed.emit(60 + k); await w(4); var vis = cp.shapes_container.get_children(true).filter(func(c): return c.visible and c.size.x > 2); ok("shape %s %s" % [k, vis.map(func(c): return c.size)], cp.color_picker.picker_shape == k and vis.size() >= 1 and overlap().is_empty() and Global.config_cache.get_value("color_picker", "shape") == k)
			if round == 1: await shot("s%s" % k)
	ui._fill_menu(m, a); ok("checked", m.is_item_checked(m.get_item_index(60 + cp.color_picker.picker_shape))); cp.reset_options(); await w(4); ok("reset", cp.color_picker.picker_shape == ColorPicker.SHAPE_HSV_WHEEL)
	cp.hide_picker_button.button_pressed = false; await w(4); ok("hidden", not cp.shapes_container.visible and cp._sliders[0].is_visible_in_tree()); await shot("hid"); cp.hide_picker_button.button_pressed = true; await w(4)
	cp.color_picker.add_recent_preset(Color.RED); await w(); ok("recent", cp.color_picker.get_recent_presets().size() > 0); await shot("rec")
	# sizes
	ui.make_floating(cp) if ui.has_method("make_floating") else ui.show_in_window(cp); await w(15); var fw = cp.get_window()
	for sz in [Vector2i(130, 500), Vector2i(180, 420), Vector2i(240, 300), Vector2i(310, 460), Vector2i(600, 700), Vector2i(300, 160)]:
		fw.size = Vector2i(Vector2(sz) * get_window().content_scale_factor); await w(8); var sl = cp._sliders[0]; ok("size %s bar %s %s" % [sz, sl.get_band_rect().size.x, overlap()], overlap().is_empty() and sl.get_band_rect().size.x >= 30); ok("padding %s arrows %s shape %s vis %s" % [cp.position, sl.get_global_rect().end.x, cp.shapes_container.size, cp.scroll_container.get_v_scroll_bar().visible], cp.position.x >= 4 and cp.position.x + cp.size.x <= fw.size.x / fw.content_scale_factor - 3 and (not cp.scroll_container.get_v_scroll_bar().visible or sl.get_global_rect().end.x <= cp.scroll_container.get_v_scroll_bar().get_global_rect().position.x + 1))
		if fw != get_window(): fw.get_texture().get_image().save_png("user://shot_f%s.png" % sz.x)
	ui.make_docked(cp); await w(15)
	for sc in [125, 150, 200]:
		get_window().content_scale_factor = sc / 100.0; await w(8); ok("scale %s %s" % [sc, overlap()], overlap().is_empty()); await shot("sc%s" % sc)
	get_window().content_scale_factor = 1.0; await w(5)
	done()
