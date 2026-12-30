# every layout has its own tools
const L = MOUSE_BUTTON_LEFT
func hid(): return Tools.tools.keys().filter(func(n): return Tools.tools[n].is_hidden)
func same(a, b): a = Array(a); b = Array(b); a.sort(); b.sort(); return a == b
func file(l): return ResourceLoader.load(l.resource_path, "", ResourceLoader.CACHE_MODE_IGNORE_DEEP)
func _ready():
	await start(); var top = Global.top_menu_container; var ui = top.main_ui; var lc = top.layout_commands; var dir = OS.get_user_data_dir(); await fresh(); var first = top.selected_layout; var def = Array(Tools.get_default_tool_order()); var all = Global.layouts; var n = all.size()
	var other = (first + 1) % n; ok("start", hid() == [] and Array(Tools.get_tool_order()) == def)
	# layouts without tools get the ones that are shown now
	for l in all: l.tool_order = PackedStringArray(); l.hidden_tools = PackedStringArray()
	Tools._sort_tools(PackedStringArray(["Eraser", "Pencil"])); for x in ["Blur", "Text"]: Tools.tools[x].set_hidden_status(true)
	Tools._arrange_tool_buttons(); top.set_layout(first); await w(4); var old = Tools.get_tool_order(); ok("taken over by all", all.all(func(l): return l.tool_order == old and same(l.hidden_tools, ["Blur", "Text"])) and same(hid(), ["Blur", "Text"])); ok("saved", same(file(all[other]).hidden_tools, ["Blur", "Text"]) and file(all[other]).tool_order == old)
	# separate for each layout
	Tools.assign_tool("Pencil", L); Tools.set_tool_shown("Spray", false); await w(2); ok("changed here", same(all[first].hidden_tools, ["Blur", "Text", "Spray"]) and same(all[other].hidden_tools, ["Blur", "Text"])); ok("in the file", same(file(all[first]).hidden_tools, ["Blur", "Text", "Spray"]))
	top.set_layout(other); await w(4); ok("switched", same(hid(), ["Blur", "Text"])); Tools.customize_tools(PackedStringArray(["Zoom", "Pencil", "Eraser", "Blur"])); await w(2); ok("customized", Array(all[other].tool_order).slice(0, 4) == ["Zoom", "Pencil", "Eraser", "Blur"] and all[other].hidden_tools.size() == def.size() - 4)
	Tools.assign_tool("Blur", L); await w(3); top.set_layout(first); await w(4); ok("back, with the tool in use", Tools.get_tool_order() == old and same(hid(), ["Blur", "Text", "Spray"]) and Tools.get_tool(L).tool_node.name == "Blur" and Tools.tools["Blur"].button_node.visible)
	top.set_layout(other); await w(4); ok("order and tools again", Array(Tools._tool_buttons.get_children()).filter(func(b): return b.visible).map(func(b): return String(b.name)).slice(0, 4) == ["Zoom", "Pencil", "Eraser", "Blur"] and Tools._tool_buttons.hidden_tools_button.visible)
	ok("config", Global.config_cache.get_value("tools", "Text_hidden") and not Global.config_cache.get_value("tools", "Blur_hidden") and Global.config_cache.get_value("toolbars", "tools") == Tools.get_tool_order())
	# the menu and the preferences
	var menu = PopupMenu.new(); add_child(menu); VisibleToolsMenu.setup(menu); menu.about_to_popup.emit(); menu.index_pressed.emit(range(menu.item_count).filter(func(i): return menu.get_item_metadata(i) == "Text")[0]); await w(2); ok("from a menu", not "Text" in all[other].hidden_tools)
	# files
	var path = dir.path_join("tools.pxlayout"); lc.export_file(path); var data = JSON.parse_string(FileAccess.get_file_as_string(path)); ok("exported", data.tools.order == Array(Tools.get_tool_order()) and same(data.tools.hidden, hid())); var order = Tools.get_tool_order(); var h = hid()
	top.set_layout(first); await w(4); lc.import_file(path); await w(6); ok("imported", all.size() == n + 1 and Tools.get_tool_order() == order and same(hid(), h) and same(ui.layout.hidden_tools, h))
	var put = func(t):
		var d = data.duplicate(true); if t == null: d.erase("tools")
		else: d.tools = t
		var f = FileAccess.open(path, FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close(); lc.import_file(path); await w(5)
	top.set_layout(first); await w(4); await put.call(null); ok("file without tools", same(hid(), ["Blur", "Text", "Spray"]) and same(ui.layout.hidden_tools, ["Blur", "Text", "Spray"]) and all.size() == n + 2)
	await put.call({"order": ["Nonsense", "Pan", "Pan", "Zoom"], "hidden": ["Nonsense", "Zoom"]}); ok("unknown and new ones %s" % [hid()], Array(Tools.get_tool_order()).slice(0, 2) == ["Pan", "Zoom"] and hid() == ["Zoom"] and Tools.get_tool_order().size() == def.size() and not "Nonsense" in ui.layout.tool_order and Array(ui.layout.tool_order) == ["Pan", "Zoom"])
	await put.call({"order": def, "hidden": def}); ok("one stays", hid().size() == def.size() - 1); var c = all.size()
	for bad in ["x", {"order": "x"}, {"order": [1]}, {}, {"order": [], "hidden": 3}]: await put.call(bad); ok("damaged %s" % [bad], all.size() == c and Global.error_dialog.visible); Global.error_dialog.hide(); Global.dialog_open(false)
	# a new layout
	top.set_layout(other); await w(3); top.layout_name_line_edit.text = "Tools A"; top.layout_from_option_button.select(0); top._on_add_layout_confirmation_confirmed(); await w(5); ok("added from this one", ui.layout.resource_path.ends_with("Tools A.tres") and Tools.get_tool_order() == order and same(hid(), h)); Tools.set_tool_shown("Zoom", false); await w(2); ok("not shared", not "Zoom" in all.filter(func(l): return l.resource_path.ends_with("Tools A.tres") == false and l.hidden_tools.size() == h.size())[0].hidden_tools)
	top.layout_name_line_edit.text = "Tools B"; top.layout_from_option_button.select(1); top._on_add_layout_confirmation_confirmed(); await w(5); ok("added from a default one", hid() == [] and Array(Tools.get_tool_order()) == def)
	# extensions that are not enabled
	var x = ui.layout; x.tool_order.insert(3, "ExtensionTool"); x.hidden_tools.append("ExtensionTool"); Tools.set_tool_shown("Lasso", false); await w(2); ok("place of a missing tool", x.tool_order.find("ExtensionTool") == 3 and same(x.hidden_tools, ["ExtensionTool", "Lasso"]))
	# reset
	first = all.find_custom(func(l): return not l.layout_reset_path.is_empty() and l.hidden_tools.size() > 0); top.set_layout(first); await w(4); ok("hidden before", hid().size() > 0); top._layouts_submenu_id_pressed(all.size() + 3); await w(5); ok("reset", hid() == [] and Array(Tools.get_tool_order()) == def and all[first].hidden_tools.is_empty() and not Tools._tool_buttons.hidden_tools_button.visible); ok("reset is saved", file(all[first]).hidden_tools.is_empty() and Array(file(all[first]).tool_order) == def)
	for l in all.slice(0): if l.resource_path.get_file() in ["Tools A.tres", "Tools B.tres"] or l.resource_path.get_file().begins_with("tools"): top.set_layout(all.find(l)); top._on_delete_layout_confirmation_confirmed()
	await w(4); ok("deleted", all.size() == n and hid() == Array(ui.layout.hidden_tools)); done()
