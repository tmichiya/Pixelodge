func scr(v): return Global.canvas.get_viewport().canvas_transform * v
func px(): var o = scr(Vector2.ZERO); return Vector2((scr(Vector2(1,0)) - o).length(), (scr(Vector2(0,1)) - o).length())
func _ready():
	await start(); var t = Global.top_menu_container; var c = Global.camera; var pr = await fresh(Vector2i(16, 16)); Global.smooth_zoom = false
	var m = t.project_menu.get_children().filter(func(x): return x is PixelAspectRatioMenu)[0]
	c.zoom = Vector2(10, 10); c.offset = Vector2(8, 8); await w(); ok("1:1", px().is_equal_approx(Vector2(10, 10)))
	await p(t.project_menu, "1:2"); ok("1:2 %s" % px(), px().is_equal_approx(Vector2(10, 20))); m.about_to_popup.emit(); ok("checked", m.is_item_checked(1) and not m.is_item_checked(0)); ok("center", scr(Vector2(8, 8)).is_equal_approx(c.get_viewport_rect().size / 2))
	ok("pixels unchanged", pr.size == Vector2i(16, 16))
	var a = Vector2(100, 50); ok("direction inverse", c.screen_to_canvas_direction(c.canvas_to_screen_direction(a)).is_equal_approx(a))
	var pos = c.get_viewport_rect().size / 2 + Vector2(60, 40); var before = c.get_viewport().canvas_transform.affine_inverse() * pos; c.zoom_camera(1, pos); await w(); ok("zoom keeps the point", (c.get_viewport().canvas_transform.affine_inverse() * pos).distance_to(before) < .01)
	c.camera_angle = PI / 2; await w(); ok("rotated %s" % px(), is_equal_approx(px().y, px().x * 2)); ok("screen stretch", c.get_screen_stretch() == Vector2(2, 1)); await shot("asp_rot"); c.camera_angle = 0
	c.fit_to_frame(pr.size); await w(); ok("fits", c.zoom.y * 2 * 16 <= c.viewport_container.size.y + 1 and scr(Vector2(8, 8)).distance_to(c.get_viewport_rect().size / 2) < 1); paint(dots({Vector2i(3,3): Color.RED, Vector2i(4,4): Color.RED}, Vector2i(16,16))); await shot("asp")
	var ruler = Global.control.find_child("HorizontalRuler", true, false); ok("ruler", ruler != null)
	Global.top_menu_container.get_node("%RotationSlider").value = 90; await w(); ok("slider rotates around the center", scr(Vector2(8, 8)).distance_to(c.get_viewport_rect().size / 2) < 1); Global.top_menu_container.get_node("%RotationSlider").value = 0
	await undo(); ok("undo", is_equal_approx(px().x, px().y) and pr.file.pixel_aspect_ratio == Vector2i.ONE); await redo(); ok("redo", pr.file.pixel_aspect_ratio == Vector2i(1, 2))
	m.id_pressed.emit(m.CUSTOM_ID); await w(3); var d = m.get_children().filter(func(x): return x is ConfirmationDialog)[0]; var s = d.find_children("*", "", true, false).filter(func(x): return x is ValueSlider); s[0].value = 7; s[1].value = 3; d.confirmed.emit(); d.hide(); await w(3); ok("custom", pr.file.pixel_aspect_ratio == Vector2i(7, 3)); m.about_to_popup.emit(); ok("custom checked", m.is_item_checked(m.get_item_index(m.CUSTOM_ID)))
	var path = ProjectSettings.globalize_path("user://asp.pxo"); OpenSave.save_pxo_file(path, true); OpenSave.open_pxo_file(path); await w(5); var q = Global.current_project; ok("pxo", q != pr and q.file.pixel_aspect_ratio == Vector2i(7, 3)); DirAccess.remove_absolute(path); ok("pxo camera", is_equal_approx(px().x / px().y, 7.0 / 3))
	var n = await fresh(Vector2i(16,16)); ok("other file", is_equal_approx(px().x, px().y))
	var v = ViewState.from_current(); ok("view state", v.get_view_transform(c.get_viewport_rect().size).is_equal_approx(c.get_viewport().canvas_transform)); PixelAspectRatioMenu.set_ratio(Vector2i(3, 4)); await w(); v = ViewState.from_current(); ok("view state 3:4", v.get_view_transform(c.get_viewport_rect().size).is_equal_approx(c.get_viewport().canvas_transform))
	var bytes = Edge3Writer.new().write(pr.file); var r = Edge3Parser.new().read(bytes, "x"); ok("edg3", r.file.pixel_aspect_ratio == Vector2i(7, 3))
	done()
