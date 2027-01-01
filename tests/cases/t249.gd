# Replacing colors: the result is on the canvas, and the colors are picked from it
const SZ = Vector2i(24, 20); const R = Color.RED; const G = Color(0, 1, 0); const B = Color.BLUE; const Y = Color(1, 1, 0); const NONE = Color(0, 0, 0, 0)
var t; var c; var pr; var d; var cam; var box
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
func open(multi = false, swap = false):
	var dialog = t.replace_colors_dialog if multi else t.replace_color_dialog
	if is_instance_valid(dialog.node): dialog.node._swap_check_box.set_pressed_no_signal(swap)
	dialog.popup(); d = dialog.node; d._swap_check_box.button_pressed = swap; await w(4)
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
func still(): # the view moves for some frames
	var v = c.get_viewport(); var n = 0
	while n < 4: var was = v.canvas_transform; await w(1); n = n + 1 if v.canvas_transform == was else 0
func pick(q): await still(); await click(screen(q))
func esc(): await key("Escape")
func same(n, s): ok(n + ": nothing of the project is changed", state() == s)
func in_dialog(k): # a key for the dialog, which has the focus after it has been used
	for down in [true, false]:
		var e = InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = down; e.window_id = d.get_window_id()
		if d.visible: d.window_input.emit(e); if d.visible and down and d.dialog_close_on_escape and k == KEY_ESCAPE: d.get_cancel_button().pressed.emit()
	await w(2)
func colors(a, b, i = 0): d._pairs[i].target_button.color = a; d._pairs[i].target_button.color_changed.emit(a); d._pairs[i].new_button.color = b; d._pairs[i].new_button.color_changed.emit(b); await w(2)
func check(n, affect = 0, multi = false, swap = false): # the preview is what the picture looks like afterwards
	var r = R; var g = G; var b = B; if pr.is_indexed(): r = at(4, 3); g = at(7, 3); b = R
	var s = state(); var before = await seen(); await open(multi, swap); d._on_AffectOptionButton_item_selected(affect)
	await colors(r, b); if multi: d._add_assigned_colors(); await colors(g, Color(.5, .2, .9), 1)
	var shown = await seen(); same(n, s); ok(n + ": the preview is visible", shown != before)
	d._preview_check_box.button_pressed = false; ok(n + ": the original without the preview", await seen() == before)
	d._preview_check_box.button_pressed = true; ok(n + ": the preview again", await seen() == shown)
	await cancel(); same(n + ", canceled", s); ok(n + ": the original after canceling", await seen() == before and c.preview_images.is_empty() and not c.is_locked)
	await open(multi, swap); d._on_AffectOptionButton_item_selected(affect); await colors(r, b); if multi: await colors(g, Color(.5, .2, .9), 1)
	var steps = pr.undo_redo.get_current_action(); await accept(); var after = await seen()
	ok(n + ": the same after OK (difference %s)" % near(after, shown), near(after, shown) <= 1); ok(n + ": one step", pr.undo_redo.get_current_action() == steps + 1)
	await undo(); ok(n + ": undone", await seen() == before and all() == s[0]); d._on_AffectOptionButton_item_selected(0)
	if multi: while d._pairs.size() > 1: d._pairs[-1].removed.emit()
	await w(2)
func _ready():
	OS.low_processor_usage_mode = false; await start(); t = Global.top_menu_container; c = Global.canvas; cam = Global.camera; box = Global.main_viewport
	Tools.assign_color(R, 1); Tools.assign_color(B, 2); await build()
	# the preview
	await check("one layer"); await check("swapped", 0, false, true); await check("several colors", 0, true); await check("several colors, swapped", 0, true, true)
	await sel(Rect2i(0, 0, 9, 9)); await check("selection"); await open(); var with_sel = await seen(); d.selection_checkbox.button_pressed = false; ok("the selection can be ignored", await seen() != with_sel); d.selection_checkbox.button_pressed = true; ok("and used again", await seen() == with_sel); await cancel(); c.selection.clear_selection(); await w(2)
	await build(3, 3); await check("all layers of the frame", 1); await check("all frames", 2); await check("the selected one of three layers")
	pr.selected_cels = [[0, 0], [0, 2], [1, 1]]; pr.change_cel(0, 2); await w(2); await check("selected cels")
	pr.layers[2].blend_mode = BaseLayer.BlendModes.MULTIPLY; pr.layers[1].opacity = .5; c.update_all_layers = true; c.queue_redraw(); await check("blend mode and opacity", 1)
	pr.layers[1].visible = false; pr.layers[0].locked = true; c.update_all_layers = true; c.queue_redraw(); await check("hidden and locked layers", 1)
	await open(); d._on_AffectOptionButton_item_selected(1); await w(2); ok("only layers that can be drawn on", c.preview_images.keys() == [pr.frames[0].cels[2]]); d._on_AffectOptionButton_item_selected(0); await cancel()
	await build(1, 1, true); await check("indexed mode"); await check("indexed mode, several colors", 0, true)
	await build(2); var m = pr.frames[0].cels[0]; ok("the cel is smaller than the canvas", m.offset != Vector2i.ZERO); await check("moved cel", 1)
	# folders, effects and tiles
	for blend in [BaseLayer.BlendModes.PASS_THROUGH, BaseLayer.BlendModes.NORMAL]:
		await build(3); var g = GroupLayer.new(pr, "folder"); g.blend_mode = blend; g.opacity = .6; pr.add_layers([g], [3], [[g.new_empty_cel()]]); pr.layers[2].parent = g; pr.layers[1].parent = g; pr.layers[1].blend_mode = BaseLayer.BlendModes.MULTIPLY; await w(3)
		pr.selected_cels = [[0, 2]]; pr.change_cel(0, 2); await w(2); await check("folder %s" % blend); await check("folder %s, all layers" % blend, 1)
	await build(2); pr.layers[1].add_effect(LayerEffect.new("Invert", load("res://src/Shaders/Effects/Invert.gdshaderinc"))); c.update_all_layers = true; c.queue_redraw(); await check("effect", 1)
	var ts = TileSetCustom.new(Vector2i(4, 4), "A"); pr = Project.new([], "T", SZ); pr.tilesets.append(ts); pr.layers.append(LayerTileMap.new(pr, ts, "T")); pr.layers[0].index = 0; pr.frames.append(pr.new_empty_frame()); pr.order_layers(); Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); await w(4)
	pr.frames[0].cels[0].blit_image_to_cel(pic(0, 0)); pr.frames[0].cels[0].update_tilemap(TileSetPanel.TileEditingMode.AUTO); c.update_all_layers = true; c.queue_redraw(); await w(3); await check("tiles")
	# the dialog
	await build(); var s = state(); var z = Global.control.modulate; await open()
	ok("no small preview", not d.aspect_ratio_container.is_visible_in_tree() and d.size.x < 578 * d.content_scale_factor); await get_tree().create_timer(.25).timeout; ok("not darkened", Global.control.modulate == Color.WHITE and z == Color.WHITE)
	ok("preview is on", d._preview_check_box.button_pressed); var a = d._pairs[0]; ok("order", a.get_children().slice(0, 5).map(func(x): return x.get_index()) == [0, 1, 2, 3, 4] and a.target_picker.get_index() == a.target_button.get_index() + 1 and a.new_picker.get_index() == a.new_button.get_index() + 1)
	ok("the color to replace is picked first", a.target_picker.button_pressed and not a.new_picker.button_pressed); await shot("replace_canvas");
	ok("inside of the window", d.is_embedded() and get_window().get_visible_rect().encloses(Rect2(d.position, d.size)))
	var was = d.position; d.position += Vector2i(-60, 40); await w(3); ok("can be moved", d.position == was + Vector2i(-60, 40)); d.position = was
	# the eyedroppers
	var at_ = {}
	for y in SZ.y: for x in SZ.x: at_[pic(0, 0).get_pixel(x, y)] = Vector2i(x, y)
	await pick(at_[G]); ok("picked", a.target_button.color == G and a.new_button.color == B); await pick(at_[Y]); ok("picked again", a.target_button.color == Y and a.target_picker.button_pressed)
	await pick(at_[NONE]); ok("transparent", a.target_button.color == Y); await click(screen(Vector2i(-2, 3))); ok("outside of the picture", a.target_button.color == Y)
	await click(screen(at_[R]), MOUSE_BUTTON_RIGHT); ok("the right button picks nothing", a.target_button.color == Y); ok("the preview follows", c.preview_images[cel()].get_pixelv(at_[Y]) == B)
	a.new_picker.button_pressed = true; ok("only one is on", not a.target_picker.button_pressed and a.new_picker.button_pressed); await pick(at_[R]); ok("the new color", a.new_button.color == R and a.target_button.color == Y)
	await pick(at_[Y]); ok("the original color, not the one of the preview", a.new_button.color == Y); await pick(at_[G])
	a.new_picker.button_pressed = false; await pick(at_[B]); ok("turned off", a.new_button.color == G and a.target_button.color == Y)
	same("pickers", s); a.new_picker.button_pressed = true; await esc(); ok("Esc turns it off", d.visible and not a.new_picker.button_pressed); await esc(); ok("Esc closes", not d.visible); same("Esc", s)
	await open(); await w(2); await in_dialog(KEY_ESCAPE); ok("Esc in the dialog turns it off", d.visible and not d._pairs[0].target_picker.button_pressed); await in_dialog(KEY_ESCAPE); ok("and closes it", not d.visible)
	await open(); WindowFrame.request_close(d); await w(3); ok("close button", not d.visible); same("close button", s); await open(); await colors(R, B); await key("Enter"); ok("Enter confirms", not d.visible and at(at_[R].x, at_[R].y) == B); await undo()
	# rotated and flipped views
	for view in [[.6, Vector2.ONE], [0.0, Vector2(-1, 1)], [PI / 2, Vector2(1, -1)], [-2.2, Vector2(-1, -1)]]:
		cam.camera_angle = view[0]; cam.flip = view[1]; await w(3); await open(); var n = "view %s %s: " % view; var good = true
		for color in [G, Y, B, R]: await pick(at_[color]); good = good and d._pairs[0].target_button.color == color
		ok(n + "picked", good); await cancel()
	cam.reset_view_transform(); await w(2)
	# several rows
	s = state(); await open(true); var first_ = d._pairs[0].target_button.color; d._add_assigned_colors(); await w(2); ok("a new row is picked first", d._pairs[1].target_picker.button_pressed and not d._pairs[0].target_picker.button_pressed); await pick(at_[G]); ok("its color", d._pairs[1].target_button.color == G and d._pairs[0].target_button.color == first_)
	await shot("replace_rows")
	d._pairs[1].removed.emit(); await w(2); ok("removing the row turns it off", d._active_picker == null and d._pairs.size() == 1); await cancel()
	# nothing else can be used
	await open(); d._set_active_picker(null); await w(2); var q = screen(at_[G]); s = state()
	await move(q); await button(q, true); await move(screen(at_[R]), 1); await button(screen(at_[R]), false); await click(q, MOUSE_BUTTON_RIGHT); ok("no tool is active", Tools.active_button == -1); same("drawing", s)
	var tool = Tools._slots[1].tool_node.name; await key("E"); await key("Ctrl+Z"); await key("Ctrl+A"); await key("Delete"); ok("shortcuts do nothing", Tools._slots[1].tool_node.name == tool and not pr.has_selection); same("shortcuts", s)
	TouchGestures.multi_tap.emit(2, q); await w(2); same("tapping", s)
	var timeline = Global.animation_timeline.get_global_rect().get_center(); await click(timeline); same("other panels", s)
	var zoom = cam.zoom; await move(q); await button(q, true, MOUSE_BUTTON_WHEEL_UP); await button(q, false, MOUSE_BUTTON_WHEEL_UP); await w(15); ok("zoomed", cam.zoom > zoom)
	var ofs = cam.offset; await button(q, true, MOUSE_BUTTON_MIDDLE); await move(q + Vector2(30, 10), 4, Vector2(30, 10)); await button(q, false, MOUSE_BUTTON_MIDDLE); ok("moved", cam.offset != ofs); same("view", s)
	d._pairs[0].target_picker.button_pressed = true; cam.offset = Vector2(14, 11); await still(); var mid = Vector2i(-1, -1)
	for y in SZ.y: for x in SZ.x: if pic(0, 0).get_pixel(x, y) in [G, B, Y] and box.get_global_rect().grow(-20).has_point(screen(Vector2i(x, y))) and not Rect2(d.position, d.size).grow(40).has_point(screen(Vector2i(x, y))): mid = Vector2i(x, y)
	await pick(mid); ok("picked in the changed view", mid.x >= 0 and d._pairs[0].target_button.color == pic(0, 0).get_pixelv(mid))
	# saving while the preview is visible
	await colors(R, B); await w(2); ok("the image to save is the original", pr.get_current_cel().get_image().get_pixelv(at_[R] - cel().offset) == R and pr.frames[0].cels[0].preview_image == null)
	var saved = Image.create(SZ.x, SZ.y, false, Image.FORMAT_RGBA8); DrawingAlgos.blend_layers(saved, pr.frames[0]); ok("so is the one to export", saved.get_pixelv(at_[R]) == R)
	var old = pr; await fresh(); ok("another file closes it", not d.visible and c.preview_images.is_empty()); pr = old; same("another file", s); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); await w(4)
	# the topmost color of several layers, and another frame
	await build(3, 2); await open(); d._on_AffectOptionButton_item_selected(1); var good = true; var top
	for y in range(3, 17, 3): for x in range(4, 19, 2):
		top = NONE; for l in [0, 1, 2]: var e = pic(l, 0).get_pixel(x, y); top = e if e.a > 0 else top
		if top.a > 0: await pick(Vector2i(x, y)); good = good and d._pairs[0].target_button.color == top
	ok("the topmost color", good); await colors(R, B); var first = await seen(); pr.selected_cels = [[1, 0]]; pr.change_cel(1, 0); var second = await seen(); ok("the preview follows the frame", second != first and c.preview_images.keys() == [pr.frames[1].cels[2], pr.frames[1].cels[1], pr.frames[1].cels[0]]); d._on_AffectOptionButton_item_selected(0); await cancel()
	ok("drawing works afterwards", c.indicators.visible and get_tree().root.find_children("*", "CanvasDialogInput", true, false).is_empty()); await w(2); s = pr.undo_redo.get_current_action(); await move(screen(Vector2i(5, 5))); await button(screen(Vector2i(5, 5)), true); await button(screen(Vector2i(5, 5)), false); await w(3); ok("a pixel is drawn", pr.undo_redo.get_current_action() == s + 1)
	# the place beside the picture, in the main window and as a window of the system
	for embedded in [true, false]:
		get_tree().root.gui_embed_subwindows = embedded; t.replace_color_dialog.node.queue_free(); await w(2); t.replace_color_dialog.node = null
		cam.fit_to_frame(pr.size); await still(); await open(); await w(3); var n = "embedded: " if embedded else "own window: "; var v = Rect2(d.position, d.size); ok(n + "kind", d.is_embedded() == embedded)
		if not embedded: v.position -= Vector2(get_window().position); v = get_window().get_final_transform().affine_inverse() * v
		var pic_ = d._get_picture_rect(); var mid_ = Rect2((get_window().get_visible_rect().size - v.size) / 2, v.size); ok(n + "beside the picture", v.intersection(pic_).get_area() == 0 and mid_.intersection(pic_).get_area() > 0); ok(n + "inside", get_window().get_visible_rect().encloses(v))
		ok(n + "the place of the picture", pic_.position.distance_to(screen(Vector2(-.5, -.5))) < 1 and pic_.end.distance_to(screen(Vector2(pr.size) - Vector2(.5, .5))) < 1)
		for y in SZ.y: for x in SZ.x: at_[pic(0, 1).get_pixel(x, y)] = Vector2i(x, y)
		await pick(at_[G]); ok(n + "picked", d._pairs[0].target_button.color == G); if not embedded: await shot("replace_main"); d.get_texture().get_image().save_png("user://shot_replace_dialog.png")
		s = state(); await cancel(); same(n, s)
	get_tree().root.gui_embed_subwindows = true; await open(); await cancel()
	# speed
	var big = Image.create(1600, 1200, false, Image.FORMAT_RGBA8); big.fill(R); big.fill_rect(Rect2i(0, 0, 800, 1200), G); var us = Time.get_ticks_usec(); var src = d.Source.new(big, null); var r1 = src.get_result({R.to_abgr32(): B.to_abgr32()} as Dictionary[int, int]); var t1 = Time.get_ticks_usec() - us; us = Time.get_ticks_usec(); src.get_result({R.to_abgr32(): Y.to_abgr32()} as Dictionary[int, int]); print("DBG first ", t1 / 1000, " ms, then ", (Time.get_ticks_usec() - us) / 1000, " ms")
	var r2 = big.duplicate(); d.replace_colors(r2, {R.to_abgr32(): B.to_abgr32()} as Dictionary[int, int]); ok("the same as the slow way", r1.get_data() == r2.get_data())
	done()
