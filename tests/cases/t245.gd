# The panel with the properties of the selected layers
var pr; var tl; var ui; var panel; var ed; var d; var top
func base(i): return pr.layers[i]
func pick(a, f = 0): pr.selected_cels.assign(a.map(func(i): return [f, i])); pr.change_cel(f, a[0]); await w(3)
func ver(): return pr.undo_redo.get_version()
func choose(b, id): b.select(b.get_item_index(id)); b.item_selected.emit(b.get_item_index(id)); await w(2)
func type(c, s): c.grab_focus(); await w(1); c.text = s; c.text_changed.emit(s); await w(1)
func send(vp, code, uni = 0, shift = false):
	for p in [true, false]: var e = InputEventKey.new(); e.keycode = code; e.physical_keycode = code; e.unicode = uni if p else 0; e.pressed = p; e.shift_pressed = shift; vp.push_input(e); await w(2)
func rows(e): return e.get_children().filter(func(c): return c is Control and c.visible).map(func(c): return str(c.name))
func make_project():
	pr = Project.new([], "P", Vector2i(16, 16)); pr.tilesets.append(TileSetCustom.new(Vector2i(4, 4), "A"))
	for l in [PixelLayer.new(pr, "one"), PixelLayer.new(pr, "two"), GroupLayer.new(pr, "folder"), AudioLayer.new(pr, "sound"), LayerTileMap.new(pr, pr.tilesets[0], "tiles")]: pr.layers.append(l)
	for i in 5: pr.layers[i].index = i
	for i in 3: pr.frames.append(pr.new_empty_frame())
	pr.order_layers(); Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); await w(5)
func _ready():
	await start(); OS.low_processor_usage_mode = false; top = Global.top_menu_container; ui = top.main_ui; tl = Global.animation_timeline; panel = top.panel_toggles_menu._panels[top.panel_toggles_menu.Toggle.LAYER_PROPERTIES][0]; ed = panel.editor; d = Global.control.find_child("LayerProperties")
	var menu = top.panel_toggles_menu; var id = menu.Toggle.LAYER_PROPERTIES
	ok("hidden at first", ui.is_control_hidden(panel) and not panel.is_visible_in_tree() and ui.layout.windows.has("Layer Properties")); ok("in the menu", menu.get_item_index(id) >= 0 and tr(menu.get_item_text(menu.get_item_index(id))) != "")
	var old = DockableLayout.new(); old.root = DockableLayoutPanel.new(); old.root.names = PackedStringArray(["Canvas Preview"]); MissingPanels.add_to_layout(old); ok("added to saved layouts, hidden", "Layer Properties" in old.root.names and old.is_tab_hidden("Layer Properties") and old.windows["Layer Properties"].has("size"))
	await make_project(); menu.id_pressed.emit(id); await w(20); var win = ui.get_floating_window(panel); ok("a window of its own", win != null and win.visible and panel.is_visible_in_tree() and menu.are_shown(id)); ok("nothing changed", ver() == 1)
	# shows the selected layer
	await pick([0]); ok("name %s" % ed.name_line_edit.text, ed.name_line_edit.text == "one"); await pick([1]); ok("another one", ed.name_line_edit.text == "two" and ed.opacity_slider.value == 100)
	var visual = rows(ed); ok("rows %s" % [visual], "BlendModeOptionButton" in visual and "LayerMaskOptionButton" in visual and "OnionIgnoreButton" in visual and "UserDataTextEdit" in visual and not "AudioFileButton" in visual and not "TilesetOptionButton" in visual); ok("no pass through", ed.blend_modes_button.get_item_index(BaseLayer.BlendModes.PASS_THROUGH) == -1)
	await wshot("lp_pixel", win); await pick([2]); ok("folder", ed.name_line_edit.text == "folder" and ed.blend_modes_button.get_selected_id() == base(2).blend_mode and ed.blend_modes_button.get_item_index(BaseLayer.BlendModes.PASS_THROUGH) >= 0)
	await pick([3]); var a = rows(ed); ok("audio %s" % [a], "AudioFileButton" in a and "PlayAtFrameSlider" in a and not "OpacityContainer" in a); await wshot("lp_audio", win)
	await pick([4]); a = rows(ed); ok("tiles", "TilesetOptionButton" in a and "ExportTilesetButton" in a and not "TileSizeSlider" in a and ed.tileset_option_button.selected == 0); ok("only looking changes nothing", ver() == 1 and not pr.has_changed)
	# both at once do not share their rows
	await pick([3]); d.layer_indices = PackedInt32Array([1]); d.popup_centered(); await w(4); ok("the dialog shows its layer", d.editor.name_line_edit.text == "two" and "OpacityContainer" in rows(d.editor) and not "AudioFileButton" in rows(d.editor)); a = rows(ed); ok("the panel shows the other one", "AudioFileButton" in a and not "OpacityContainer" in a and ed.name_line_edit.text == "sound"); d.hide(); await w(3)
	# changes from elsewhere
	await pick([1]); base(1).name = "new"; await w(2); ok("renamed", ed.name_line_edit.text == "new"); base(1).name = "two"; BlendModeMenu.set_blend_mode([base(1)] as Array[BaseLayer], BaseLayer.BlendModes.ADD); await w(2); ok("blend mode", ed.blend_modes_button.get_selected_id() == BaseLayer.BlendModes.ADD); await undo(); await w(2); ok("undone", ed.blend_modes_button.get_selected_id() == BaseLayer.BlendModes.NORMAL)
	d.layer_indices = PackedInt32Array([1]); d.popup_centered(); await w(4); d.editor.opacity_slider.value = 30; await w(2); ok("from the dialog", ed.opacity_slider.value == 30); ed.opacity_slider.value = 40; await w(2); ok("and back", d.editor.opacity_slider.value == 40); d.hide(); await w(2); pr.undo_redo.undo(); await w(2); ok("undo one", ed.opacity_slider.value == 30); pr.undo_redo.undo(); await w(2); ok("undo both", ed.opacity_slider.value == 100 and base(1).opacity == 1)
	# changes from the panel, one step each
	var v = ver(); for o in [90, 70, 50]: ed.opacity_slider.value = o
	await w(2); ok("opacity", base(1).opacity == .5 and base(0).opacity == 1 and ver() == v + 1); await undo(); ok("one step", base(1).opacity == 1 and ed.opacity_slider.value == 100); await redo(); ok("redo", ed.opacity_slider.value == 50); await undo()
	await choose(ed.blend_modes_button, BaseLayer.BlendModes.MULTIPLY); ok("blend", base(1).blend_mode == BaseLayer.BlendModes.MULTIPLY); await undo()
	await choose(ed.layer_mask_button, LayerMaskMenu.Options.HIDE); ok("mask", base(1).mask_mode == BaseLayer.MaskModes.HIDE); await undo(); await w(2); ok("mask undone", ed.layer_mask_button.get_selected_id() == LayerMaskMenu.Options.NONE)
	for p in [[ed.ignore_onion_check_button, "ignore_onion"], [ed.use_cel_image_button, "use_cel_image_for_effects"]]:
		var was = base(1).get(p[1]); p[0].button_pressed = not was; await w(2); ok(p[1], base(1).get(p[1]) != was); await undo(); await w(2); ok("undone " + p[1], base(1).get(p[1]) == was and p[0].button_pressed == was)
	ed.ui_color_picker_button.color_changed.emit(Color.RED); await w(2); ok("color", base(1).ui_color == Color.RED and ed.ui_color_picker_button.color == Color.RED); await undo(); await w(2); ok("color undone", ed.ui_color_picker_button.color.a == 0)
	# several layers
	await pick([1, 0]); ok("the current one is shown", ed.layers == [base(1), base(0)] and ed.name_line_edit.text == "two"); v = ver(); ed.opacity_slider.value = 20; await w(2); ok("both", base(0).opacity == .2 and base(1).opacity == .2 and ver() == v + 1); await undo(); ok("both undone", base(0).opacity == 1 and base(1).opacity == 1)
	await type(ed.name_line_edit, "same"); ok("names", base(0).name == "same" and base(1).name == "same"); await undo(); ok("names undone", base(0).name == "one" and base(1).name == "two"); ed.finish_editing()
	# writing belongs to the layer that it was started on
	await pick([0]); ed.name_line_edit.grab_focus(); await type(ed.name_line_edit, "ab"); await pick([1]); ok("writing ends", not ed.name_line_edit.has_focus() and ed.name_line_edit.text == "two" and base(0).name == "ab"); await type(ed.name_line_edit, "cd"); ok("only the new one", base(0).name == "ab" and base(1).name == "cd")
	await undo(); ok("undo the second", base(1).name == "two" and base(0).name == "ab"); await undo(); ok("undo the first", base(0).name == "one")
	var line = ed.opacity_slider._line_edit; line.grab_focus(); await w(2); line.text = "35"; await pick([0]); ok("the number goes to the layer before", base(1).opacity == .35 and base(0).opacity == 1 and ed.opacity_slider.value == 100 and not line.has_focus()); await undo(); ok("undone", base(1).opacity == 1)
	ed.user_data_text_edit.grab_focus(); ed.user_data_text_edit.text = "x"; ed.user_data_text_edit.text_changed.emit(); await w(2); ok("user data", base(0).user_data == "x"); ed.name_line_edit.grab_focus(); line.grab_focus(); await w(2); line.text = "60"; var first = pr; Global.tabs.current_tab = 0; await w(5); ok("another file", ed.project == Global.current_project and first.layers[0].opacity == .6 and Global.current_project.layers[0].opacity == 1 and ed.opacity_slider.value == 100); ok("its history is untouched", Global.current_project.undo_redo.get_version() == 1)
	Global.tabs.current_tab = Global.projects.find(pr); await w(5); ok("back", ed.opacity_slider.value == 60 and ed.user_data_text_edit.text == "x"); pr.undo_redo.undo(); pr.undo_redo.undo(); await w(2); ok("undone", base(0).opacity == 1 and base(0).user_data == "")
	# the caret stays
	ed.name_line_edit.grab_focus(); ed.name_line_edit.caret_column = 1; for c in "xy": win.push_input(_press(c)); await w(3)
	ok("caret %s %s" % [base(0).name, ed.name_line_edit.caret_column], base(0).name == "oxyne" and ed.name_line_edit.caret_column == 3); ed.finish_editing(); pr.undo_redo.undo(); base(0).name = "one"; await w(2)
	# keyframes
	await pick([1, 0]); v = ver(); ed.opacity_keyframe_button.pressed.emit(); await w(2); ok("keyframes", base(0).animated_params.opacity.has(0) and base(1).animated_params.opacity.has(0)); await pick([1, 0], 2); ok("hollow", ed.opacity_keyframe_button.texture_normal == ShaderLoader.KEYFRAME_HOLLOW_ICON); ed.opacity_slider.value = 50; await w(2); ok("not recorded", ed.opacity_keyframe_button.get_meta(KeyframeMark.META))
	ed.opacity_keyframe_button.pressed.emit(); await w(2); ok("recorded", base(0).animated_params.opacity[2].value == .5 and base(1).animated_params.opacity[2].value == .5 and not ed.opacity_keyframe_button.get_meta(KeyframeMark.META)); v = ver(); await pick([1, 0], 1); ok("between %s" % ed.opacity_slider.value, ed.opacity_slider.value == 75 and ver() == v); await pick([1, 0], 0); ok("first", ed.opacity_slider.value == 100)
	await pick([1, 0], 1); ed.opacity_keyframe_button.pressed.emit(); await w(2); ok("the other layer gets its own value", is_equal_approx(base(0).animated_params.opacity[1].value, .75)); await pick([0])
	# tiles
	await pick([4]); ed._dialog_layers = ed.layers; ed._on_place_only_confirmation_dialog_confirmed(); await w(3); a = rows(ed); ok("place only", "TileSizeSlider" in a and "TileShapeOptionButton" in a and ed.place_only_mode_check_button.disabled and pr.frames[1].cels[4].place_only_mode)
	await choose(ed.tile_shape_option_button, TileSet.TILE_SHAPE_HEXAGON); await w(2); ok("hexagon", base(4).tile_shape == TileSet.TILE_SHAPE_HEXAGON and ed.tile_shape_option_button.selected == 2 and pr.frames[2].cels[4].tile_shape == TileSet.TILE_SHAPE_HEXAGON); ed.tile_size_slider.value = Vector2(8, 6); await w(2); ok("size", base(4).tile_size == Vector2i(8, 6)); await wshot("lp_tiles", win); for i in 3: await undo()
	await w(2); ok("undone", not "TileSizeSlider" in rows(ed) and not ed.place_only_mode_check_button.disabled)
	# narrow and low
	await pick([1]); win.size = Vector2i(170, 200); await w(8); ok("one column", ed.columns == 1 and ed.size.x <= panel.size.x and panel.get_v_scroll_bar().visible and not panel.get_h_scroll_bar().visible); await wshot("lp_narrow", win); win.size = Vector2i(360, 340); await w(8); ok("two columns", ed.columns == 2 and not panel.get_h_scroll_bar().visible); ok("no scroll bar %s %s" % [ed.get_combined_minimum_size(), panel.size], not panel.get_v_scroll_bar().visible)
	# keys while writing, in the window and in the main one
	Tools.assign_tool("Pencil", MOUSE_BUTTON_LEFT); Tools.assign_tool("Eraser", MOUSE_BUTTON_RIGHT); ed.name_line_edit.grab_focus(); await w(2); for k in [KEY_X, KEY_B, KEY_F2, KEY_UP, KEY_ESCAPE]: await send(win, k, k if k < 128 else 0, k == KEY_X)
	ok("no shortcuts in the window", left() == "Pencil" and pr.current_layer == 1 and ed.name_line_edit.has_focus()); ed.finish_editing(); await w(1); while ver() > v + 2 and base(1).name != "two": await undo()
	ui.make_docked(panel); ui.show_in_place(panel); await w(15); ok("docked", ui.get_floating_window(panel) == null and panel.is_visible_in_tree()); await shot("lp_docked"); ed.name_line_edit.grab_focus(); await w(2); ok("writing", Global.is_writing_text())
	for k in [KEY_X, KEY_B, KEY_F2, KEY_UP]: await send(get_window(), k, k if k < 128 else 0, k == KEY_X)
	ok("no shortcuts in the main window %s %s" % [left(), pr.current_layer], left() == "Pencil" and pr.current_layer == 1 and not tl.layer_vbox.get_children().any(func(b): return b.line_edit.visible)); ed.finish_editing(); await w(2); await send(get_window(), KEY_X, KEY_X, true); ok("they work again %s %s" % [left(), Global.is_writing_text()], left() == "Eraser")
	# layers that are removed, and a hidden panel
	tl.remove_layers(PackedInt32Array([1])); await w(4); ok("removed", ed.layers == [base(pr.current_layer)]); await undo(); await w(3); ok("still right", ed.layers[0] == base(pr.current_layer) and ed.name_line_edit.text == base(pr.current_layer).name)
	menu.id_pressed.emit(id); await w(5); ok("hidden", not panel.is_visible_in_tree() and ed.layers.is_empty() and ed.project == null); menu.id_pressed.emit(id); await w(8); ok("same place again", ui.get_floating_window(panel) == null and panel.is_visible_in_tree() and ed.layers.size() == 1)
	done()
func _press(c): var e = InputEventKey.new(); e.keycode = c.to_upper().unicode_at(0); e.unicode = c.unicode_at(0); e.pressed = true; return e
func wshot(n, win): if DisplayServer.get_name() != "headless": await w(6); win.get_texture().get_image().save_png("user://shot_%s.png" % n)
func left(): return Tools._slots[MOUSE_BUTTON_LEFT].tool_node.name
