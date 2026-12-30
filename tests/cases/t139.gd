var ap; var ui; var tl
func col(fr, c):
	var pr = Global.current_project; var im = Image.create(pr.size.x, pr.size.y, false, Image.FORMAT_RGBA8); im.fill(c); pr.frames[fr].cels[0].image.copy_from_custom(im, false); if fr == pr.current_frame: Global.canvas.queue_redraw_all_layers()
func vpix(at := Vector2(.5, .5)):
	await secs(.05); var win = ap.get_window(); var im = win.get_texture().get_image(); var r = ap.view.get_picture_area(); var q = win.get_final_transform() * (ap.view.get_global_transform_with_canvas() * (r.position + r.size * at)); return im.get_pixelv(Vector2i(q))
func mouse(node, btn, at, ctrl = false):
	var win = node.get_window(); for d in [true, false]:
		var e = InputEventMouseButton.new(); e.button_index = btn; e.pressed = d; e.ctrl_pressed = ctrl; e.position = win.get_final_transform() * (node.get_global_transform_with_canvas() * at); e.global_position = e.position; win.push_input(e); await w(1)
func near(a, b): return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < .06
func secs(t): await get_tree().create_timer(t).timeout
func wshot(n): await secs(.4); ap.get_window().get_texture().get_image().save_png("user://shot_%s.png" % n)
func _ready():
	await start(); var top = Global.top_menu_container; ui = top.main_ui; tl = Global.animation_timeline; ap = top.panel_toggles_menu._panels[4][0]; await w(10)
	ok("hidden at first", ui.is_control_hidden(ap) and not ap.is_visible_in_tree()); ok("own window", ui.get_floating_window(ap) != null)
	var pr = await fresh(Vector2i(16, 12)); for i in 3: Global.animation_timeline.add_frame()
	await w(5); var cs = [Color.RED, Color.GREEN, Color.BLUE, Color.YELLOW]; for i in 4: col(i, cs[i])
	pr.undo_redo.create_action("x"); pr.undo_redo.commit_action(); pr.selected_cels.clear(); pr.change_cel(1, 0); await w(5)
	var b = top.main_toolbar._buttons["toggle_animation_preview_panel"]; b.pressed.emit(); await w(20); var win = ui.get_floating_window(ap); win.position = Vector2i(3300, 300); await w(20)
	ok("shown %s" % win.size, ap.is_visible_in_tree() and b.button_pressed and win.size.x >= 390); await wshot("ap0")
	# picture
	ok("first frame", ap.playback.frame_index == 0 and near(await vpix(), Color.RED)); var before = [pr.current_frame, Global.camera.zoom, Global.camera.offset, pr.selected_cels.duplicate()]
	ap._step(1); await w(4); ok("step", ap.playback.frame_index == 1 and near(await vpix(), Color.GREEN)); ap._step(1); await w(4); ok("step 2 " + str(await vpix()), near(await vpix(), Color.BLUE)); ap._step(-1); ap._step(-1); ap._step(-1); await w(4); ok("step wraps", ap.playback.frame_index == 3 and near(await vpix(), Color.YELLOW)); ok("label " + ap.frame_label.text, ap.frame_label.text == "4 / 4")
	# live drawing
	ap._step(-1); ap._step(-1); await w(4); Tools.assign_tool("Pencil", 1); await w(); Tools.assign_color(Color.WHITE, 1); var n = Tools.get_tool(1).tool_node; n.draw_start(Vector2i(8, 6)); await w(1); n.draw_move(Vector2i(10, 6)); Global.canvas.queue_redraw(); Global.canvas.update_selected_cels_textures(); await w(3); ok("live before release", near(await vpix(Vector2(8.5 / 16, 6.5 / 12)), Color.WHITE)); n.draw_end(Vector2i(10, 6)); await w(4); print("PIX ", at(8,6), at(10,6), Tools.get_assigned_color(1)); ok("live after", near(await vpix(Vector2(8.5 / 16, 6.5 / 12)), Color.WHITE)); await undo(); await w(4); ok("undo seen", near(await vpix(Vector2(8.5 / 16, 6.5 / 12)), Color.GREEN))
	# playing
	pr.fps = 20.0; ap.play_button.pressed.emit(); var seen = {}; var t0 = Time.get_ticks_msec(); var changes = 0; var last = ap.playback.frame_index
	while Time.get_ticks_msec() - t0 < 1000:
		await w(1); seen[ap.playback.frame_index] = 1; if ap.playback.frame_index != last: changes += 1; last = ap.playback.frame_index
	ok("plays %s %s" % [seen.keys(), changes], seen.size() == 4 and changes in range(18, 23)); ok("editor untouched", [pr.current_frame, Global.camera.zoom, Global.camera.offset, pr.selected_cels.duplicate()] == before and tl.animation_timer.is_stopped()); ok("pause icon", ap.play_button.icon == ap.PAUSE_ICON)
	ap.speed_slider.edit(.5); changes = 0; t0 = Time.get_ticks_msec(); 
	while Time.get_ticks_msec() - t0 < 1000:
		await w(1); if ap.playback.frame_index != last: changes += 1; last = ap.playback.frame_index
	ok("half speed %s" % changes, changes in range(8, 13) and pr.fps == 20.0); ap.speed_slider.edit(2.0); changes = 0; t0 = Time.get_ticks_msec(); 
	while Time.get_ticks_msec() - t0 < 1000:
		await w(1); if ap.playback.frame_index != last: changes += 1; last = ap.playback.frame_index
	ok("double speed %s" % changes, changes in range(35, 44)); ap.speed_slider.edit(1.0); ap.play_button.pressed.emit(); await w(3); ok("paused", not ap.playback.is_playing and ap.play_button.icon == ap.PLAY_ICON)
	ap.playback.play_once(); await w(1); ok("once starts at 0", ap.playback.frame_index == 0 and ap.playback.is_playing); await secs(.5); ok("once ends", ap.playback.frame_index == 3 and not ap.playback.is_playing)
	# fps
	var s1 = tl.fps_slider; var s2 = ap.frame_rate_slider; pr.fps = 12.0; await w(3); ok("same value", s1.slider.value == 12 and s2.slider.value == 12 and s1.slider.get_value_text(12) == "12 FPS"); var uv = pr.undo_redo.get_version()
	s2.list_button.get_popup().about_to_popup.emit(); ok("list", s2.list_button.get_popup().item_count == 7 and s2.list_button.get_popup().is_item_checked(2) and s2.list_button.get_popup().get_item_text(4) == "24 FPS"); s2.list_button.get_popup().id_pressed.emit(4); await w(2); ok("preset", pr.fps == 24 and s1.slider.value == 24); await undo(); ok("undo fps %s" % pr.fps, pr.fps == 12 and s1.slider.value == 12 and s2.slider.value == 12); await redo(); ok("redo fps", pr.fps == 24 and s1.slider.value == 24); await undo(); await secs(1)
	await mouse(s1.slider, 4, Vector2(20, 12)); await mouse(s1.slider, 4, Vector2(20, 12)); ok("wheel %s" % pr.fps, pr.fps == 14 and s2.slider.value == 14); await undo(); ok("wheel undone together %s" % pr.fps, pr.fps == 12); await secs(1)
	await mouse(s2.slider, 5, Vector2(20, 12)); ok("wheel in window %s" % pr.fps, pr.fps == 11); await undo(); await secs(1); await mouse(s1.slider, 4, Vector2(20, 12), true); ok("ctrl wheel %s" % pr.fps, is_equal_approx(pr.fps, 12.1) and s1.slider.get_value_text(12.1) == "12.1 FPS"); await undo(); await secs(1)
	await mouse(s1.slider, 1, Vector2(20, 12)); ok("typing", s1.slider.state == 3); s1.slider._line_edit.text = "29.5"; s1.slider._line_edit.release_focus(); await w(3); ok("typed %s" % pr.fps, pr.fps == 29.5 and s2.slider.value == 29.5); await undo(); ok("typed undone", pr.fps == 12); await secs(1)
	s1.slider._on_value_button_down(1); s1.slider._on_value_button_up(); ok("arrow %s" % pr.fps, pr.fps == 13); await undo(); await secs(1)
	s1.slider.drag_started.emit(); s1.slider.value = 13; s1.slider.value = 17; await w(1); ok("drag live %s" % pr.fps, pr.fps == 17 and s2.slider.value == 17); s1.slider.value = 20; s1.slider.drag_ended.emit(true); await w(1); await undo(); ok("drag one step", pr.fps == 12); await redo(); ok("drag redo", pr.fps == 20); await undo()
	s1.slider._line_edit.grab_focus(); await w(2); s1.slider._line_edit.text = "33"; var other = await fresh(); ok("typing ends with the project %s %s" % [pr.fps, other.fps], pr.fps == 33 and other.fps != 33 and s1.slider.state == 0 and s1.slider.value == other.fps); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); await w(5); await undo(); ok("undone", pr.fps == 12)
	pr.fps = 23.976; await w(3); ok("odd rates are kept", is_equal_approx(pr.fps, 23.976)); pr.fps = 12.0
	# timeline playback adapts
	pr.fps = 1.0; tl.play_forward.button_pressed = true; await w(3); var left = tl.animation_timer.time_left; s1.edit(10.0); ok("rest is scaled %s %s" % [left, tl.animation_timer.time_left], left > .8 and tl.animation_timer.time_left < .11); await secs(.35); ok("timeline plays on", tl.is_animation_running); tl.play_forward.button_pressed = false; await w(3)
	# view
	ap.playback.stop(); ap.playback.frame_index = 0; pr.selected_cels.clear(); pr.change_cel(0, 0); await w(3); col(0, Color.RED); var im = cel().image; im.set_pixel(0, 0, Color.WHITE); Global.canvas.queue_redraw_all_layers(); await w(4); var c0 = Vector2(.5 / 16, .5 / 12); var pos = {"": c0, "h": Vector2(1 - c0.x, c0.y), "v": Vector2(c0.x, 1 - c0.y)}
	ok("corner", near(await vpix(c0), Color.WHITE)); ap.view.flip_h = true; await w(2); ok("flip h", near(await vpix(pos.h), Color.WHITE) and near(await vpix(c0), Color.RED)); ap.view.flip_h = false; ap.view.flip_v = true; await w(2); ok("flip v", near(await vpix(pos.v), Color.WHITE)); ap.view.flip_v = false
	ap.view.quarter_turns += 1; await w(2); ok("rotated", near(await vpix(Vector2(1 - .5 / 12, .5 / 16)), Color.WHITE) and ap.view.get_picture_area().size.x < ap.view.get_picture_area().size.y); await wshot("ap_rot"); ap.view.flip_h = true; await w(2); ok("rotated flipped", near(await vpix(Vector2(.5 / 12, .5 / 16)), Color.WHITE)); ap.view.flip_h = false; ap.view.tile_h = true; ap.view.zoom_at(ap.view.size / 2, -1); ap.view.zoom_at(ap.view.size / 2, -1); await w(2); ok("rotated tile", near(await vpix(Vector2(-.5 / 12, .5 / 16)), Color.WHITE)); await wshot("ap_rt"); ap.view.quarter_turns = 0; await w(2)
	ok("tile h", near(await vpix(Vector2(1 + c0.x, c0.y)), Color.WHITE) and not near(await vpix(Vector2(c0.x, 1 + c0.y)), Color.WHITE)); ap.view.tile_v = true; await w(2); ok("tile both", near(await vpix(Vector2(1 + c0.x, 1 + c0.y)), Color.WHITE)); await wshot("ap_tile"); ap.view.tile_h = false; ap.view.tile_v = false; ap.view.fit(); await w(2)
	var z = ap.view.zoom; await mouse(ap.view, 4, ap.view.size * .3); ok("wheel zoom", ap.view.zoom > z and ap.zoom_label.text == "%s%%" % roundi(ap.view.zoom * 100)); ap._create_view_buttons; ap.view.fit(); ok("fit", ap.view.zoom == z and ap.view.offset == Vector2.ZERO)
	ap._set_background_color(Color.MAGENTA); im.fill(Color(0, 0, 0, 0)); Global.canvas.queue_redraw_all_layers(); await w(4); ok("background %s" % await vpix(), near(await vpix(), Color.MAGENTA) and not ap.checker_button.button_pressed); ap.checker_button.button_pressed = true; await w(2); ok("checker", not near(await vpix(), Color.MAGENTA)); im.fill(Color.RED); Global.canvas.queue_redraw_all_layers()
	# motions
	tl.motion_bar.add_motion(pr.get_motions()[-1]); await w(5); ok("follows the motion", ap.playback.get_motion() == pr.get_motions()[1] and ap.frame_label.text == "1 / 1"); ap._fill_source_list(); var pop = ap.source_button.get_popup(); ok("list %s" % pop.item_count, pop.item_count == 6); ap._on_source_selected(1); await w(3); ok("chosen motion", ap.frame_label.text == "1 / 4" and ap.source_button.text == pr.get_motions()[0].name); ap.playback.play(); await secs(.5); ok("plays other motion", pr.get_current_motion() == pr.get_motions()[1]); await wshot("ap1")
	# order
	var mo = pr.get_motions()[0]; mo.play_order = 2; ap.playback.play_once(); var o = []; last = -1; pr.fps = 15.0
	while ap.playback.is_playing:
		if ap.playback.frame_index != last: last = ap.playback.frame_index; o.append(last)
		await w(1)
	ok("ping pong %s" % [o], o == [0, 1, 2, 3, 2, 1, 0]); mo.play_order = 0; pr.frames[1].is_included = false; ap.playback.play_once(); o = []; last = -1
	while ap.playback.is_playing:
		if ap.playback.frame_index != last: last = ap.playback.frame_index; o.append(last)
		await w(1)
	ok("left out frame %s" % [o], o == [0, 2, 3]); pr.frames[1].is_included = true; pr.frames[1].duration = 6.0; ap.playback.play(); ap.playback.frame_index = 1; ap.playback._time = 0; await secs(.3); ok("durations", ap.playback.frame_index == 1); await secs(.2); ok("durations 2", ap.playback.frame_index != 1); pr.frames[1].duration = 1.0; ap.playback.stop()
	# clip
	var sp = pr.file.sprites; var part = SpritePart.new(); part.asset = pr; part.frame = pr.frames[0]; part.rect = Rect2i(0, 0, 16, 12); sp.edit("a", func(): var cl = sp.get_current(); cl.size = Vector2i(20, 20); var f = SpriteClipFrame.new(); f.parts[cl.layers[0].id] = part; cl.frames.append(f); cl.frames.append(SpriteClipFrame.new()))
	await w(3); ap._on_source_selected(100000); await w(4); ok("clip %s" % ap.frame_label.text, ap.frame_label.text == "1 / 2" and ap.view.texture_size == Vector2i(20, 20)); ok("clip picture %s" % await vpix(), near(await vpix(), Color.RED)); pr.selected_cels.clear(); pr.change_cel(0, 0); await w(8); n.draw_start(Vector2i(8, 6)); await w(1); Global.canvas.queue_redraw(); await secs(.3); ok("clip live %s" % await vpix(Vector2(10.5 / 20, 10.5 / 20)), near(await vpix(Vector2(10.5 / 20, 10.5 / 20)), Color.WHITE)); n.draw_end(Vector2i(8, 6)); await w(5); await wshot("ap_clip")
	sp.undo(); await w(3); ok("undone clip", ap.playback.frame_index == 0 and ap.frame_label.text in ["0 / 0", "1 / 1"] or ap.playback.get_clip() != null); print("LABEL ", ap.frame_label.text); ap._step(1); ap.playback.play(); await w(5); ap.playback.play_once(); await w(5); sp.redo(); await w(5)
	# hidden, other projects
	b.pressed.emit(); await w(5); ok("hides", not ap.is_visible_in_tree()); b.pressed.emit(); await w(10); await fresh(Vector2i(30, 5)); await w(6); ok("other project", ap.view.texture_size == Vector2i(30, 5) and ap.playback.source == 0 or ap.view.texture_size == Global.current_project.file.sprites.clips[0].size); ap._on_source_selected(0); await w(3); ok("fps of project %s" % s1.slider.value, s1.slider.value == Global.current_project.fps)
	# big picture smaller than 100%
	await fresh(Vector2i(900, 700)); await w(6); ok("big fits %s" % ap.view.zoom, ap.view.zoom < 1 and ap.view.get_picture_area().size.x <= ap.view.size.x + 1)
	# narrow
	for x in [420, 300, 230, 180]: win.size = Vector2i(x, 440); await w(10); var kids = ap.find_children("*", "HFlowContainer", true, false); ok("narrow %s %s" % [x, win.size], s2.is_visible_in_tree() and ap.get_global_rect().grow(1).encloses(s2.get_global_rect()) and kids.all(func(k): return k.get_children().all(func(c): return ap.get_global_rect().grow(1).intersects(c.get_global_rect()) and c.get_global_rect().end.x <= ap.get_global_rect().end.x + 1))); await wshot("ap_n%s" % x)
	ui.make_floating(tl); await w(15); var tw = ui.get_floating_window(tl); tw.position = Vector2i(2700, 200)
	for x in [1000, 560, 460, 388]: tw.size = Vector2i(x, 300); await w(15); ok("fps in timeline %s %s %s" % [x, tl.size.x, s1.get_global_rect()], s1.visible == (x == 1000) and (x < 1000 or s1.get_global_rect().end.x <= tl.get_global_rect().end.x + 1 and s1.size.x > 80)); if x < 1000: ok("play visible %s" % x, x < 460 or tl.playback_scroll_container.get_global_rect().intersects(tl.play_forward.get_global_rect())); await secs(.3); tw.get_texture().get_image().save_png("user://shot_tl%s.png" % x)
	ui.make_docked(tl); await w(10); ui.make_docked(ap); await w(10); ok("docks", ap.is_visible_in_tree() and ui.get_floating_window(ap) == null); await shot("ap_dock"); ok("size of buttons", ap.find_children("*", "Button", true, false).all(func(x): return x.size.x >= (20 if x.get_parent() is SplitButton else 24) and x.size.y >= 24 or not x.is_visible_in_tree()))
	done()
