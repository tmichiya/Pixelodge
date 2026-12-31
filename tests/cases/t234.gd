# every action has an entry in the project settings, and the tool options can be shown with a shortcut
func _ready():
	await start(); await fresh(Vector2i(16, 16))
	var missing = Keychain.actions.keys().filter(func(a): return not InputMap.has_action(a)); ok("actions without an entry: %s" % [missing], missing.is_empty())
	var used = {}; var menus = [Global.top_menu_container]
	while menus:
		var n = menus.pop_back(); menus.append_array(n.get_children(true))
		if n is PopupMenu:
			for i in n.item_count:
				var s = n.get_item_shortcut(i)
				if s and not n.is_item_shortcut_disabled(i): for e in s.events: if e is InputEventAction: used[e.action] = true
	missing = used.keys().filter(func(a): return not InputMap.has_action(a)); ok("%s actions in the menus, without an entry: %s" % [used.size(), missing], used.size() > 50 and missing.is_empty())
	var action = &"toggle_tool_options_panels"; var old = InputMap.action_get_events(action); ok("no key at first", old.is_empty())
	var name = tr("Toggle tool options panels"); ok("name %s" % name, name == "ツールオプションの表示切り替え")
	var edit = load("res://addons/keychain/ShortcutEdit.tscn").instantiate(); add_child(edit); await w(3); var found = []; var items = [edit.tree.get_root()]
	while items:
		var item = items.pop_back(); items.append_array(item.get_children())
		if item.get_metadata(0) is StringName and item.get_metadata(0) == action: found.append(item.get_text(0))
	ok("in the shortcut settings: %s" % [found], found.size() == 1 and edit.tree.tr(found[0]) == name); edit.queue_free(); await w(2)
	var key = InputEventKey.new(); key.keycode = KEY_F9; key.ctrl_pressed = true; key.alt_pressed = true; InputMap.action_add_event(action, key)
	var panel = Global.control.find_child("Left Tool Options", true, false); var before = panel.is_visible_in_tree()
	for expected in [not before, before]:
		for pressed in [true, false]: var e = key.duplicate(); e.pressed = pressed; Input.parse_input_event(e); await w(3)
		ok("shortcut, visible: %s" % expected, panel.is_visible_in_tree() == expected)
	InputMap.action_erase_events(action)
	done()
