func hold(k: String, down: bool):
	var e = InputEventKey.new(); e.keycode = OS.find_keycode_from_string(k); e.physical_keycode = e.keycode; e.pressed = down
	e.ctrl_pressed = k == "Ctrl" and down; e.shift_pressed = k == "Shift" and down; e.alt_pressed = k == "Alt" and down
	Input.parse_input_event(e); Input.flush_buffered_events()
func mouse(pos, btn := -1, mask := 0):
	var e
	if btn >= 0: e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = btn == 1
	else: e = InputEventMouseMotion.new(); e.relative = Vector2(20, 0)
	e.position = pos; e.global_position = pos; e.button_mask = mask; Input.parse_input_event(e); Input.flush_buffered_events(); await w(2)
func drag(a: Control, b: Control, frac: Vector2, keys: Array):
	var p0 = a.get_global_rect().get_center(); var p1 = b.get_global_rect().position + b.size * frac
	await mouse(p0); await mouse(p0, 1, 1); await mouse(p0 + Vector2(12, 0), -1, 1); await mouse(p0 + Vector2(25, 0), -1, 1)
	for k in keys: hold(k, true)
	await mouse(p1, -1, 1); await mouse(p1 + Vector2(1, 0), -1, 1); var data = get_viewport().gui_get_drag_data(); var hl = Global.animation_timeline.drag_highlight.visible
	if data == null or not hl: print("DBG drag ", data, hl, a.get_global_rect(), b.get_global_rect(), get_viewport().gui_get_hovered_control(), get_viewport().get_visible_rect()); ok("drag is possible", false)
	get_viewport().gui_cancel_drag(); await w(1)
	if data != null and hl: b._drop_data(b.size * frac, data)
	await mouse(p1, 0, 0)
	for k in keys: hold(k, false)
	await w(3)
func fb(i): return Global.animation_timeline.frame_hbox.get_child(i)
func cb(f, l): var v = Global.animation_timeline.cel_vbox; return v.get_child(v.get_child_count() - 1 - l).get_child(f)
func lb(l): var v = Global.animation_timeline.layer_vbox; return v.get_child(v.get_child_count() - 1 - l).main_button
func cols(pr, l := 0): return pr.frames.map(func(f): var im = f.cels[l].get_image(); return im.get_pixel(0, 0).to_html(false).left(6) if im.get_width() > 1 else "-")
func names(pr): return pr.layers.map(func(l): return l.name)
const C = [Color.RED, Color.GREEN, Color.BLUE]
func scene():
	var pr = await fresh(Vector2i(8, 6))
	for i in 2: Global.animation_timeline.add_frame(); await w()
	for i in 3: pr.change_cel(i, 0); paint(dots({Vector2i(0, 0): C[i]})); await w()
	pr.selected_cels.clear(); pr.change_cel(0, 0); await w(4); return pr
const R = "ff0000"; const G = "00ff00"; const B = "0000ff"
func _ready():
	await start(); get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1700, 1400); await w(20); get_window().position = Vector2i(6000, 100); await w(10); print("DBG mouse ", DisplayServer.mouse_get_position(), " buttons ", DisplayServer.mouse_get_button_state(), " touch ", DisplayServer.is_touchscreen_available()); print("DBG win ", get_window().size, get_window().position); var pr = await scene(); ok("start %s" % [cols(pr)], cols(pr) == [R, G, B])
	var n0 = pr.frames.size()
	await drag(fb(0), fb(2), Vector2(.8, .5), []); ok("move frame %s" % [cols(pr)], cols(pr) == [G, B, R]); await undo()
	await drag(fb(0), fb(2), Vector2(.8, .5), ["Ctrl"]); ok("duplicate frame %s" % [cols(pr)], cols(pr) == [R, G, B, R]); ok("not linked", pr.frames[3].cels[0].link_set == null); await undo(); ok("undo %s" % [cols(pr)], cols(pr) == [R, G, B])
	pr.selected_cels.clear(); pr.change_cel(2, 0); await w()
	await drag(fb(2), fb(0), Vector2(.2, .5), ["Ctrl"]); ok("duplicate to the start %s" % [cols(pr)], cols(pr) == [B, R, G, B]); await undo()
	pr.selected_cels.clear(); pr.change_cel(0, 0); await w()
	await drag(fb(0), fb(1), Vector2(.8, .5), ["Ctrl", "Shift"]); ok("linked frame %s" % [cols(pr)], cols(pr) == [R, G, R, B] and pr.frames[2].cels[0].link_set != null and pr.frames[2].cels[0].get_image() == pr.frames[0].cels[0].get_image()); await undo(); ok("undo link", pr.frames[0].cels[0].link_set == null and cols(pr) == [R, G, B]); await redo(); ok("redo link", pr.frames[2].cels[0].link_set != null and pr.frames[2].cels[0].link_set.cels.size() == 2); await undo()
	pr.selected_cels.clear(); pr.change_cel(0, 0); await w()
	await drag(fb(0), fb(2), Vector2(.8, .5), ["Alt"]); ok("swap frame %s" % [cols(pr)], cols(pr) == [B, G, R]); await undo()
	# cels
	pr.selected_cels.clear(); pr.change_cel(0, 0); await w()
	await drag(cb(0, 0), cb(2, 0), Vector2(.8, .5), ["Ctrl"]); ok("duplicate cel %s" % [cols(pr)], cols(pr) == [R, G, R]); await undo(); ok("undo %s" % [cols(pr)], cols(pr) == [R, G, B])
	pr.selected_cels.clear(); pr.change_cel(0, 0); await w()
	await drag(cb(0, 0), cb(2, 0), Vector2(.8, .5), ["Ctrl", "Shift"]); ok("linked cel %s" % [cols(pr)], cols(pr) == [R, G, R] and pr.frames[2].cels[0].link_set != null and is_same(pr.frames[2].cels[0].link_set, pr.frames[0].cels[0].link_set) and pr.frames[0].cels[0].get_image() == pr.frames[2].cels[0].get_image()); await undo(); ok("undo %s" % [cols(pr)], cols(pr) == [R, G, B] and pr.frames[2].cels[0].link_set == null and pr.frames[0].cels[0].link_set == null)
	await redo(); ok("redo", pr.frames[2].cels[0].link_set != null and pr.frames[0].cels[0].link_set.cels.size() == 2 and cb(2, 0) != null); await undo()
	pr.selected_cels.clear(); pr.change_cel(0, 0); await w()
	await drag(cb(0, 0), cb(2, 0), Vector2(.8, .5), ["Alt"]); ok("swap cel %s" % [cols(pr)], cols(pr) == [B, G, R]); await undo()
	await drag(cb(0, 0), cb(2, 0), Vector2(.8, .5), ["Shift"]); ok("shift still clones %s" % [cols(pr)], cols(pr) == [R, G, R]); await undo()
	await drag(cb(0, 0), cb(2, 0), Vector2(.8, .5), []); ok("move cel %s" % [cols(pr)], cols(pr) == [G, B, R]); await undo()
	if OS.get_environment("SHOT"): return
	# layers
	Global.animation_timeline.on_add_layer_list_id_pressed(0); await w(); Global.animation_timeline.on_add_layer_list_id_pressed(1); await w(3); pr.layers[0].name = "A"; pr.layers[1].name = "B"; pr.layers[2].name = "G"; pr.selected_cels.clear(); pr.change_cel(0, 0); await w(4)
	var u0 = names(pr); print("DBG ", u0)
	await drag(lb(0), lb(1), Vector2(.5, .1), ["Ctrl"]); var nn = names(pr); ok("duplicate layer %s" % [nn], nn.size() == 4 and nn[2].begins_with("A (") and pr.layers[2].parent == pr.layers[1].parent and cols(pr, 2) == [R, G, B]); ok("own images", pr.frames[0].cels[2].get_image() != pr.frames[0].cels[0].get_image()); await undo(); ok("undo layer", names(pr) == u0)
	pr.selected_cels.clear(); pr.change_cel(0, 0); await w(3)
	await drag(lb(0), lb(2), Vector2(.5, .5), ["Ctrl"]); nn = names(pr); ok("duplicate into a group %s" % [nn], nn.size() == 4 and nn[2].begins_with("A (") and pr.layers[2].parent == pr.layers[3]); 
	pr.selected_cels.clear(); pr.change_cel(0, 3); await w(3); var before = names(pr).size(); var kids = pr.layers[3].get_child_count(true)
	await drag(lb(3), lb(0), Vector2(.5, .9), ["Ctrl"]); nn = names(pr); ok("duplicate a group %s" % [nn], nn.size() == before + kids + 1 and pr.layers[kids] is GroupLayer and pr.layers[0].parent == pr.layers[kids]); await undo(); ok("undo group", names(pr).size() == before); await undo()
	pr.selected_cels.clear(); pr.change_cel(0, 1); await w(3); Global.animation_timeline._on_CloneLayer_pressed(); await w(3); ok("menu %s" % [names(pr)], names(pr).size() == 4 and names(pr)[2].begins_with("B (")); await undo()
	pr.selected_cels.clear(); pr.change_cel(0, 0); await w(3); await drag(lb(0), lb(1), Vector2(.5, .1), []); ok("move layer %s" % [names(pr)], names(pr).size() == 3 and names(pr)[0] == "B"); await undo()
	# edit unit
	var eu = Tools.edit_unit; eu.active = 0; eu.set_unit(1, EditUnit.Mode.SIZE, Vector2i(4, 4)); eu.set_unit(2, EditUnit.Mode.SIZE, Vector2i(2, 2))
	ok("off", eu.expand(Vector2i(1, 1), Vector2i(5, 5)) == ([Vector2i(1, 1), Vector2i(5, 5)] as Array[Vector2i])); hold("Ctrl", true); ok("ctrl turns on", eu.expand(Vector2i(1, 1), Vector2i(5, 5)) == ([Vector2i(0, 0), Vector2i(7, 7)] as Array[Vector2i])); eu.active = 1; ok("ctrl turns off", eu.expand(Vector2i(1, 1), Vector2i(5, 5))[0] == Vector2i(1, 1)); hold("Ctrl", false); eu.active = 0
	hold("Ctrl", true); ok("moves do not use it by default", eu.snap_distance(Vector2i(1, 1), Vector2i(4, 4)) == Vector2i(4, 4)); hold("Ctrl", false)
	pr = await fresh(Vector2i(16, 16)); Tools.assign_tool("RectangleTool", MOUSE_BUTTON_LEFT); await w()
	var t = Tools.get_tool(MOUSE_BUTTON_LEFT).tool_node; Tools.assign_color(Color.RED, MOUSE_BUTTON_LEFT); t.draw_start(Vector2i(1, 1)); hold("Ctrl", true); await w(); t.draw_move(Vector2i(5, 5)); t.draw_end(Vector2i(5, 5)); hold("Ctrl", false); await w(); var ur = cel().get_image().get_used_rect(); ok("rectangle in blocks %s" % ur, Rect2i(ur.position + cel().offset, ur.size) == Rect2i(0, 0, 8, 8))
	# preset
	Keychain.change_profile(Keychain.profiles.find_custom(func(x): return x.name == Edge3ShortcutProfile.PROFILE_NAME)); hold("Ctrl", true); ok("preset move unit 1", eu.snap_distance(Vector2i(1, 1), Vector2i(4, 4)) == Vector2i(5, 5) and not Input.is_action_pressed("transform_snap_grid")); eu.ignore_held_actions(EditUnit.MOVE_ACTIONS); ok("ignored", eu.snap_distance(Vector2i(1, 1), Vector2i(4, 4)) == Vector2i(4, 4)); hold("Ctrl", false); await w(); hold("Ctrl", true); ok("pressed again", eu.snap_distance(Vector2i(1, 1), Vector2i(4, 4)) == Vector2i(5, 5)); hold("Ctrl", false)
	hold("Alt", true); ok("preset unit 2", eu.expand(Vector2i(1, 1), Vector2i(2, 2)) == ([Vector2i(0, 0), Vector2i(3, 3)] as Array[Vector2i]) and not Input.is_action_pressed("shape_displace")); hold("Alt", false)
	Keychain.change_profile(Keychain.profiles.find_custom(func(x): return x.name == "Default"))
	# rotation
	var h = Global.canvas.selection.transformation_handles; h.pivot = Vector2(4, 4); h.drag_start = Vector2(8, 4); var rot = func(deg, base := 0.0): var tr0 = Transform2D(deg_to_rad(base), Vector2.ZERO); h.drag_start = tr0 * h.pivot + Vector2(4, 0); return snappedf(rad_to_deg(h.rotate_transform_handle(tr0, tr0 * h.pivot + Vector2(4, 0).rotated(deg_to_rad(deg))).get_rotation()), .01)
	ok("free %s" % rot.call(50.4), absf(rot.call(50.4) - 50.4) < .02); hold("Shift", true); ok("90 %s" % rot.call(50.4), rot.call(50.4) == 90 and rot.call(20) == 0 and rot.call(60, 10) == 90); hold("Shift", false); hold("Ctrl", true); ok("22.5", rot.call(50.4) == 45); hold("Ctrl", false)
	var f1 = InputEventKey.new(); f1.keycode = KEY_F9; InputMap.action_add_event(&"rotation_snap_1", f1); hold("F9", true); ok("integer", rot.call(50.4) == 50); hold("F9", false); InputMap.action_erase_event(&"rotation_snap_1", f1)
	var sp = OS.get_environment("SAMPLE"); if sp: var d = Edge3KeysFile.parse(FileAccess.get_file_as_string(sp)); ok("only one left %s" % [Edge3KeysFile.get_unsupported(d)], Edge3KeysFile.get_unsupported(d) == PackedStringArray(["SelectModeRotate"])); var q = Edge3KeysFile.create_profile(d, "q"); ok("snap grid freed", q.bindings[&"transform_snap_grid"].is_empty() and q.bindings[&"shape_displace"].is_empty())
	done()
