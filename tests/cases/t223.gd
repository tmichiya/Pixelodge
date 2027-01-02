# deleting and merging from the menu of a layer; moving, merging and deleting with the menu bar and the keys
var tl; var pr
func names(): return pr.layers.map(func(l): return l.name)
func row(i): for b in tl.layer_vbox.get_children(): if b.layer_index == i: return b
func layers(n):
	pr = await fresh(Vector2i(8, 6)); pr.layers[0].name = "0"
	for i in range(1, n): tl.add_layer(PixelLayer.new(pr), pr); await w(2); pr.layers[i].name = str(i)
	await w(2)
func pick(list): pr.selected_cels.clear(); for i in list: pr.selected_cels.append([0, i]); if i == list[-1]: pr.change_cel(0, i); await w(3)
func menu(i): # opens the menu with the right button
	var b = row(i); var e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_RIGHT; e.pressed = true; b.main_button.gui_input.emit(e); await w(3); return b.popup_menu
func off(m, id): return m.is_item_disabled(m.get_item_index(id))
func choose(i, id): var m = await menu(i); m.hide(); m.id_pressed.emit(id); await w(4)
func _ready():
	await start(); await full_layouts(); tl = Global.animation_timeline; const MERGE = 4; const REMOVE = 5
	for n in ["RemoveLayer", "MoveUpLayer", "MoveDownLayer", "MergeDownLayer"]: ok("no button " + n, tl.find_child(n, true, false) == null)
	await layers(5); var m = await menu(2); var ids = range(m.item_count).map(func(i): return m.get_item_id(i))
	ok("order %s" % [ids], ids == [0, 1, MERGE, 2, 3, 6, 7, REMOVE] and m.is_item_separator(5) and tr(m.get_item_text(2)) == "下のレイヤーと結合" and tr(m.get_item_text(7)) == "レイヤーを削除"); await shot("t223_menu"); m.hide(); await w(2)
	# only the layer below the pointer, and the current one stays
	await pick([4]); await choose(1, REMOVE); ok("another layer is deleted %s" % [names()], names() == ["0", "2", "3", "4"] and pr.current_layer == 3)
	await undo(); ok("undo %s" % [names()], names() == ["0", "1", "2", "3", "4"] and pr.current_layer == 4); await redo(); ok("redo", names() == ["0", "2", "3", "4"] and pr.current_layer == 3); await undo()
	await pick([1, 3]); await choose(1, REMOVE); ok("all of the selected ones %s" % [names()], names() == ["0", "2", "4"]); await undo()
	await pick([1, 3]); await choose(2, REMOVE); ok("a layer that is not selected %s" % [names()], names() == ["0", "1", "3", "4"] and pr.current_layer == 2); await undo()
	# merging
	for i in 5: pr.frames[0].cels[i].image.copy_from_custom(dots({Vector2i(i, 1): Color.RED})); pr.frames[0].cels[i].change_offset(Vector2i.ZERO)
	await pick([4]); await choose(2, MERGE); var im = pr.frames[0].cels[1]; ok("merged %s" % [names()], names() == ["0", "1", "3", "4"] and im.image.get_pixelv(Vector2i(1, 1) - im.offset) == Color.RED and im.image.get_pixelv(Vector2i(2, 1) - im.offset) == Color.RED); await undo(); ok("not merged", names() == ["0", "1", "2", "3", "4"])
	# gray
	m = await menu(0); ok("the lowest one can not be merged", off(m, MERGE) and not off(m, REMOVE)); m.hide(); m = await menu(1); ok("others can", not off(m, MERGE)); m.hide()
	pr.layers[3].locked = true; m = await menu(3); ok("locked", off(m, REMOVE)); m.hide(); await pick([1, 3]); m = await menu(1); ok("one of them is locked", off(m, REMOVE)); m.hide(); m = await menu(2); ok("not the locked one", not off(m, REMOVE)); m.hide(); pr.layers[3].locked = false
	tl.on_add_layer_list_id_pressed(Global.LayerTypes.GROUP); await w(3); var g = pr.current_layer; m = await menu(g); ok("a group", off(m, MERGE) and not off(m, REMOVE)); m.hide(); m = await menu(g + 1 if g < 5 else g); ok("above a group", off(m, MERGE)); m.hide()
	await layers(1); m = await menu(0); ok("the last one", off(m, REMOVE) and off(m, MERGE)); m.id_pressed.emit(REMOVE); m.id_pressed.emit(MERGE); m.hide(); await w(3); ok("stays", pr.layers.size() == 1)
	# menu bar and keys
	await layers(4); var lm = Global.top_menu_container.layer_menu; var o = lm.Options; var keys = {"remove_layer": KEY_F13, "merge_down_layer": KEY_F14, "move_layer_up": KEY_F15, "move_layer_down": KEY_F16}; var old = {}
	for a in keys: old[a] = InputMap.action_get_events(a); InputMap.action_erase_events(a); var e = InputEventKey.new(); e.keycode = keys[a]; InputMap.action_add_event(a, e)
	var gray = func(): lm.about_to_popup.emit(); var r = [o.REMOVE, o.MOVE_UP, o.MOVE_DOWN, o.MERGE_DOWN].map(func(k): return lm.is_item_disabled(lm.get_item_index(k))); lm.popup_hide.emit(); return r
	await pick([0]); ok("menu bar, lowest %s" % [gray.call()], gray.call() == [false, false, true, true]); await pick([3]); ok("menu bar, highest", gray.call() == [false, true, false, false]); await pick([2]); ok("menu bar, middle", gray.call() == [false, false, false, false])
	pr.layers[2].locked = true; ok("menu bar, locked", gray.call()[0]); await key("F13"); await w(3); ok("the key does not delete a locked layer", pr.layers.size() == 4); pr.layers[2].locked = false
	await key("F15"); await w(3); ok("key up %s" % [names()], names() == ["0", "1", "3", "2"]); await key("F15"); await w(3); ok("not above the highest", names() == ["0", "1", "3", "2"]); await key("F16"); await w(3); ok("key down", names() == ["0", "1", "2", "3"])
	await key("F14"); await w(3); ok("key to merge %s" % [names()], names() == ["0", "1", "3"]); await key("F13"); await w(3); ok("key to delete %s" % [names()], names() == ["0", "3"])
	await pick([0]); await key("F14"); await key("F16"); await w(3); ok("nothing below the lowest", names() == ["0", "3"]); await key("F13"); await w(2); await key("F13"); await w(3); ok("one layer always stays", pr.layers.size() == 1)
	for a in old: InputMap.action_erase_events(a); for e in old[a]: InputMap.action_add_event(a, e)
	await layers(3); await shot("t223_wide"); done()
