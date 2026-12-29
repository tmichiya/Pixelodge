var g; var pan; var P
func cols():
	var d = {}
	for i in Palettes.current_palette.colors: d[i] = Palettes.current_palette.colors[i].color.to_html(false)
	d.sort(); return d
func click(i, btn = MOUSE_BUTTON_LEFT, k = 0):
	var s = g.swatches[i]; g.get_parent().ensure_control_visible(s); await w(2); var pos = s.get_global_rect().get_center()
	if k: var e = InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = true; Input.parse_input_event(e); await w(1)
	for d in [true, false]:
		var e = InputEventMouseButton.new(); e.button_index = btn; e.pressed = d; e.position = pos; e.global_position = pos; e.alt_pressed = k == KEY_ALT; e.ctrl_pressed = k == KEY_CTRL; e.shift_pressed = k == KEY_SHIFT; Input.parse_input_event(e); await w(2)
	if k: var e = InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = false; Input.parse_input_event(e); await w(1)
	await w(3)
func pick(c): var cp = Global.control.find_child("Color Picker", true, false); cp._on_color_picker_color_changed(c)
func hist(): return Global.current_project.undo_redo.get_current_action()
func newpal(n, cs, wd = 4, ht = 2):
	var p = Palette.new(n, wd, ht); p.is_project_palette = true
	for i in cs: p.colors[i] = Palette.PaletteColor.new(cs[i], i)
	p.name = n; Global.current_project.palettes[n] = p; Palettes.select_palette(n); Palettes.file_palettes_changed.emit(); await w(5); return p
func main(): return Tools.get_assigned_color(MOUSE_BUTTON_LEFT).to_html(false)
func subc(): return Tools.get_assigned_color(MOUSE_BUTTON_RIGHT).to_html(false)
func _ready():
	await start(); pan = Global.control.find_child("Palettes", true, false); g = pan.palette_grid; pass
	Tools.picking_color_for = MOUSE_BUTTON_LEFT; var E = Palettes.editor; E.is_locked = true
	await fresh(); await newpal("pp", {0: Color.RED, 1: Color.GREEN, 5: Color.BLUE}); Tools.assign_color(Color.WHITE, MOUSE_BUTTON_RIGHT); await w()
	ok("columns fixed", g.columns == 4 and g.swatches.size() == 8)
	await click(0); ok("click selects main " + main(), main() == "ff0000" and Palettes.left_selected_color == 0 and subc() == "ffffff")
	var h = hist(); pick(Color("112233")); await get_tree().create_timer(.7).timeout; ok("locked: palette unchanged", cols() == {0: "ff0000", 1: "00ff00", 5: "0000ff"} and hist() == h)
	pan.add_color_button.pressed.emit(); await w(5); ok("+ after the selected %s" % cols(), cols().get(2) == "112233" and Palettes.left_selected_color == 2)
	pan.add_color_button.pressed.emit(); await w(5); ok("no duplicate, flash", cols().size() == 4 and g.swatches[2]._flash_alpha > 0)
	pick(Color("445566")); await click(7); ok("click on empty adds there %s" % cols(), cols().get(7) == "445566" and Palettes.left_selected_color == 7)
	pick(Color("778899")); pan.add_color_button.pressed.emit(); await w(5); ok("+ continues from the start %s" % cols(), cols().get(3) == "778899")
	pick(Color("0a0a0a")); await click(4); ok("dup click", cols().size() == 7); pick(Color("0b0b0b")); await click(6); ok("full", Palettes.current_palette.is_full())
	pick(Color("0c0c0c")); ok("+ enabled", not pan.add_color_button.disabled); pan.add_color_button.pressed.emit(); await w(5); ok("grows", Palettes.current_palette.height == 3 and cols().get(8) == "0c0c0c" and g.swatches.size() == 12)
	pan.palette_grid.get_window().size = pan.get_window().size; await shot("palette_a")
	await undo(); ok("undo grow", Palettes.current_palette.height == 2 and cols().size() == 8); for i in 5: await undo()
	ok("undo all %s" % cols(), cols() == {0: "ff0000", 1: "00ff00", 5: "0000ff"}); await redo(); ok("redo", cols().size() == 4); await undo()
	# sub color
	await click(1, MOUSE_BUTTON_LEFT, KEY_ALT); ok("alt click: other color", subc() == "00ff00" and Palettes.right_selected_color == 1)
	var cp = Global.control.find_child("Color Picker", true, false); var rb = cp.right_color_rect.get_parent(); rb.button_pressed = true; await w(); ok("sub chosen", Tools.picking_color_for == MOUSE_BUTTON_RIGHT)
	await click(0); ok("click goes to main", main() == "ff0000" and subc() == "00ff00" and Tools.picking_color_for == MOUSE_BUTTON_LEFT and cp.left_color_rect.get_parent().button_pressed and cp.color_picker.color == Color.RED); rb.button_pressed = true; await click(5, MOUSE_BUTTON_LEFT, KEY_ALT); ok("alt goes to sub", main() == "ff0000" and subc() == "0000ff")
	Tools.swap_color(); ok("swap", main() == "0000ff" and subc() == "ff0000"); cp.left_color_rect.get_parent().button_pressed = true; await w(); ok("main chosen", Tools.picking_color_for == MOUSE_BUTTON_LEFT)
	# unlocked
	await click(0); pan.lock_grid.button_pressed = false; await w(); ok("unlocked", not E.is_locked); h = hist()
	for i in 6: pick(Color8(200, i * 10, 0)); await w(1)
	ok("live", cols()[0] == "c83200" and Palettes.left_selected_color == 0 and g.swatches[0].color.to_html(false) == "c83200"); await get_tree().create_timer(1).timeout; ok("one step %s %s" % [hist(), h], hist() == h + 1)
	pick(Color8(1, 2, 3)); await undo(); ok("undo right after an edit", cols()[0] == "c83200" and main() == "c83200"); await undo(); ok("undo edit %s" % cols(), cols()[0] == "ff0000" and main() == "ff0000"); await redo(); ok("redo edit", cols()[0] == "c83200" and main() == "c83200")
	# mouse drag of the picker
	cp.set_shape(ColorPicker.SHAPE_HSV_RECTANGLE); await w(6)
	var pk = cp.hsv_rectangle.get_global_rect(); h = hist()
	var e = InputEventMouseButton.new(); e.button_index = 1; e.pressed = true; e.position = pk.get_center(); e.global_position = e.position; e.button_mask = 1; Input.parse_input_event(e); await w(2)
	for i in 5: var mm = InputEventMouseMotion.new(); mm.position = pk.get_center() + Vector2(i * 9, i * 5); mm.global_position = mm.position; mm.button_mask = 1; mm.relative = Vector2(9, 5); Input.parse_input_event(mm); await get_tree().create_timer(.12).timeout
	ok("still open", hist() == h); e = e.duplicate(); e.pressed = false; e.button_mask = 0; Input.parse_input_event(e); await w(6); ok("drag is one step %s" % cols()[0], hist() == h + 1 and cols()[0] != "c83200"); await undo(); ok("undo drag", cols()[0] == "c83200")
	cp.set_model(0); var band = cp._sliders[0]; pk = band.get_band_rect(); pk.position += band.global_position; h = hist()
	e = InputEventMouseButton.new(); e.button_index = 1; e.pressed = true; e.position = pk.get_center(); e.global_position = e.position; e.button_mask = 1; Input.parse_input_event(e); await w(2)
	for i in 5: var mm = InputEventMouseMotion.new(); mm.position = pk.get_center() + Vector2(i * 9, i * 5); mm.global_position = mm.position; mm.button_mask = 1; mm.relative = Vector2(9, 5); Input.parse_input_event(mm); await get_tree().create_timer(.12).timeout
	ok("band still open", hist() == h); e = e.duplicate(); e.pressed = false; e.button_mask = 0; Input.parse_input_event(e); await w(6); ok("band drag is one step %s" % cols()[0], hist() == h + 1 and cols()[0] != "c83200"); await undo(); ok("undo band drag", cols()[0] == "c83200")
	cp.set_model(0); cp.set_shape(ColorPicker.SHAPE_HSV_WHEEL); await w(6); pk = cp.hsv_wheel.get_global_rect(); h = hist()
	e = InputEventMouseButton.new(); e.button_index = 1; e.pressed = true; e.position = pk.get_center(); e.global_position = e.position; e.button_mask = 1; Input.parse_input_event(e); await w(2)
	for i in 5: var mm = InputEventMouseMotion.new(); mm.position = pk.get_center() + Vector2(i * 9, i * 5); mm.global_position = mm.position; mm.button_mask = 1; mm.relative = Vector2(9, 5); Input.parse_input_event(mm); await get_tree().create_timer(.12).timeout
	ok("wheel still open", hist() == h); e = e.duplicate(); e.pressed = false; e.button_mask = 0; Input.parse_input_event(e); await w(6); ok("wheel drag is one step %s" % cols()[0], hist() == h + 1 and cols()[0] != "c83200"); await undo(); ok("undo wheel drag", cols()[0] == "c83200")
	pick(Color8(9, 9, 9)); await click(1); ok("selecting another ends the edit %s %s" % [cols(), main()], cols()[0] == "090909" and cols()[1] == "00ff00" and main() == "00ff00"); E.is_locked = true; ok("lock button", pan.lock_grid.button_pressed)
	# double click popup
	pan._on_PaletteGrid_swatch_double_clicked(1, 1, Vector2(500, 300)); await w(5); h = hist(); pan.hidden_color_picker.get_picker().color_changed.emit(Color.CYAN); pan.hidden_color_picker.color_changed.emit(Color.CYAN); await get_tree().create_timer(.7).timeout; ok("popup edit", cols()[1] == "00ffff"); pan.hidden_color_picker.get_popup().hide(); await w(5); ok("popup one step", hist() == h + 1); await undo(); ok("popup undo", cols()[1] == "00ff00")
	# delete button, sort
	await click(5); pan.delete_color_button.pressed.emit(); await w(4); ok("delete", not cols().has(5)); await undo(); ok("undelete", cols()[5] == "0000ff")
	pan.sort_submenu.set_item_checked(0, false); pan.sort_pressed(Palettes.SortOptions.REVERSE); await w(4); ok("sort %s" % cols(), cols() == {0: "0000ff", 1: "00ff00", 2: "090909"}); await undo(); ok("undo sort", cols()[5] == "0000ff"); pan.sort_submenu.set_item_checked(0, true)
	pan.sort_pressed(Palettes.SortOptions.REVERSE); await w(4); ok("sort copy " + Palettes.current_palette.name, Palettes.current_palette.name == "pp copy" and cols()[0] == "0000ff"); await undo(); ok("undo sort copy %s %s" % [Palettes.current_palette.name, Global.current_project.palettes.keys()], Palettes.current_palette.name == "pp")
	# indexed
	await fresh(); var q = await newpal("ii", {0: Color.RED, 1: Color.GREEN, 5: Color.BLUE}); Global.top_menu_container._color_mode_submenu_id_pressed(1); await w(4); cel().resize_cel_image(Vector2i(8, 6), Vector2i.ZERO)
	for i in 3: cel().image.set_palette_index(Vector2i(i, 0), [0, 1, 5][i])
	var look = func(): return [at(0, 0), at(1, 0), at(2, 0)].map(func(c): return c.to_html())
	var l0 = look.call(); pan.sort_submenu.set_item_checked(0, false); pan.sort_pressed(Palettes.SortOptions.REVERSE); await w(4); ok("indexed sort keeps the look %s" % [look.call()], look.call() == l0 and cel().image.get_palette_index(Vector2i(0, 0)) == 2); await undo(); ok("undo", look.call() == l0 and cel().image.get_palette_index(Vector2i(0, 0)) == 0); pan.sort_submenu.set_item_checked(0, true)
	await click(1, MOUSE_BUTTON_MIDDLE); ok("transparent index", q.transparent_index == 1 and at(1, 0).a == 0); await undo(); ok("undo transparent", q.transparent_index == -1 and at(1, 0).a == 1)
	E.is_locked = false; await click(0); pick(Color("123456")); await w(50); ok("indexed edit changes the image", at(0, 0).to_html(false) == "123456"); await undo(); ok("undo indexed edit", at(0, 0).to_html(false) == "ff0000"); E.is_locked = true
	# shared palette
	await fresh(); var fpal = Palettes.current_palette; var gp = Palettes.palettes[fpal.name]; var n0 = gp.colors.size(); Palettes.editor.add_color(Color("010203"), 1); await w(4)
	ok("a registered palette does not change", Palettes.current_palette == fpal and gp != fpal and gp.colors.size() == n0 and fpal.find_color(Color("010203")) != -1 and Palettes.left_selected_color == fpal.find_color(Color("010203"))); ok("marked as changed", Global.current_project.has_changed); await undo(); ok("undo add", fpal.find_color(Color("010203")) == -1)
	done()
