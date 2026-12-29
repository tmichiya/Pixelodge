func _ready():
	await start()
	var t = Global.top_menu_container; var tl = Global.animation_timeline; var m = t.layer_menu
	var pr = await fresh(); paint(dots({Vector2i(1,1): Color.RED})); tl.on_add_layer_list_id_pressed(0); await w(4); paint(dots({Vector2i(4,4): Color.BLUE}))
	Tools.assign_tool("Move", MOUSE_BUTTON_LEFT); await w(3); var n = Tools._slots[MOUSE_BUTTON_LEFT].tool_node
	await stroke2(n, Vector2i(1,1), Vector2i(2,1)); ok("off: moves current", pr.current_layer == 1 and at(5,4) == Color.BLUE)
	await p(m, "Select automatically with the move tool"); ok("on", n.auto_select_layer and n._auto_select_button.button_pressed); await shot("mv")
	await stroke2(n, Vector2i(1,1), Vector2i(2,1)); ok("on: moves the red", pr.current_layer == 0 and at(2,1) == Color.RED)
	await stroke2(n, Vector2i(7,0), Vector2i(7,1)); ok("empty: keeps layer", pr.current_layer == 0 and at(2,2) == Color.RED)
	await undo(); ok("undo", at(2,1) == Color.RED)
	await sel(Rect2i(0,0,3,3)); await stroke2(n, Vector2i(5,4), Vector2i(5,4)); ok("selection: keeps layer", pr.current_layer == 0); Global.transform_content_confirmed.emit(); await w()
	n._auto_select_button.button_pressed = false; ok("off again", not n.auto_select_layer)
	Keychain.change_profile(Keychain.profiles.find_custom(func(p): return p.name == "EDGE3 (customized)")); await key("Ctrl+F"); ok("preset key", n.auto_select_layer); await key("Ctrl+F")
	var seen = {}
	for a in Keychain.actions:
		for e in InputMap.action_get_events(a):
			if e is InputEventKey and e.keycode not in [KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_SPACE] and e.physical_keycode == 0: seen.get_or_add(e.as_text(), []).append(a)
	for k in seen:
		if seen[k].size() > 1: ok("no duplicates", false); print("DBG dup ", k, seen[k])
	done()
func stroke2(n, a, b):
	n.draw_start(a); await w(1); n.draw_move(b); await w(1); n.draw_end(b); await w(2)
