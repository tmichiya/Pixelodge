# what is not done twice while the application starts still changes when it has to: the main toolbar, the frames of popups, the sliders
func state(s): return [s.custom_minimum_size.x, s._line_edit.text, s._line_edit.get_theme_font("font"), s._line_edit.get_theme_font_size("font_size"), s._line_edit.get_theme_stylebox("normal").bg_color, s._line_bounds, s._value_up_button.get_rect(), s._value_up_button.texture_normal]
func same_after_reset(sliders): # nothing changes if all of them are updated completely
	var before = sliders.map(state); for s in sliders: s._reset_display(true)
	await w(4); return sliders.map(state) == before
func open(p): p.popup(Rect2i(60, 60, 0, 0)); await w(3); var frame = p.get_meta("popup_frame"); var theirs = Global.control.theme.get_stylebox("panel", "PopupMenu"); var fits = frame is SharpFrame and frame.border_color == theirs.border_color and frame.bg_color == theirs.bg_color and p.get_theme_stylebox("panel").bg_color.a == 0.0; p.hide(); await w(1); return fits
func _ready():
	await start(); var bar = Global.top_menu_container.main_toolbar; var top = Global.top_menu_container; var old_theme = Global.theme_preset_index; var old_size = Global.font_size
	# the toolbar
	var first = bar._buttons["undo"]; var emitted = [0]; var count = func(): emitted[0] += 1
	bar.items_changed.connect(count)
	bar._refresh_if_changed(); await w(2); ok("the same commands keep the buttons", bar._buttons["undo"] == first and emitted[0] == 1)
	var i = bar._commands["undo"].get_index(); var text = top.edit_menu.get_item_text(i); top.edit_menu.set_item_text(i, "Another name"); bar._refresh_if_changed(); ok("the name changes", bar._buttons["undo"] == first and first.tooltip_text == "Another name"); top.edit_menu.set_item_text(i, text); bar._refresh_if_changed(); ok("and back", first.tooltip_text == text)
	InputMap.add_action("zz_command"); var e = InputEventAction.new(); e.action = "zz_command"; var shortcut = Shortcut.new(); shortcut.events = [e]; var ran = [0]
	top.help_menu.add_item("Of an extension", 4321); top.help_menu.set_item_shortcut(top.help_menu.item_count - 1, shortcut); var items = bar.items; bar.items = items + PackedStringArray(["zz_command"]); bar._refresh_if_changed(); await w(2)
	ok("the command of an extension appears", bar._buttons.has("zz_command") and bar._buttons["zz_command"].text == "Of an extension"); top.help_menu.id_pressed.connect(func(id): ran[0] = id, CONNECT_ONE_SHOT); bar._buttons["zz_command"].pressed.emit(); ok("and runs", ran[0] == 4321)
	top.help_menu.remove_item(top.help_menu.item_count - 1); bar.items = items; bar._refresh_if_changed(); await w(2); ok("and disappears", not bar._buttons.has("zz_command") and bar._buttons.size() > 10); InputMap.erase_action("zz_command"); bar.items_changed.disconnect(count)
	# popups and sliders
	var menus = [top.file_menu, top.edit_menu, top.layer_menu, top.panels_submenu]; var sliders = get_tree().root.find_children("*", "", true, false).filter(func(n): return n is ValueSlider and n.is_inside_tree()); ok("sliders", sliders.size() > 50)
	ok("the sliders are complete after the start", await same_after_reset(sliders))
	for t in [2, 10, 11, old_theme]:
		Global.theme_preset_index = t; await w(4); for m in menus: ok("frame of %s, theme %s" % [m.name, t], await open(m)); ok("opened again", await open(m))
		ok("sliders, theme %s" % t, await same_after_reset(sliders))
	top.file_menu.popup(Rect2i(60, 60, 0, 0)); await w(2); Global.theme_preset_index = 2; await w(3); ok("a menu that is open while the theme changes", top.file_menu.get_meta("popup_frame").bg_color == Global.control.theme.get_stylebox("panel", "PopupMenu").bg_color); top.file_menu.hide(); Global.theme_preset_index = old_theme; await w(3)
	for size in [18, old_size]: var widths = sliders.map(func(s): return s._needed_minimum_width); Global.font_size = size; Themes.apply_font_size(Global.control.theme); await w(4); ok("wider numbers with font size %s" % size, sliders.map(func(s): return s._needed_minimum_width) != widths); ok("sliders, font size %s" % size, await same_after_reset(sliders))
	done()
