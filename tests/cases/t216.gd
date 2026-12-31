# the names of layers are confirmed by pressing anything else, the buttons that add frames, and shorter tooltips
var tl; var pr
func row(i): return tl.layer_vbox.get_child(pr.layers.size() - 1 - i)
func center(c): return c.get_global_transform_with_canvas() * (c.size / 2)
func press_at(pos, v = null, button = MOUSE_BUTTON_LEFT):
	if v == null: v = get_viewport()
	var m = InputEventMouseMotion.new(); m.position = pos; m.global_position = pos; v.push_input(m, true); await w(1)
	for down in [true, false]:
		var e = InputEventMouseButton.new(); e.button_index = button; e.pressed = down; e.position = pos; e.global_position = pos; e.button_mask = 1 if down else 0; v.push_input(e, true); await w(2)
func rename(i, text):
	var r = row(i); r._show_rename_edit(); await w(2); r.line_edit.text = text; return r
func closed(r): return not r.line_edit.visible and r.label.visible and Global.camera.auto_release_gui_focus
func _ready():
	await start(); pr = await fresh(Vector2i(16, 16)); tl = Global.animation_timeline; tl.on_add_layer_list_id_pressed(0); await w(5); var ui = Global.top_menu_container.main_ui
	var start_name = pr.layers[1].name; var version = pr.undo_redo.get_version(); print("DBG ", start_name, version)
	# nothing changed
	var r = await rename(1, start_name); await press_at(center(tl.layer_vbox) + Vector2(0, tl.layer_vbox.size.y / 2 + 12)); ok("closes in empty space", closed(r)); ok("no entry in the history", pr.undo_redo.get_version() == version)
	# empty space
	r = await rename(1, "one"); await press_at(center(tl.layer_vbox) + Vector2(0, tl.layer_vbox.size.y / 2 + 12)); ok("empty space", closed(r) and pr.layers[1].name == "one" and pr.undo_redo.get_version() == version + 1); await undo(); ok("undo", pr.layers[1].name == start_name); await redo()
	# inside of the text field
	r = await rename(1, "two"); await press_at(center(r.line_edit)); ok("stays open inside", r.line_edit.visible and r.line_edit.has_focus() and pr.layers[1].name == "one")
	await press_at(center(r.line_edit), null, MOUSE_BUTTON_WHEEL_UP); await press_at(center(tl.fps_slider), null, MOUSE_BUTTON_WHEEL_UP); ok("the wheel does not matter", r.line_edit.visible)
	# another button works at once
	var b = r.visibility_button; await press_at(center(b)); ok("another button", closed(r) and pr.layers[1].name == "two" and not pr.layers[1].visible); await press_at(center(b)); ok("again", pr.layers[1].visible)
	# other buttons that change the rows
	r = await rename(1, "three"); await press_at(center(tl.find_child("AddLayer", true, false))); ok("adds a layer", pr.layers.size() == 3 and pr.layers[1].name == "three" and Global.camera.auto_release_gui_focus)
	r = await rename(1, "four"); await press_at(center(row(0).main_button)); ok("another layer", closed(r) and pr.layers[1].name == "four" and pr.current_layer == 0)
	# double click on another layer
	r = await rename(1, "five"); var other = row(0); var pos = center(other.main_button); await press_at(pos); var e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.double_click = true; e.position = pos; e.global_position = pos; get_viewport().push_input(e, true); await w(2); e = e.duplicate(); e.pressed = false; e.double_click = false; get_viewport().push_input(e, true); await w(2)
	ok("the next one opens", closed_name(r) and other.line_edit.visible and pr.layers[1].name == "five"); version = pr.undo_redo.get_version()
	# canvas
	other.line_edit.text = "six"; var c = Global.main_viewport; Tools.assign_tool("Pencil", MOUSE_BUTTON_LEFT); await w(3); Tools.assign_color(Color.RED, MOUSE_BUTTON_LEFT); var image = pr.layers[0]; pr.change_cel(0, 0); await w(2)
	var at = c.get_global_transform_with_canvas() * (Global.canvas.get_global_transform_with_canvas() * Vector2(8.5, 8.5)); await press_at(at) ; await w(3) # draws below the real mouse
	ok("canvas %s" % at, closed(other) and image.name == "six"); var names = range(pr.undo_redo.get_history_count()).map(func(i): return pr.undo_redo.get_action_name(i)).slice(-2); names.sort(); ok("draws at once %s" % [names], names == ["Draw", "Rename Layer"]); ok("two entries", pr.undo_redo.get_version() == version + 2)
	# another panel
	r = await rename(1, "seven"); await press_at(center(Tools.tools["Eraser"].button_node)); ok("another panel", closed(r) and pr.layers[1].name == "seven" and Tools._slots[MOUSE_BUTTON_LEFT].tool_node.name == "Eraser")
	# a finger
	r = await rename(1, "eight"); var t = InputEventScreenTouch.new(); t.pressed = true; t.position = center(row(0).label); get_viewport().push_input(t, true); await w(1); ok("a finger", closed(r) and pr.layers[1].name == "eight"); t = t.duplicate(); t.pressed = false; get_viewport().push_input(t, true); await w(1)
	r = await rename(1, "nine"); t = InputEventScreenTouch.new(); t.pressed = true; t.position = center(r.line_edit); get_viewport().push_input(t, true); await w(1); ok("a finger inside", r.line_edit.visible)
	# keys
	await key("Enter"); await w(2); ok("enter", closed(r) and pr.layers[1].name == "nine"); version = pr.undo_redo.get_version()
	r = await rename(1, "ten"); await key("Escape"); await w(2); ok("escape as before", closed(r) and pr.layers[1].name == "ten" and pr.undo_redo.get_version() == version + 1)
	# another window, and a closed project
	r = await rename(1, "eleven"); get_window().focus_exited.emit(); await w(1); ok("another window", closed(r) and pr.layers[1].name == "eleven" and get_window().focus_exited.get_connections().filter(func(q): return q["callable"].get_object() == r).is_empty())
	r = await rename(1, "twelve"); await press_at(center(r.line_edit), null, MOUSE_BUTTON_RIGHT); await w(5); ok("the menu of the text field", r.line_edit.visible and r.line_edit.is_menu_visible()); r.line_edit.get_menu().hide(); await w(3); r._save_layer_name("twelve"); await w(2)
	r = await rename(1, "x"); tl.project_changed(); await w(3); ok("row removed", Global.camera.auto_release_gui_focus)
	ui.make_floating(tl); await w(15); var win = ui.get_floating_window(tl); win.position = Vector2i(5000, 100); win.size = Vector2i(900, 340); await w(10)
	r = await rename(1, "floating"); ok("connected to its own window", r.get_window() == win); await press_at(center(tl.layer_vbox) + Vector2(0, tl.layer_vbox.size.y / 2 + 12), win); ok("in a floating window", closed(r) and pr.layers[1].name == "floating")
	r = await rename(1, "main"); await press_at(center(Tools.tools["Pencil"].button_node)); win.focus_exited.emit(); await w(2); ok("from the floating window to the main one", closed(r) and pr.layers[1].name == "main")
	# the buttons of the frames
	var bar = tl.find_child("CloneLayer", true, false).get_parent()
	for s in [900, 440, 100]:
		win.size = Vector2i(s, 340); await w(12); var last = -1.0; var good = true; var tools = tl.get_node("%LayerTools").get_global_rect()
		for q in bar.get_children(): good = good and q.global_position.x >= last and tools.encloses(q.get_global_rect()); last = q.get_global_rect().end.x
		ok("no overlap %s" % s, good and tl.playback_scroll_container.get_global_rect().position.x >= tools.end.x)
	ok("lines at both sides", bar.get_node("FrameSeparator") is VSeparator and bar.get_node("LayerSeparator") is VSeparator)
	ok("width of the layers %s" % tl.layer_container.size, tl.layer_container.custom_minimum_size.x == 112)
	await get_tree().create_timer(.35).timeout; win.size = Vector2i(900, 340); await w(12); win.get_texture().get_image().save_png("user://shot_t216.png")
	ui.make_docked(tl); await w(12)
	# tooltips
	for q in [["GlobalVisibilityButton", "全レイヤーの表示を切替"], ["GlobalLockButton", "全レイヤーのロックを切替"], ["GlobalExpandButton", "全レイヤーの展開を切替"]]: ok(q[1], tr(tl.get_node("%" + q[0]).tooltip_text) == q[1])
	ok("rows are the same", tr(row(0).visibility_button.tooltip_text) == "レイヤーの表示を切替" and tr(row(0).lock_button.tooltip_text) == "レイヤーのロックを切替" and tr(row(0).expand_button.tooltip_text) == "レイヤーフォルダーを開閉")
	var Title = load("res://addons/dockable_container/panel_title.gd"); var titles = get_tree().root.find_children("*", "Control", true, false).filter(func(q): return q.get_script() == Title)
	ok("no tooltip %s" % titles.size(), titles.size() > 3 and titles.all(func(q): return q.tooltip_text == "" and q.mouse_default_cursor_shape == Control.CURSOR_MOVE))
	var gears = titles.filter(func(q): return q._menu_button != null).map(func(q): return q._menu_button.tooltip_text); ok("gears %s" % [gears], gears.size() > 2 and gears.all(func(q): return tr(q) == "設定"))
	await get_tree().create_timer(.35).timeout; get_viewport().get_texture().get_image().save_png("user://shot_t216m.png")
	done()
func closed_name(r): return not r.line_edit.visible and r.label.visible
