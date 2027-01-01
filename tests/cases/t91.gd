func opts(): return Global.current_project.layers.map(func(l): return LayerMaskMenu.get_option(l))
func has_all(): return Global.current_project.layers
func _ready():
	await start(); var M = LayerMaskMenu; var pr = Project.new([], "m", Vector2i(8, 8))
	var g = GroupLayer.new(pr, "G")
	for n in ["A", "B", "C"]: pr.layers.append(PixelLayer.new(pr, n))
	pr.layers[2].parent = g; pr.layers.append(g); pr.layers.append(AudioLayer.new(pr, "S"))
	for i in 5: pr.layers[i].index = i
	pr.frames.append(pr.new_empty_frame()); pr.order_layers(); Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); await w(5)
	var tl = Global.animation_timeline; var btn = func(i): return tl.layer_vbox.get_children().filter(func(b): return b.layer_index == i)[0]
	var props = Global.control.find_child("LayerProperties"); var ob = props.editor.layer_mask_button
	var pick = func(id): ob.select(ob.get_item_index(id)); ob.item_selected.emit(ob.get_item_index(id))
	var select = func(a): pr.selected_cels = a.map(func(i): return [0, i]); pr.change_cel(0, a[0]); await w(2)
	# properties, one layer
	await select.call([1]); btn.call(1).popup_menu.id_pressed.emit(0); await w(3)
	ok("shown", ob.is_visible_in_tree() and ob.get_index() > props.editor.blend_modes_button.get_index() and ob.get_index() < props.editor.ignore_onion_check_button.get_index() and ob.item_count == 4 and ob.selected == 0)
	print("DBG ", range(4).map(func(i): return tr(ob.get_item_text(i))), tr("Layer mask:")); await shot("mask_props")
	for id in [M.Options.CLIPPING, M.Options.SHOW, M.Options.HIDE, M.Options.NONE]:
		pick.call(id); await w(2); ok("set %s" % id, opts() == [0, id, 0, 0, 0] and btn.call(1).clipping_mask_icon.visible == (id != 0))
	for id in [M.Options.HIDE, M.Options.SHOW, M.Options.CLIPPING, M.Options.NONE]: await undo(); ok("undo to %s" % id, opts() == [0, id, 0, 0, 0] and btn.call(1).clipping_mask_icon.visible == (id != 0))
	props.hide(); await w(2)
	# several layers with different settings
	await select.call([1, 0, 3]); M.set_option([pr.layers[0]] as Array[BaseLayer], M.Options.HIDE); btn.call(1).popup_menu.id_pressed.emit(0); await w(2); ok("several: the current one is shown", ob.get_selected_id() == M.get_option(pr.layers[1]))
	pick.call(M.Options.SHOW); await w(2); ok("several", opts() == [2, 2, 0, 2, 0] and [0, 1, 3].all(func(i): return btn.call(i).clipping_mask_icon.visible)); await undo(); ok("several undo", opts() == [3, 0, 0, 0, 0] and not btn.call(3).clipping_mask_icon.visible and btn.call(0).clipping_mask_icon.texture == LayerButton.MASK_HIDE_ICON); await redo(); ok("several redo", opts() == [2, 2, 0, 2, 0]); await undo(); await undo(); props.hide(); await w(2)
	# audio
	await select.call([4]); btn.call(4).popup_menu.id_pressed.emit(0); await w(2); ok("audio: hidden", props.visible and not ob.is_visible_in_tree() and not props.editor.get_node("LayerMaskLabel").is_visible_in_tree()); props.hide(); await w(2)
	ok("audio: right click", btn.call(4).popup_menu.get_item_index(LayerButton.MenuOptions.MASK) == -1 and btn.call(4).popup_menu.item_count == 6)
	await select.call([4, 1]); var lm = Global.top_menu_container.find_children("*", "PopupMenu", true, false).filter(func(m): return m is LayerMenu)[0].mask_submenu
	pr.current_layer = 4; lm.about_to_popup.emit(); ok("audio: menu", lm.is_item_disabled(0) and lm.is_item_disabled(2)); lm.id_pressed.emit(M.Options.CLIPPING); await w(2); ok("audio is left out", opts() == [0, 1, 0, 0, 0]); await undo()
	# right click
	await select.call([0, 1]); var rm = btn.call(1).popup_menu.get_item_submenu_node(1); rm.about_to_popup.emit()
	ok("same items", rm is LayerMaskMenu and range(rm.item_count).all(func(i): return rm.get_item_text(i) == lm.get_item_text(i)) and rm.is_item_checked(0)); rm.id_pressed.emit(M.Options.HIDE); await w(2); ok("right click, several", opts() == [3, 3, 0, 0, 0]); rm.about_to_popup.emit(); ok("checked", rm.is_item_checked(rm.get_item_index(3)) and not rm.is_item_checked(0)); await undo(); ok("undone", opts() == [0, 0, 0, 0, 0])
	rm = btn.call(3).popup_menu.get_item_submenu_node(1); rm.id_pressed.emit(M.Options.SHOW); await w(2); ok("right click, not selected folder", opts() == [0, 0, 0, 2, 0]); await undo()
	await select.call([3]); lm.about_to_popup.emit(); lm.id_pressed.emit(M.Options.CLIPPING); await w(2); ok("menu, folder", opts() == [0, 0, 0, 1, 0] and not lm.is_item_disabled(0))
	# double click still renames
	var e = InputEventMouseButton.new(); e.button_index = 1; e.pressed = true; e.double_click = true; btn.call(1)._on_main_button_gui_input(e); await w(3); print("DBG rename ", btn.call(1).line_edit.visible, " ", props.visible); ok("double click", btn.call(1).line_edit.visible and not props.visible)
	var pm = btn.call(1).popup_menu; pm.popup(Rect2i(300, 300, 1, 1)); await w(2); var sm = pm.get_item_submenu_node(1); sm.popup(Rect2i(500, 320, 1, 1)); await shot("mask_menu"); done()
