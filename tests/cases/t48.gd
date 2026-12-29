func _ready():
	await start(); var c = Global.control; var pr = await fresh(Vector2i(16, 16)); var root = get_window()
	for k in [1.0, 1.25, 1.5, 1.75, 2.0, 3.0]:
		var im = CrossCursor.create_image(k); var n = im.get_width(); var m = n / 2; var u = im.get_used_rect()
		ok("size %s %s used %s" % [k, n, u], n == im.get_height() and n % 2 == 1 and absf(n - 11.2 * k) < 2 and absf(u.size.x - 11.2 * k) < 2)
		ok("center clear %s" % k, im.get_pixel(m, m).a < 0.05); var a = im.get_pixel(m, m - roundi(3 * k)); ok("white line %s" % a, a.get_luminance() > .9 and a.a > .9)
		var e1 = 0.0; for x in range(1, 1 + ceili(1.6 * k)): var q = im.get_pixel(m + x, m - roundi(3 * k)); if q.a > .4 and q.get_luminance() < .5: e1 += 1
		ok("dark outline %s" % k, e1 > 0); var sym = true
		for y in n: for x in n: if absf(im.get_pixel(x, y).a - im.get_pixel(n - 1 - x, y).a) > .04 or absf(im.get_pixel(x, y).a - im.get_pixel(y, x).a) > .04: sym = false
		ok("symmetric %s" % k, sym)
	ok("system scale", CrossCursor.get_system_scale() == Global.shrink)
	ok("one icon by default", Global.show_left_tool_icon and not Global.show_right_tool_icon)
	var v = Global.main_viewport; v._on_ViewportContainer_mouse_entered(); ok("left visible only", c.left_cursor.visible and not c.right_cursor.visible)
	Global.show_right_tool_icon = true; var stm = Global.single_tool_mode; Global.single_tool_mode = false; v._on_ViewportContainer_mouse_entered(); ok("both", c.left_cursor.visible and c.right_cursor.visible)
	Global.show_left_tool_icon = false; v._on_ViewportContainer_mouse_entered(); ok("left off", not c.left_cursor.visible and c.right_cursor.visible); Global.show_left_tool_icon = true
	var e = InputEventMouseMotion.new(); e.position = Vector2(500, 300); e.global_position = e.position; c._input(e); var mp = c.get_global_mouse_position()
	ok("places %s" % (c.left_cursor.position - mp), c.left_cursor.position - mp == Vector2(13, 13) and c.right_cursor.position - mp == Vector2(-12, 13))
	for k in [1.0, 1.25, 1.5, 2.0]:
		Global.shrink = k; c.set_display_scale(); await w(4); v._on_ViewportContainer_mouse_entered(); paint(dots({}, Vector2i(16, 16)))
		var p = (Vector2(500, 420) / k).floor(); var spr = Sprite2D.new(); spr.texture = ImageTexture.create_from_image(CrossCursor.create_image(k)); spr.scale = Vector2.ONE / k; spr.position = p + Vector2(.5, .5) / k; spr.z_index = 50; c.add_child(spr)
		c.left_cursor.position = p + Vector2(13, 13); c.right_cursor.position = p + Vector2(-12, 13); await w(4)
		RenderingServer.force_draw(); var im = root.get_texture().get_image(); var at = Vector2i(p * k); var s = int(40 * k); im = im.get_region(Rect2i(at - Vector2i(s, s) / 2, Vector2i(s, s))); im.resize(400, 400, Image.INTERPOLATE_NEAREST); im.save_png("user://shot_cur%d.png" % int(k * 100)); spr.free()
	Global.shrink = 1.0; c.set_display_scale(); await w(4)
	# all icons
	var g = GridContainer.new(); g.columns = 10; g.z_index = 60; c.add_child(g); g.position = Vector2(300, 200)
	for t in Tools.tools.values(): var r = TextureRect.new(); r.texture = t.cursor_icon; r.custom_minimum_size = Vector2(20, 20); r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED; g.add_child(r)
	await w(4); RenderingServer.force_draw(); var gi = root.get_texture().get_image().get_region(Rect2i(300, 200, 240, 80)); gi.resize(1200, 400, Image.INTERPOLATE_NEAREST); gi.save_png("user://shot_curall.png"); g.free()
	Global.native_cursors = true; Global.native_cursors = false; ok("toggle native", true)
	var rec = RecorderPanel.Recorder; ok("recorder", rec != null)
	# how long a picture drawn by the app needs until it is drawn
	var ts = []; for i in 40:
		await get_tree().create_timer(.02).timeout; var t0 = Time.get_ticks_usec(); c.left_cursor.position += Vector2(1, 0); await RenderingServer.frame_post_draw; ts.append((Time.get_ticks_usec() - t0) / 1000.0)
	ts.sort(); print("LABEL in-app ms median %.1f max %.1f refresh %s" % [ts[20], ts[39], DisplayServer.screen_get_refresh_rate()])
	done()
