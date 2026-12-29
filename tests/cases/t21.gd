func _ready():
	await start()
	var t = Global.top_menu_container; var tl = Global.animation_timeline; var m = t.frame_menu
	var pr = await fresh(); tl.add_frame(); await w(3); tl.add_frame(); await w(3); var C = AssetPanel.LABEL_COLORS
	m.cel_submenu.about_to_popup.emit(); m.cel_submenu.about_to_popup.emit()
	await p(m, "Red"); ok("red", pr.frames[2].cels[0].ui_color == C["Red"] and pr.frames[1].cels[0].ui_color.a == 0 and pr.layers[0].ui_color.a == 0)
	pr.selected_cels = [[0,0],[1,0]]; pr.current_frame = 1; await p(m, "Green"); ok("two", pr.frames[0].cels[0].ui_color == C["Green"] and pr.frames[1].cels[0].ui_color == C["Green"]); await shot("mark")
	await undo(); ok("undo", pr.frames[0].cels[0].ui_color.a == 0); await redo(); ok("redo", pr.frames[0].cels[0].ui_color == C["Green"])
	m.cel_mark_submenu.about_to_popup.emit(); ok("checked", m.cel_mark_submenu.is_item_checked(m.cel_mark_submenu.get_item_index(2)))
	await p(m, "Other..."); await w(3); var d = Global.control.find_child("CelProperties"); ok("dialog", d.visible); d.hide()
	ok("layer menu still works", await p(t.layer_menu, "Blue") == null and pr.layers[0].ui_color == C["Blue"])
	m.cel_submenu.popup(Rect2i(300, 100, 10, 10)); await shot("mark2")
	done()
