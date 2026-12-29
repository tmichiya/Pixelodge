var nv; var ui; var f
func ev(type, at, rel = null, dbl = false):
	var e = InputEventMouseButton.new() if rel == null else InputEventMouseMotion.new(); e.position = at; e.global_position = at
	if rel == null: e.button_index = 1; e.pressed = type; e.double_click = dbl
	else: e.relative = rel; e.button_mask = 1
	f._gui_input(e); await w(2)
func mid(): var c = f._corners; return (c[0] + c[2]) / 2
func _ready():
	await start(); var top = Global.top_menu_container; ui = top.main_ui; nv = top.panel_toggles_menu._panels[2][0]; f = nv.visible_area_frame; if not top.panel_toggles_menu.are_shown(2): top.main_toolbar._buttons["toggle_navigator_panel"].pressed.emit()
	await w(10); var pr = await fresh(Vector2i(64, 48)); await w(10); nv.fit(); await w(5); var cam = Global.camera
	cam.zoom = Vector2(30, 30); cam.offset = Vector2(32, 24); await w(5); ok("frame visible", f.is_visible_in_tree() and f._corners.size() == 4)
	var sm = nv.camera; ok("frame size", absf(f._corners[0].distance_to(f._corners[1]) - cam.get_viewport().get_visible_rect().size.x / 30 * sm.zoom.x) < .1); ok("frame center %s %s" % [mid(), f.size / 2], mid().distance_to(f.size / 2) < 1.5); await shot("nv0")
	var o = cam.offset; var m = mid(); await ev(true, m); ok("press inside does not move", cam.offset == o); await ev(true, m + Vector2(10, 6), Vector2(10, 6)); ok("drag %s" % cam.offset, cam.offset.distance_to(o + Vector2(10, 6) / sm.zoom) < .01); ok("follows the mouse", mid().distance_to(m + Vector2(10, 6)) < .1); await ev(false, m); var o2 = cam.offset; await ev(true, m, Vector2(20, 20)); ok("released", cam.offset == o2); await shot("nv1")
	await ev(true, f.size / 2 + Vector2(-sm.zoom.x * 28, 0)); ok("press outside centers %s" % cam.offset, absf(cam.offset.x - 4) < .1); await ev(false, m)
	for a in [[.7, Vector2.ONE, 1], [PI / 2, Vector2(-1, 1), 1], [0, Vector2(1, -1), 1]]:
		cam.camera_angle = a[0]; cam.flip = a[1]; cam.offset = Vector2(32, 24); await w(3); m = mid(); await ev(true, m); await ev(true, m, Vector2(12, -5)); await ev(false, m); ok("rotated %s %s" % a.slice(0, 2), mid().distance_to(m + Vector2(12, -5)) < .1)
		if a[0] == .7: await shot("nv_rot")
	cam.reset_view_transform(); ok("no undo steps", not pr.undo_redo.has_undo()); ok("preview does not move", nv.camera.offset.distance_to(Vector2(32, 24)) < .01)
	nv.frame_button.button_pressed = false; await w(2); ok("frame off", not f.visible and Global.config_cache.get_value("canvas_preview", "show_visible_area") == false); nv.frame_button.button_pressed = true; await w(2); ok("frame on", f.visible)
	# spritesheet mode
	nv._on_OptionButton_item_selected(1); await w(3); ok("sheet hides frame", not f.visible and nv.get_node("VBox/Options").visible); nv._on_HFrames_value_changed(4); nv.fit(); await w(3); ok("fit part %s" % nv.camera.offset, nv.camera.offset == Vector2(8, 24)); await shot("nv_sheet"); nv._on_HFrames_value_changed(1); nv._on_OptionButton_item_selected(0); await w(2); ok("frame again", f.visible)
	# zoom and fit
	nv.fit(); var z = nv.camera.zoom; nv._on_PreviewZoomSlider_value_changed(3.0); await w(1); ok("slider zoom", nv.camera.zoom.x == 3); nv.camera.offset = Vector2(1, 1); nv.fit_button.pressed.emit(); await w(1); ok("fit", nv.camera.zoom == z and nv.camera.offset == Vector2(32, 24))
	var big = await fresh(Vector2i(1500, 1100)); await w(10); nv.fit(); await w(3); ok("big picture fits %s" % nv.camera.zoom, nv.camera.zoom.x < .5 and 1500 * nv.camera.zoom.x <= f.size.x + 1); cam.zoom = Vector2(2, 2); cam.offset = Vector2(700, 500); await w(3); await shot("nv_big")
	# playback
	for i in 3: Global.animation_timeline.add_frame()
	await w(5); big.fps = 20.0; var cur = big.current_frame; var changes = {}
	for sp in [.5, 1.0, 2.0]:
		nv.speed_slider.edit(sp); nv.play_button.button_pressed = true; var last = nv.canvas_preview.frame_index; var n = 0; var t0 = Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 1000:
			await w(1); if nv.canvas_preview.frame_index != last: n += 1; last = nv.canvas_preview.frame_index
		changes[sp] = n; nv.play_button.button_pressed = false
	print("CHANGES ", changes); ok("speeds %s" % changes, changes[.5] in [9, 10, 11] and changes[1.0] in range(18, 23) and changes[2.0] in range(36, 44) and big.fps == 20.0); ok("editor stays", big.current_frame == cur)
	# layout
	for x in [340, 260, 200]: ui.make_floating(nv); await w(10); var win = ui.get_floating_window(nv); win.position = Vector2i(3000, 300); win.size = Vector2i(x, 260); await w(10); ok("inside %s" % x, nv.get_node("VBox/Animation").get_children().all(func(c): return c.get_global_rect().end.x <= nv.get_global_rect().end.x + 1 and c.size.y >= 24) and nv.get_node("VBox/Animation").get_child(0).size.x >= 24); await get_tree().create_timer(.3).timeout; win.get_texture().get_image().save_png("user://shot_nv%s.png" % x)
	done()
