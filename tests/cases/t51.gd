func _ready():
	await start(); await w(8); var ui = Global.control.main_ui; var tl = Global.animation_timeline; var f = ui.get_floating_window(tl); ok("restored after a restart", f != null); f.show(); print("DBG at ", f.position if f else null, f.size if f else null)
	var m = Global.top_menu_container.window_menu.get_children().filter(func(c): return c is FloatingPanelsMenu)[0]; m.id_pressed.emit(m.DOCK_ALL_ID); await w(8); ok("goes back to its place", ui.layout.get_leaf_for_node(tl) != null and tl.get_global_rect().position.y > 300); await get_tree().create_timer(.5).timeout; done()
