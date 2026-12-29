func tx(m, i): m.about_to_popup.emit(); return m.get_item_text(m.get_item_index(i))
func _ready():
	await start()
	var m = Global.top_menu_container.edit_menu; var U = Global.EditMenu.UNDO; var Rd = Global.EditMenu.REDO
	var pr = await fresh(); ok("empty " + tx(m, U), tx(m, U) == "Undo" and tx(m, Rd) == "Redo")
	Global.animation_timeline.add_frame(); await w(3); ok("frame " + tx(m, U), tx(m, U) == "元に戻す: フレームを追加")
	paint(dots({Vector2i(1,1): Color.RED})); ImageCommands.flip(true); await w(); ok("flip " + tx(m, U), tx(m, U).begins_with("元に戻す: ") and not "Flip" in tx(m, U)); await shot("undo")
	await p(m, "x") if false else null
	m.id_pressed.emit(U); await w(); ok("after undo " + tx(m, U) + tx(m, Rd), tx(m, U) == "元に戻す: フレームを追加" and tx(m, Rd).begins_with("やり直"))
	m.id_pressed.emit(Rd); await w(); ok("after redo", tx(m, Rd) == "Redo"); await key("Ctrl+Z"); ok("key works", tx(m, Rd) != "Redo")
	m.popup(Rect2i(60, 40, 10, 10)); await shot("undo")
	done()
