
# The background of the windows of panels, the check boxes of the layer properties, and their button
var t; var ui
func c(n): return ui.get_children().filter(func(x): return str(x.name) == n)[0]
func primary(): return Global.control.theme.get_stylebox("panel", "PanelContainer").bg_color
func same(a, b): return absf(a.r - b.r) < .012 and absf(a.g - b.g) < .012 and absf(a.b - b.b) < .012
func wimg(win): await w(6); return win.get_texture().get_image()
func share(im, r: Rect2i, col):
	var n = 0; var all = 0; r = r.intersection(Rect2i(Vector2i.ZERO, im.get_size()))
	for y in range(r.position.y, r.end.y, 2): for x in range(r.position.x, r.end.x, 2): all += 1; n += int(same(im.get_pixel(x, y), col))
	return n / float(maxi(all, 1))
func load_from(items, added): var C = Global.config_cache; C.set_value("toolbars", "main", PackedStringArray(items)); C.set_value("toolbars", "main_added_items", PackedStringArray(added)); return Array(t.main_toolbar._load_items())
func _ready():
	await start(); OS.low_processor_usage_mode = false; t = Global.top_menu_container; ui = t.main_ui; var K = MainToolbar; var tb = t.main_toolbar; var P = "toggle_layer_properties_panel"; var L = "toggle_layer_panel"
	# the button
	var D = Array(K.DEFAULT_ITEMS); ok("right of the layers", D.find(P) == D.find(L) + 1 and D.count(P) == 1); tb.set_items(K.DEFAULT_ITEMS); await w(5)
	var b = tb._buttons[P]; ok("next to it", b.get_index() == tb._buttons[L].get_index() + 1 and b.is_visible_in_tree() and b.get_child_count() > 0 and not b.button_pressed and b.size.x >= 24); await shot("fp_toolbar")
	var panel = t.panel_toggles_menu._panels[t.panel_toggles_menu.Toggle.LAYER_PROPERTIES][0]; ok("hidden at first", ui.is_control_hidden(panel)); b.pressed.emit(); await w(20); var win = ui.get_floating_window(panel); ok("opens", win != null and win.visible and b.button_pressed)
	# saved toolbars
	var saved = tb.items; var all = Array(K.NEW_ITEMS) + Array(K.TOOL_OPTIONS) + ["brush_size"]; var old = all.filter(func(i): return i != P); var without = D.filter(func(i): return i != P)
	ok("saved default", load_from(without, old) == D); ok("only once", load_from(without, all) == without)
	ok("custom", load_from(["undo", L, "redo", ">", "cut"], old) == ["undo", L, P, "redo", ">", "cut"]); ok("already there", load_from([P, "undo", L, "redo"], old) == [P, "undo", L, "redo"]); ok("without the layers", load_from(["undo", "redo"], old) == ["undo", "redo", P])
	ok("saved as added", P in Global.config_cache.get_value("toolbars", "main_added_items")); ok("the rest stays", load_from([L, "redo"], old.filter(func(i): return i != "toggle_sprite_panel")) == [L, P, "redo", "toggle_sprite_panel"]); tb.set_items(saved); await w(3)
	# the switches
	var d = Global.control.find_child("LayerProperties"); for e in [panel.editor, d.editor]:
		ok("check boxes", [e.ignore_onion_check_button, e.use_cel_image_button, e.place_only_mode_check_button].all(func(x): return x is CheckBox)); ok("no switches", not e.get_children().any(func(x): return x is CheckButton))
	var layer = Global.current_project.layers[0]; var box = panel.editor.ignore_onion_check_button; await w(3); var was = layer.ignore_onion; var pos = box.get_global_rect().position + Vector2(10, box.size.y / 2)
	for down in [true, false]: var e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down; e.position = pos * win.get_screen_transform().get_scale(); e.global_position = e.position; win.push_input(e); await w(2)
	ok("a click", layer.ignore_onion != was and box.button_pressed); var im = await wimg(win); im.save_png("user://shot_fp_on.png"); await undo(); await w(2); ok("undone", layer.ignore_onion == was and not box.button_pressed)
	# the colors, in every theme
	var canvas = c("Main Canvas");
	ui.make_floating(canvas); await w(20); var cw = ui.get_floating_window(canvas); ok("canvas window", cw != null)
	for i in Themes.themes.size():
		Themes.change_theme(i); await w(4); var name_ = Themes.themes[i].name; var col = primary(); im = await wimg(win); var s = im.get_size(); im.save_png("user://shot_fp_%d.png" % i)
		var head = Global.control.theme.get_stylebox("tabbar_background", "TabContainer").bg_color; ok("%s header is the docked color %s %s" % [name_, head, col], same(head, col))
		ok("%s header %.2f" % [name_, share(im, Rect2i(0, 2, s.x, 20), col)], share(im, Rect2i(0, 2, s.x, 20), col) > .6); ok("%s contents %.2f" % [name_, share(im, Rect2i(2, 26, s.x - 4, s.y - 30), col)], share(im, Rect2i(2, 26, s.x - 4, s.y - 30), col) > .4)
		im = await wimg(cw); im.save_png("user://shot_fp_canvas_%d.png" % i); s = im.get_size(); ok("%s canvas header %.2f" % [name_, share(im, Rect2i(0, 2, s.x, 20), col)], share(im, Rect2i(0, 2, s.x, 20), col) > .6)
	Themes.change_theme(11); await w(3); ui.make_docked(canvas); await w(12); await shot("fp_end"); d.layer_indices = PackedInt32Array([0]); d.popup_centered(); await w(6); await shot("fp_dialog"); d.hide(); b = tb._buttons[P]; b.pressed.emit(); await w(8); ok("closes", ui.is_control_hidden(panel) and not b.button_pressed); done()
