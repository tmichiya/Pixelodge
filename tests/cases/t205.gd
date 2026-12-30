# two fingers move and zoom the view that they touch, and leave nothing of the line of the first one
var last := {}
## The canvas asks Windows for the position of the mouse, which is somewhere else. This draws at the finger instead.
func _input(e):
	if e is InputEventMouse and e.device == InputEvent.DEVICE_ID_EMULATION and is_instance_valid(Global.camera):
		var canvas = Global.canvas; canvas.sprite_changed_this_frame = false; Tools.handle_draw(Vector2i(under(Global.camera, e.position).floor()), e)
		if canvas.sprite_changed_this_frame: canvas.queue_redraw(); canvas.update_selected_cels_textures()
func time(s): await get_tree().create_timer(s).timeout
func send(e): Input.parse_input_event(e); Input.flush_buffered_events()
func raw(at): return get_window().get_final_transform() * at
func down(i, at): var e = InputEventScreenTouch.new(); e.index = i; e.position = raw(at); e.pressed = true; last[i] = at; send(e)
func up(i, canceled := false): var e = InputEventScreenTouch.new(); e.index = i; e.position = raw(last[i]); e.canceled = canceled; last.erase(i); send(e)
func drag(i, at): var e = InputEventScreenDrag.new(); e.index = i; e.position = raw(at); e.relative = raw(at) - raw(last[i]); last[i] = at; send(e)
## moves both fingers in small steps
func glide(a, b, steps := 20):
	var from = [last[0], last[1]]
	for k in range(1, steps + 1): drag(0, from[0].lerp(a, k / float(steps))); drag(1, from[1].lerp(b, k / float(steps))); await w(1)
	await w(2)
func pinch(c, a, b, to = null): var c2 = c if to == null else to; down(0, c - a); await w(1); down(1, c + a); await time(.3); await glide(c2 - b, c2 + b)
func lift(): up(1); up(0); await w(3)
func middle(area): return area.get_global_transform_with_canvas() * (area.size / 2)
## the point of the canvas that is at a position of the window
func under(cam, at): var c = cam.viewport_container; return cam.viewport.canvas_transform.affine_inverse() * (c.get_global_transform_with_canvas().affine_inverse() * at)
func views(): return get_tree().get_nodes_in_group(TouchGestures.VIEW_GROUP).map(func(v): return [v, v.zoom, v.get("offset"), v.get("origin"), v.get("camera_angle")])
func moved(before): return before.filter(func(b): return [b[0], b[0].zoom, b[0].get("offset"), b[0].get("origin"), b[0].get("camera_angle")] != b).map(func(b): return b[0])
## what the screen shows of the layer
func shown(): return Global.canvas.layer_texture_array.get_layer_data(0).get_data()
func near(a, b, d := .02): return a.distance_to(b) < d
func reset(cam): cam.camera_angle = 0; cam.zoom = Vector2(8, 8); cam.offset = Vector2(16, 16); await w(2)

func _ready():
	await start(); await fresh(Vector2i(32, 32)); Global.canvas.set_process_input(false); var cam = Global.camera; var pr = Global.current_project; await reset(cam)
	var smooth = Global.smooth_zoom; Tools.assign_tool("Pencil", MOUSE_BUTTON_LEFT); await w(2); var c = middle(cam.viewport_container); var o = Vector2(60, 0)
	# zoom and move at the same time
	var old = views(); var point = under(cam, c); await pinch(c, o, o * 2, c + Vector2(30, 20)); var p2 = under(cam, c + Vector2(30, 20))
	ok("zoomed %s" % cam.zoom, absf(cam.zoom.x / 16 - 1) < .16); ok("the point stays between the fingers %s %s" % [point, p2], near(point, p2, 1.1))
	var pinned = under(cam, (last[0] + last[1]) / 2); await glide(c + Vector2(-90, 40), c + Vector2(40, 60)); ok("it follows exactly", near(pinned, under(cam, (last[0] + last[1]) / 2)))
	ok("only the touched view moves %s" % [moved(old)], moved(old) == [cam])
	# one finger is left
	up(1); await w(2); var z = cam.zoom; var ofs = cam.offset; var data = cel().image.get_data()
	for k in 5: drag(0, c + Vector2(-60 + k * 20, k * 6)); await w(1)
	ok("the other finger does not draw or move", cel().image.get_data() == data and cam.zoom == z and cam.offset == ofs); up(0); await w(2); ok("nothing is drawn", cel().image.is_invisible())
	# the finger that began the line is lifted first
	await reset(cam); await pinch(c, o, o * 1.5); up(0); await w(1)
	for k in 5: drag(1, c + Vector2(60 - k * 15, k * 6)); await w(1)
	ok("the second finger does not draw", cel().image.is_invisible()); down(0, c + Vector2(-60, 10)); await w(1); z = cam.zoom.x; await time(.3); await glide(c + Vector2(-90, 10), c + Vector2(90, 10)); ok("a new finger continues", cam.zoom.x > z * 1.2); await lift(); ok("nothing is drawn by it", cel().image.is_invisible())
	# unfinished lines of all sorts of tools
	for t in ["Pencil", "Eraser", "LineTool", "RectangleTool", "Bucket", "Spray", "RectSelect", "Lasso"]:
		if not Tools.tools.has(t): ok("tool " + t, false); continue
		Tools.assign_tool(t, MOUSE_BUTTON_LEFT); await reset(cam); paint(dots({Vector2i(16, 16): Color.RED}, Vector2i(32, 32))); await w(2); data = cel().image.get_data(); var picture = shown(); var steps = pr.undo_redo.get_history_count(); var selection = pr.selection_map.get_data()
		down(0, c - o); await w(2); drag(0, c - o * .7); await w(2); drag(0, c - o * .4); await w(2); var busy = Tools.active_button; down(1, c + o); await time(.3); await glide(c - o * 1.5, c + o * 1.5); z = cam.zoom.x; await lift()
		ok("%s is not shown any more" % t, shown() == picture); ok("%s leaves nothing" % t, cel().image.get_data() == data and pr.undo_redo.get_history_count() == steps and pr.selection_map.get_data() == selection and Tools.active_button == -1 and z > 9 and busy == MOUSE_BUTTON_LEFT)
	Tools.assign_tool("Pencil", MOUSE_BUTTON_LEFT); await w(1); paint(dots({}, Vector2i(32, 32))); await w(1); await reset(cam)
	down(0, c - o); await w(2); drag(0, c); await w(2); up(0); await w(2); ok("one finger still draws", not cel().image.is_invisible()); await undo()
	# taps
	var taps = []; var on_tap = (func(n, _p): taps.append(n))
	TouchGestures.multi_tap.connect(on_tap); old = views(); Global.undo_with_tap = false; Global.redo_with_tap = false
	down(0, c - o); down(1, c + o); drag(0, c - o + Vector2(12, 5)); await w(1); up(1); up(0); await w(2); ok("two-finger tap %s %s" % [taps, moved(old)], taps == [2] and moved(old).is_empty())
	down(0, c - o); down(1, c + o); down(2, c); up(1); up(0); up(2); await w(2); ok("three-finger tap %s" % [taps], taps == [2, 3] and moved(old).is_empty())
	taps.clear(); await pinch(c, o, o * 1.5); await lift(); ok("zooming is no tap", taps.is_empty()); TouchGestures.multi_tap.disconnect(on_tap); Global.undo_with_tap = true; Global.redo_with_tap = true
	# twist
	var turned = func(deg): var v = o.rotated(deg_to_rad(deg)); await glide(c - v, c + v)
	Global.rotate_canvas_with_twist = true; await reset(cam); await pinch(c, o, o * 1.01); await turned.call(13); ok("a small tilt does not rotate %s" % cam.camera_angle_degrees, cam.camera_angle == 0); point = under(cam, c)
	await turned.call(60); ok("a twist rotates %s" % cam.camera_angle_degrees, absf(cam.camera_angle_degrees + 45) < 9 and near(point, under(cam, c))); var angle = cam.camera_angle; await lift()
	await pinch(c, o, o * 1.2); ok("the next gesture keeps the angle", cam.camera_angle == angle); await lift()
	Global.rotate_canvas_with_twist = false; await reset(cam); await pinch(c, o, o); await turned.call(60); await lift(); ok("the setting turns it off", cam.camera_angle == 0)
	Global.move_canvas_with_swipe = false; await reset(cam); await pinch(c, o, o * 2, c + Vector2(50, 0)); await lift(); ok("the setting of moving", near(cam.offset, Vector2(16, 16), 1.1) and cam.zoom.x > 12); Global.move_canvas_with_swipe = true
	# whole numbers, with and without smooth zoom
	Global.integer_zoom = true
	for s in [true, false]:
		Global.smooth_zoom = s; await time(.1); await reset(cam); await pinch(c, o, o * 1.6, c + Vector2(20, 0)); await time(.1); ok("whole zoom %s, smooth %s" % [cam.zoom, s], is_equal_approx(cam.zoom.x, roundf(cam.zoom.x)) and cam.zoom.x > 10 and cam.zoom.x < 14 and near(under(cam, c + Vector2(20, 0)), Vector2(16, 16), 1.1)); await glide(c - o * .02, c + o * .02); await time(.1); ok("the smallest is 100%", cam.zoom.x >= 1 and cam.zoom.x == roundf(cam.zoom.x)); await lift()
	Global.integer_zoom = false; Global.smooth_zoom = smooth
	await reset(cam); cam.zoom = Vector2(490, 490); await pinch(c, o, o * 3); ok("largest zoom %s" % cam.zoom, cam.zoom.x <= cam.zoom_in_max.x); await lift()
	# the events of the system for the same gesture
	var magnify = func(): var e = InputEventMagnifyGesture.new(); e.position = raw(c); e.factor = 1.1; send(e); var q = InputEventPanGesture.new(); q.position = raw(c); q.delta = Vector2(9, 0); send(q)
	await reset(cam); await pinch(c, o, o * 1.5); z = cam.zoom; ofs = cam.offset; magnify.call(); await w(4); ok("no second zoom by the system", cam.zoom == z and cam.offset == ofs); await lift()
	await reset(cam); down(0, c - o); down(1, c + o); await w(1); magnify.call(); await time(.3); z = cam.zoom; ofs = cam.offset; ok("the system zooms %s" % z, z.x > 8.1); await glide(c - o * 2, c + o * 2); ok("no second zoom by the fingers", cam.zoom == z and cam.offset == ofs); await lift()
	# moving with one finger
	Global.draw_with_finger = false; await reset(cam); down(0, c); await w(1); drag(0, c + Vector2(40, 0)); await w(2); ok("one finger moves %s" % cam.offset, near(cam.offset, Vector2(11, 16), .1)); up(0); await reset(cam); await pinch(c, Vector2(60, 0), Vector2(60, 0), c + Vector2(80, 0)); ok("two fingers do not move twice as far %s" % cam.offset, cam.offset.x > 5.5 and cam.offset.x < 8.6); await lift(); Global.draw_with_finger = true
	# the other views
	var preview = AnimationPreviewView.new(); preview.size = Vector2(300, 300); preview.position = Vector2(300, 200); preview.texture_size = Vector2i(32, 32); var layer = CanvasLayer.new(); layer.layer = 100; add_child(layer); layer.add_child(preview); cam.remove_from_group(TouchGestures.VIEW_GROUP); await w(3); var a = preview.position + Vector2(150, 150); z = preview.zoom; old = views()
	await pinch(a, o, o * 2, a + Vector2(20, 10)); ok("preview %s, %s" % [preview.zoom / z, preview.offset], absf(preview.zoom / z / 2 - 1) < .16 and near(preview.offset, Vector2(20, 10), 9) and moved(old) == [preview]); up(1); await w(1); ofs = preview.offset; drag(0, a); await w(1); ok("the last finger does not move the preview", preview.offset == ofs); up(0); await w(2); preview.free()
	var frames = SpriteFrameView.new(); frames.size = Vector2(300, 300); frames.position = Vector2(300, 200); layer.add_child(frames); await w(1); frames._sprites = pr.file.sprites; frames.zoom = 4; frames.origin = Vector2(100, 100)
	if frames._sprites: old = views(); await pinch(a, o, o * 2); ok("sprite %s %s" % [frames.zoom, frames.origin], frames.zoom in [7, 8] and moved(old) == [frames] and near(frames.origin, Vector2(150, 150) - Vector2(50, 50) * frames.zoom / 4, 12)); await lift()
	else: ok("sprites", false)
	layer.free(); cam.add_to_group(TouchGestures.VIEW_GROUP); await w(2)
	# a finger outside of the view, a canceled one, and a window of its own
	await reset(cam); old = views(); down(0, Vector2(5, 5)); down(1, Vector2(200, 5)); await time(.3); await glide(Vector2(5, 60), Vector2(300, 5)); await lift(); ok("nothing moves outside of the views", moved(old).is_empty())
	down(0, c); await w(1); up(0, true); await w(1); down(0, c - o); await w(1); ok("no finger is left over", not TouchGestures.has_two_fingers()); up(0); await undo()
	var win = Window.new(); win.size = Vector2i(320, 320); win.visible = false; get_tree().root.add_child(win); var inner = AnimationPreviewView.new(); inner.size = Vector2(300, 300); inner.texture_size = Vector2i(32, 32); win.add_child(inner); win.position = Vector2i(5200, 300); win.show(); await time(.5); z = inner.zoom; old = views()
	var there = func(i, at, pressed, is_drag := false):
		var e = InputEventScreenDrag.new() if is_drag else InputEventScreenTouch.new(); e.index = i; e.position = at
		if not is_drag: e.pressed = pressed
		win.window_input.emit(e)
	there.call(0, Vector2(100, 150), true); there.call(1, Vector2(200, 150), true); await time(.3)
	for k in 6: there.call(0, Vector2(90 - k * 10, 150), true, true); there.call(1, Vector2(210 + k * 10, 150), true, true); await w(1)
	await w(2); ok("a view in its own window %s" % [inner.zoom / z], inner.zoom / z > 1.4 and moved(old) == [inner]); there.call(0, Vector2(40, 150), false); there.call(1, Vector2(260, 150), false); await w(1); ok("no fingers", not TouchGestures.has_two_fingers()); win.free(); await w(2); Global.canvas.set_process_input(true); done()
