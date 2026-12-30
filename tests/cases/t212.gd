# the button of the mouse controls beside the size, and saved toolbars of older versions
func _ready():
	await start(); var tb = Global.top_menu_container.main_toolbar; var C = Global.config_cache; var K = MainToolbar; var D = Array(K.DEFAULT_ITEMS); var gt = Global.control.global_tool_options
	ok("default", D.slice(0, 5) == ["brush_size", "|", "mouse_controls", "|", "new_file"] and D.count("mouse_controls") == 1); var kids = tb._container.get_children(); ok("shown", kids[1] == tb._brush_size_field and kids[2] is VSeparator and kids[3] == gt.mouse_controls and kids[4] is VSeparator and gt.mouse_controls.is_visible_in_tree()); await shot("mc_first")
	gt.mouse_controls.pressed.emit(); await w(5); var q = gt.mouse_controls_popup; ok("opens below", q.visible and Rect2(get_viewport().get_visible_rect()).encloses(Rect2(q.position, q.size)) and absf(q.position.x - gt.mouse_controls.global_position.x) < 12); q.hide(); await w(2)
	var file = ["new_file", "open_file", "save_file", "|", "undo", "redo", "|", "cut", "copy", "paste", "|", "zoom_in", "zoom_out", "zoom_level", "|", "onion_skinning_toggle", "show_grid", "mirror_view", "flip_view_vertically", "rotate_view_counterclockwise", "rotate_view_clockwise", "tile_horizontally", "tile_vertically"]
	var opts = Array(K.TOOL_OPTIONS).slice(1); var panels = Array(K.NEW_ITEMS).slice(0, 6); var size = ["brush_size", "|"]; var full = Array(K.NEW_ITEMS) + Array(K.TOOL_OPTIONS) + ["brush_size"]; var last = ["toggle_tool_options_panels"]
	var load_from = func(items, added, moved = false):
		C.set_value("toolbars", "main", PackedStringArray(items)); C.set_value("toolbars", "main_added_items", PackedStringArray(added)); C.set_value("toolbars", "main_has_moved_mouse_controls", moved); return Array(tb._load_items())
	var old = size + file + ["|", "mouse_controls"] + opts + panels + last
	ok("last version", load_from.call(old, full) == D); ok("saved", Array(C.get_value("toolbars", "main")) == D and C.get_value("toolbars", "main_has_moved_mouse_controls"))
	ok("with a separator", load_from.call(size + file + ["|", "mouse_controls", "|"] + opts + panels + last, full) == D); ok("without the size", load_from.call(file + ["|", "mouse_controls"] + opts + panels, Array(K.NEW_ITEMS).slice(0, 6) + Array(K.TOOL_OPTIONS)) == D)
	ok("without the button", load_from.call(file + ["|"] + opts + panels, Array(K.NEW_ITEMS).slice(0, 6) + opts) == D); ok("without options", load_from.call(file + panels, Array(K.NEW_ITEMS).slice(0, 6)) == D); ok("the oldest one", load_from.call(file, []) == D)
	for own in [old.slice(0, -1), ["undo"] + old, old.slice(2), size + ["open_file", "new_file"] + old.slice(4), ["undo", "mouse_controls"], []]: ok("own order %s" % [own.slice(0, 5)], load_from.call(own, full) == own)
	ok("only once", load_from.call(old, full, true) == old); C.erase_section_key("toolbars", "main"); ok("nothing saved", Array(tb._load_items()) == D)
	tb.set_items(PackedStringArray(old)); ok("chosen by the user", Array(tb._load_items()) == old); tb.set_items(K.DEFAULT_ITEMS); await w(3); done()
