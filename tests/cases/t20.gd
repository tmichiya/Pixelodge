func _ready():
	await start()
	var t = Global.top_menu_container; var tl = Global.animation_timeline; var m = t.layer_menu
	var pr = await fresh(); tl.on_add_layer_list_id_pressed(0); await w(4); tl.on_add_layer_list_id_pressed(0); await w(4)
	await p(m, "Red"); ok("red", pr.layers[2].ui_color == AssetPanel.LABEL_COLORS["Red"] and pr.layers[1].ui_color.a == 0); await shot("label")
	pr.selected_cels = [[0,0],[0,1]]; pr.current_layer = 1; await p(m, "Blue"); ok("two", pr.layers[0].ui_color == AssetPanel.LABEL_COLORS["Blue"] and pr.layers[1].ui_color == pr.layers[0].ui_color)
	var lm = m.find_children("*", "PopupMenu", true, false).filter(func(x): return x is LabelColorMenu)[0]; lm.about_to_popup.emit(); ok("checked", lm.is_item_checked(lm.get_item_index(3)) and not lm.is_item_checked(0))
	await undo(); ok("undo", pr.layers[0].ui_color.a == 0); await redo(); pr.selected_cels = [[0,1]]; lm.id_pressed.emit(0); await w(); ok("none", pr.layers[1].ui_color.a == 0 and pr.layers[0].ui_color.a == 1)
	await p(m, "Other..."); await w(4); var d = Global.control.find_child("LayerProperties"); ok("dialog", d.visible); d.hide()
	lm.popup(Rect2i(300, 100, 10, 10)); await shot("label2")
	done()
