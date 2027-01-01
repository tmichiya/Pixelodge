# The adjustments of the colors show their result on the canvas
const SZ = Vector2i(24, 20); const R = Color(.9, .25, .1); const G = Color(.2, .8, .3, .6); const B = Color(.1, .2, .7); const Y = Color(.5, .5, .5); const NONE = Color(0, 0, 0, 0)
var t; var c; var pr; var d; var box; var cur
func build(layers = 1, frames = 1, indexed = false):
	pr = Project.new([], "P", SZ); if indexed: pr.color_mode = Project.INDEXED_MODE
	for l in layers: pr.layers.append(PixelLayer.new(pr, "L%s" % l)); pr.layers[l].index = l
	for f in frames: pr.frames.append(pr.new_empty_frame())
	pr.order_layers(); Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); await w(4)
	for f in frames: for l in layers: pr.frames[f].cels[l].blit_image_to_cel(pic(l, f))
	c.update_all_layers = true; c.queue_redraw(); await w(3); pr.has_changed = false
func pic(l, f): # every layer has stripes of another width, and holes
	var i = Image.create(SZ.x, SZ.y, false, Image.FORMAT_RGBA8); var colors = [R, G, B, Y, NONE]
	for y in range(2, 18): for x in range(3, 20): i.set_pixel(x, y, colors[((x + f) / (l + 2) + y / 5 + l) % 5])
	return i
func all(): # everything that a preview must not change
	var r = []
	for f in pr.frames: for e in f.cels: if e is PixelCel: r.append([e.image.get_data(), e.offset, e.image.indices_image.get_data() if e.image.is_indexed else 0, e.preview_image])
	return r
func state(): return [all(), pr.undo_redo.get_history_count(), pr.undo_redo.get_current_action(), pr.has_changed, Tools.get_assigned_color(1), Tools.get_assigned_color(2), pr.selected_cels.duplicate()]
func seen(): # the picture as it is displayed, without the background
	await w(2); await RenderingServer.frame_post_draw; await w(1); await RenderingServer.frame_post_draw
	return c.currently_visible_frame.get_texture().get_image().get_data()
func near(a, b): # the largest difference of a channel
	if a.size() != b.size(): return 999
	var m = 0
	for i in a.size(): m = maxi(m, absi(a[i] - b[i]))
	return m
func cancel(): d.get_cancel_button().pressed.emit(); await w(3)
func accept(): d.get_ok_button().pressed.emit(); await w(3)
func send(e): Input.parse_input_event(e); Input.flush_buffered_events(); await w(1)
func screen(q): # the place of a pixel of the picture in the window
	var v = c.get_viewport(); var s = v.get_final_transform() * v.canvas_transform * (Vector2(q) + Vector2(.5, .5))
	return box.get_global_transform() * (s * box.size / Vector2(v.size))
func to_window(q): return get_window().get_final_transform() * q
func move(q, mask = 0, rel = Vector2.ZERO):
	var e = InputEventMouseMotion.new(); e.position = to_window(q); e.global_position = e.position; e.button_mask = mask; e.relative = rel; await send(e)
func button(q, down, b = MOUSE_BUTTON_LEFT):
	var e = InputEventMouseButton.new(); e.position = to_window(q); e.global_position = e.position; e.button_index = b; e.pressed = down
	e.button_mask = (1 << (b - 1)) if down and b <= 3 else 0; await send(e)
func click(q, b = MOUSE_BUTTON_LEFT): await move(q); await button(q, true, b); await button(q, false, b)
func same(n, s): ok(n + ": nothing of the project is changed", state() == s)
func named(n): return d.find_child(n, true, false)
func open(affect = 0): cur.popup(); d = cur.node; await w(4); d.affect_option_button.select(affect); d._on_AffectOptionButton_item_selected(affect); await w(1)
# changes the options of every dialog; i is another set of values
func adjust(n, i = 0):
	var s = d._sliders if "_sliders" in d else []
	match n:
		"unify_hue": d.find_children("*", "", true, false).filter(func(x): return x is ValueSlider and x.max_value == 359)[0].value = 90 + 100 * i
		"adjust_rgb": s[0].value = 30 + 40 * i; s[2].value = -80
		"levels": s[0].value = 30 + 20 * i; s[1].value = 1.6; s[2].value = 190; s[3].value = 10
		"adjust_hsv": d.hue_slider.value = 70 + 50 * i; d.sat_slider.value = 30; d.val_slider.value = 40; d.overflow_check_box.button_pressed = i == 0
		"adjust_brightness_contrast": named("BrightnessSlider").value = 20 - 30 * i; named("ContrastSlider").value = 140; named("TintColor").color = Color(.2, .9, .9); named("TintSlider").value = 50; named("RedShift").value = 25
		"desaturation": named("GButton").button_pressed = i == 0
		"invert_colors": named("GButton").button_pressed = i == 0
		"color_curves": CurveEdit.set_curve_preset(d.curves[d.Channel.RED], 4 - i); CurveEdit.set_curve_preset(d.curves[d.Channel.VALUE], 1 + i)
		"gradient_map": var g = Gradient.new(); g.offsets = [0.0, 1.0]; g.colors = [Color(.1 + .5 * i, 0, .4), Color(1, .9, .2)]; d.gradient_edit.set_gradient(g)
	await w(1)
func check(n, name_, affect = 0):
	n = name_ + ", " + n; var s = state(); var before = await seen(); await open(affect); await adjust(name_); var shown = await seen(); ok(n + ": visible", shown != before)
	await adjust(name_, 1); var second = await seen(); ok(n + ": follows the options", second != shown or (pr.is_indexed() and name_ == "desaturation")); await adjust(name_); ok(n + ": and back", await seen() == shown); same(n, s)
	d._preview_check_box.button_pressed = false; ok(n + ": the original without the preview", await seen() == before); d._preview_check_box.button_pressed = true; ok(n + ": the preview again", await seen() == shown)
	await cancel(); same(n + ", canceled", s); ok(n + ": the original after canceling", await seen() == before and c.preview_images.is_empty() and not c.is_locked)
	await open(affect); await adjust(name_); var steps = pr.undo_redo.get_current_action(); await accept(); var after = await seen()
	ok(n + ": the same after OK (difference %s)" % near(after, shown), near(after, shown) <= 1); ok(n + ": one step", pr.undo_redo.get_current_action() == steps + 1); await undo(); ok(n + ": undone", await seen() == before and all() == s[0])
func many(name_): # the kinds of pictures
	await build(); await check("one layer", name_); await sel(Rect2i(0, 0, 9, 9)); await check("selection", name_)
	await open(); await adjust(name_); var a = await seen(); d.selection_checkbox.button_pressed = false; ok(name_ + ": the selection can be ignored", await seen() != a); d.selection_checkbox.button_pressed = true; ok(name_ + ": and used again", await seen() == a); await cancel(); c.selection.clear_selection(); await w(2)
	await build(3, 2); pr.layers[2].blend_mode = BaseLayer.BlendModes.MULTIPLY; pr.layers[1].opacity = .5; c.update_all_layers = true; c.queue_redraw(); await check("one of several layers", name_); await check("all layers", name_, 1); await check("all frames", name_, 2)
	await build(2, 1, true); await check("indexed mode", name_, 1)
func _ready():
	OS.low_processor_usage_mode = false; await start(); t = Global.top_menu_container; c = Global.canvas; box = Global.main_viewport
	for name_ in ["unify_hue", "adjust_brightness_contrast", "adjust_hsv", "adjust_rgb", "levels", "desaturation", "invert_colors", "color_curves", "gradient_map"]:
		cur = t._effect_dialogs[name_]; await build(); await open(); await adjust(name_); await get_tree().create_timer(.25).timeout
		ok(name_ + ": no small preview", not d.aspect_ratio_container.is_visible_in_tree() and not d.exclusive); ok(name_ + ": not darkened", Global.control.modulate == Color.WHITE); ok(name_ + ": preview is on", d._preview_check_box.button_pressed and d._preview_check_box.is_visible_in_tree())
		var least = d.get_contents_minimum_size(); print("DBG size ", name_, d.size, least); ok(name_ + ": everything fits", d.size.x >= least.x and d.size.y >= least.y and get_window().get_visible_rect().encloses(Rect2(d.position, d.size)))
		ok(name_ + ": beside the picture", Rect2(d.position, d.size).intersection(d._get_picture_rect()).get_area() < 400); await shot("adj_" + name_)
		var s = state(); var q = screen(Vector2i(8, 8)); await move(q); await button(q, true); await move(screen(Vector2i(12, 8)), 1); await button(screen(Vector2i(12, 8)), false); await key("Ctrl+Z"); same(name_ + ": drawing", s)
		var z = Global.camera.zoom; await move(q); await button(q, true, MOUSE_BUTTON_WHEEL_UP); await button(q, false, MOUSE_BUTTON_WHEEL_UP); await w(15); ok(name_ + ": zoomed", Global.camera.zoom != z); Global.camera.fit_to_frame(pr.size); await w(3)
		await key("Escape"); ok(name_ + ": Esc closes", not d.visible); same(name_ + ": Esc", s); await many(name_)
	# animation
	for name_ in ["unify_hue", "adjust_brightness_contrast", "adjust_hsv", "adjust_rgb", "levels"]:
		cur = t._effect_dialogs[name_]; await build(1, 4); pr.selected_cels = [[1, 0]]; pr.change_cel(1, 0); await w(2); var s = state(); await open(2); await adjust(name_)
		var panel = d.animate_panel; var index = {"adjust_brightness_contrast": 3}.get(name_, 0); d.display_animate_dialog(); await w(2); ok(name_ + ": the options are in the window", get_window().get_visible_rect().encloses(Rect2(panel.get_parent().position, panel.get_parent().size))); ok(name_ + ": and not over the picture", Rect2(panel.get_parent().position, panel.get_parent().size).intersection(d._get_picture_rect()).get_area() < 400); if name_ == "adjust_hsv": await shot("adj_animate")
		ok(name_ + ": the frame stays", pr.current_frame == 1 and panel.preview_slider.value == 2); panel._on_PropertyList_item_selected(index); panel.can_animate_button.button_pressed = true; panel.initial_value.value = 5; await w(2); var frames = []
		for f in 4: panel.preview_slider.value = f + 1; await w(2); ok(name_ + ": frame %s" % f, pr.current_frame == f); frames.append(await seen())
		panel.get_parent().hide(); await w(1); await accept(); ok(name_ + ": the frame is shown again", pr.current_frame == 1 and pr.selected_cels == [[1, 0]])
		for f in 4: pr.change_cel(f); await w(2); var now = await seen(); ok(name_ + ": frame %s is the same after OK" % f, near(now, frames[f]) <= 1)
		pr.change_cel(1); await undo(); ok(name_ + ": undone", all() == s[0])
		await open(2); d.display_animate_dialog(); panel.preview_slider.value = 4; await w(2); ok(name_ + ": last frame", pr.current_frame == 3); panel.get_parent().hide(); await cancel(); ok(name_ + ": canceled", pr.current_frame == 1 and all() == s[0]); await w(1)
		await open(2); d.display_animate_dialog(); panel.preview_slider.value = 4; await w(2); panel.get_parent().hide(); d._on_AffectOptionButton_item_selected(1); await w(2); ok(name_ + ": only the current frame", pr.current_frame == 1); d._on_AffectOptionButton_item_selected(0); panel.can_animate_button.button_pressed = false; await cancel()
	# the histogram is the one of the original
	cur = t.levels_dialog; await build(); await open(); var h = range(256).map(func(x): return d._histogram.get_count(x)); await adjust("levels"); await w(3); ok("histogram", h.max() > 0 and h == range(256).map(func(x): return d._histogram.get_count(x))); await cancel()
	# the last effect again
	cur = t.hsv_dialog; await open(); await adjust("adjust_hsv"); await accept(); var once = all(); await undo(); d.confirmed.emit(); await w(3); ok("applied again", all() == once); await undo()
	# speed
	for size_ in [Vector2i(600, 800), Vector2i(2000, 2000), Vector2i(4000, 4000)]:
		pr = await fresh(size_); var big = Image.create(size_.x, size_.y, false, Image.FORMAT_RGBA8); big.fill_rect(Rect2i(10, 10, size_.x - 20, size_.y - 20), R); paint(big); await w(3); cur = t.hsv_dialog; await open(); d.hue_slider.value = 10; await w(3)
		var us = Time.get_ticks_usec(); for i in 10: d.hue_slider.value = 20 + i; await get_tree().process_frame
		var all_ = (Time.get_ticks_usec() - us) / 10000.0; us = Time.get_ticks_usec(); for i in 10: d._refresh_preview()
		print("DBG speed ", size_, " frame ", all_, " ms, effect ", (Time.get_ticks_usec() - us) / 10000.0, " ms"); await cancel()
	done()
