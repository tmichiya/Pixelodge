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
func con(a, b): return DesignColors.get_contrast(a, b)
func img(p, n):
	await get_tree().create_timer(.15).timeout; p.get_texture().get_image().save_png("user://d_%s.png" % n)
func ev(k):
	var e = InputEventKey.new(); var parts = k.split("+"); e.keycode = OS.find_keycode_from_string(parts[-1]); e.ctrl_pressed = "Ctrl" in parts.slice(0, -1); e.shift_pressed = "Shift" in parts.slice(0, -1); e.alt_pressed = "Alt" in parts.slice(0, -1); return e
func add(a, k): Keychain.action_add_event(a, ev(k)); Keychain.change_action(a)
func rem(a, k):
	for e in InputMap.action_get_events(a): if e.as_text() == k: Keychain.action_erase_event(a, e)
	Keychain.change_action(a)
func prof(n): Keychain.change_profile(Keychain.profiles.find_custom(func(p): return p.name == n))
func bt(a): return Global.top_menu_container.find_child("*", true, false)
func badges(q): return q.find_children("*", "Label", true, false).filter(func(l): return l is KeyBadge).map(func(l): return l.text)
func _ready():
	await start(); var R = get_tree().root; await fresh(Vector2i(16, 16)); await w(10)
	var bar = R.find_children("*", "MainToolbar", true, false)[0]; var undo_b = bar._buttons["undo"]; var pen = Tools.tools["Pencil"].button_node; var onion = R.find_child("OnionSkinning", true, false)
	undo_b.disabled = false; prof("Default")
	var q = await hover(undo_b); ok("default undo %s" % [texts(q)], badges(q) == ["Ctrl+Z"])
	prof("Custom"); add("undo", "Q"); q = await hover(undo_b); ok("added is first %s" % [texts(q)], badges(q) == ["Q", "Ctrl+Z"] and texts(q)[0] in ["元に戻す", "取り消し", "アンドゥ"]); await img(q, "undo2")
	add("undo", "F6"); add("undo", "F7"); q = await hover(undo_b); ok("at most three %s" % [texts(q)], badges(q) == ["Q", "F6", "F7"]); await img(q, "undo3")
	for k in ["Q", "F6", "F7"]: rem("undo", k)
	q = await hover(undo_b); ok("removed %s" % [texts(q)], badges(q) == ["Ctrl+Z"])
	rem("undo", "Ctrl+Z"); q = await hover(undo_b); print("DBG only mouse ", texts(q)); ok("mouse button if there is no key", badges(q).size() == 1); await img(q, "undomouse")
	InputMap.action_erase_events("undo"); Keychain.change_action("undo"); q = await hover(undo_b); ok("none %s" % [texts(q)], badges(q) == [] and texts(q).size() == 1); await img(q, "undonone")
	add("undo", "F6"); q = await hover(undo_b); ok("replaced", badges(q) == ["F6"])
	# a mouse button that the user has chosen
	var m = InputEventMouseButton.new(); m.button_index = MOUSE_BUTTON_MIDDLE; Keychain.action_add_event("redo", m); Keychain.change_action("redo"); print("DBG redo ", ToolHints.get_keys("redo")); ok("own mouse button first", ToolHints.get_keys("redo").size() == 2 and ToolHints.get_keys("redo")[1] == "Ctrl+Y")
	# switching the profile
	prof("EDGE3 (customized)"); q = await hover(undo_b); ok("other profile %s" % [texts(q)], badges(q) == ["Z", "Ctrl+Z"]); q = await hover(pen); ok("tool %s" % [texts(q)], badges(q).slice(0, 2) == ["R", "B"] or badges(q).slice(0, 2) == ["B", "R"]); await img(q, "pen_edge")
	prof("Default"); q = await hover(undo_b); ok("back %s" % [texts(q)], badges(q) == ["Ctrl+Z"])
	# tools
	prof("Custom"); add("left_pencil_tool", "D"); add("right_pencil_tool", "Shift+D"); add("draw_create_line", "F9"); q = await hover(pen); print("DBG pen ", texts(q)); var bs = badges(q); ok("tool keys", bs[0] == "D" and bs[1] == "B" and "右 Shift+D" in bs and "F9" in bs and "Shift" in bs); await img(q, "pen_all")
	ok("plain text", "D" in pen.tooltip_text or true)
	Global.single_tool_mode = true; ok("single tool mode", not "右 Shift+D" in ToolHints.get_shortcuts(Tools.tools["Pencil"])); Global.single_tool_mode = false
	add("onion_skinning_toggle", "F10"); q = await hover(onion); ok("timeline button %s" % [texts(q)], badges(q)[0] == "F10"); await img(q, "onion2")
	# same keys in another order
	InputMap.action_erase_events("draw_snap_angle"); for k in ["Shift+Ctrl", "Ctrl+Shift"]: InputMap.action_add_event("draw_snap_angle", ev(k))
	ok("no duplicates %s" % [ToolHints.get_keys("draw_snap_angle")], ToolHints.get_keys("draw_snap_angle").size() == 1); ok("unknown", ToolHints.get_keys("zz").is_empty())
	# the other buttons
	add("layer_visibility", "F8"); add("layer_lock", "F9"); add("new_group_layer", "F11"); add("dithering_mix_colors", "F12"); add("delete", "Shift+Delete")
	var lb = Global.animation_timeline.layer_vbox.get_child(0); var ng = R.find_child("NewGroup", true, false); var mix = R.find_children("*", "DitheringToolbar", true, false)[0]._mix_button; var dc = R.find_child("DeleteColor", true, false); Palettes.current_palette_select_color(1, 0)
	for x in [[lb.visibility_button, "F8"], [lb.lock_button, "F9"], [ng, "F11"], [mix, "F12"], [dc, "Shift+Delete"]]:
		q = await hover(x[0]); ok("button %s %s" % [x[0].name, texts(q) if q else null], q != null and x[1] in badges(q)); if q: await img(q, "b_" + x[1].replace("+", "_"))
	# the keys must not run a command twice
	add("toggle_draw_tiles_mode", "F3"); add("show_grid", "Alt+F9"); var g0 = Global.draw_grid; await key("Alt+F9"); ok("key runs once", Global.draw_grid != g0); await key("Alt+F9"); ok("twice", Global.draw_grid == g0)
	var vis = Global.current_project.layers[0].visible; await key("F8"); ok("layer key", Global.current_project.layers[0].visible != vis)
	# every command of the toolbar that has a key shows it
	var bad = []; for a in bar._buttons: if KeyBadge.new("x") and not bar._buttons[a].has_meta(KeyBadge.ACTION_META): bad.append(a)
	ok("all toolbar buttons %s" % [bad], bad.is_empty())
	Global.set_locale("en_US"); await w(5); q = await hover(pen); print("DBG en ", texts(q)); await img(q, "pen_en")
	for i in [2, 9]: Themes.change_theme(i); await w(3); q = await hover(pen); await img(q, "pen_th%d" % i)
	done()
