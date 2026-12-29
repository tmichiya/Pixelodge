func where(pr):
	var c = pr.get_current_cel(); return c.offset + c.get_image().get_used_rect().position
func codes(p, a): return Edge3KeysFile._get_key_codes(p.bindings.get(a, [])).map(func(c): return OS.get_keycode_string(c))
func _ready():
	await start(); if not OS.get_environment("SAMPLE"): print("SKIP no file with shortcuts of EDGE3"); done(); return
	var src = FileAccess.get_file_as_string(OS.get_environment("SAMPLE")); var d = Edge3KeysFile.parse(src); ok("reads", not d.is_empty()); ok("text same", Edge3KeysFile.to_text(d) == src)
	print("DBG unsupported ", Edge3KeysFile.get_unsupported(d))
	Global.top_menu_container.preferences_dialog.popup(); await w(5); var pd = Global.top_menu_container.preferences_dialog.node; pd.select_category("Shortcuts"); await w(3); var se = pd.find_child("ShortcutEdit", true, false); var m = se.find_children("*", "MenuButton", true, false).filter(func(c): return c is Edge3KeysMenu)[0]
	var n = Keychain.profiles.size(); var tmp = ProjectSettings.globalize_path("user://keys test.edg3keys"); var f = FileAccess.open(tmp, FileAccess.WRITE); f.store_string(src); f.close()
	m.import_file(tmp); await w(4); var p = Keychain.selected_profile; ok("imported and selected", Keychain.profiles.size() == n + 1 and p.name.begins_with("keys test") and se.profile_option_button.get_item_text(se.profile_option_button.selected) == p.name); await shot("keys"); m._message_dialog.hide()
	var out = tmp.replace("keys test", "keys out"); m.export_file(out); ok("export is identical", FileAccess.get_file_as_string(out) == src)
	var r = load(p.resource_path); r = ResourceLoader.load(p.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE); ok("saved profile exports the same", Edge3KeysFile.export_profile(r) == src)
	var P = Keychain.profiles[Keychain.profiles.find_custom(func(x): return x.name == Edge3ShortcutProfile.PROFILE_NAME)]
	for a in P.bindings: if not a.begins_with("ui_") and codes(p, a) != codes(P, a): print("DBG differs ", a, " file ", codes(p, a), " preset ", codes(P, a))
	# change, add and remove
	Keychain.action_erase_events(&"undo"); Keychain.change_action("undo"); var e = InputEventKey.new(); e.keycode = KEY_F7; e.shift_pressed = true; Keychain.action_add_event(&"outline", e); Keychain.change_action("outline"); var t = Edge3KeysFile.export_profile(p); ok("removed", not '"Undo"' in t); ok("added", '{"command":"ImageOutline","key":"O","modifier":"Alt"},{"command":"ImageOutline","key":"F7","modifier":"Shift"}' in t); ok("rest kept", '"RotatingSelectionAngleSnap","modifiers":["Shift"]' in t and t.count('"command"') == src.count('"command"') - 1); print("DBG counts ", t.count('"command"'), " ", src.count('"command"'))
	# unknown commands and keys
	var x = Edge3KeysFile.parse('{"schemaVersion":1,"extra":{"a":1.5},"shortcuts":{"bindings":[{"command":"SomethingNew","key":"K","modifier":"Alt"},{"command":"FileNew","key":"Strange","modifier":""}],"schemaVersion":1},"toolModifiers":{"schemaVersion":1,"toolModifiers":[{"id":"PenLine","modifiers":["Space","Ctrl+Shift+Alt"]}]}}')
	ok("unsupported", Edge3KeysFile.get_unsupported(x) == PackedStringArray(["SomethingNew", "FileNew"])); var xp = Edge3KeysFile.create_profile(x, "x"); ok("unknown kept", Edge3KeysFile.export_profile(xp) == Edge3KeysFile.to_text(x)); ok("space and three", xp.bindings[&"draw_create_line"].size() == 4)
	ok("invalid", Edge3KeysFile.parse("nope").is_empty() and Edge3KeysFile.parse("[1]").is_empty() and Edge3KeysFile.parse('{"shortcuts":{"bindings":[1]}}').is_empty())
	var dt = Edge3KeysFile.export_profile(Keychain.DEFAULT_PROFILE); var dd = Edge3KeysFile.parse(dt); ok("export of the default profile", dd.shortcuts.bindings.size() > 40); var again = Edge3KeysFile.create_profile(dd, "y"); var bad = Edge3KeysFile.COMMANDS.values().filter(func(a): return codes(again, a) != codes(Keychain.DEFAULT_PROFILE, a)); print("DBG not the same after default export ", bad.map(func(a): return [a, codes(Keychain.DEFAULT_PROFILE, a), codes(again, a)]))
	pd.hide(); await w()
	# the arrows move the image by one pixel
	var i = Keychain.profiles.find(p); Keychain.change_profile(i); var pr = await fresh(Vector2i(8, 8)); paint(dots({Vector2i(3, 3): Color.RED}, Vector2i(8, 8))); await w(); await key("Up"); await w(3); var o = where(pr); ok("arrow moves the image %s" % o, o == Vector2i(3, 2))
	pr.selection_map.select_rect(Rect2i(2, 1, 3, 3)); pr.selection_map_changed(); Tools.assign_tool("RectSelect", MOUSE_BUTTON_LEFT); await w(); await key("Up"); await w(2); Global.transform_content_confirmed.emit(); await w(); o = where(pr); ok("arrow with a selection moves once %s" % o, o == Vector2i(3, 1))
	Keychain.change_profile(Keychain.profiles.find_custom(func(x2): return x2.name == "Default")); DirAccess.remove_absolute(tmp); DirAccess.remove_absolute(out); (DirAccess.remove_absolute(ProjectSettings.globalize_path(p.resource_path)) if p.resource_path.begins_with("user:") else OK); done()
