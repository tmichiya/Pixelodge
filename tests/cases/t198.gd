# clicking swatches of the palette: the pen always gets the color, equal colors stay separate, and unlocked swatches change with the color picker
var g; var pan; var cp
func hexes():
	var d = {}
	for i in Palettes.current_palette.colors: d[i] = Palettes.current_palette.colors[i].color.to_html(false)
	d.sort(); return d
func click(i, k = 0, double = false):
	var s = g.swatches[i]; g.get_parent().ensure_control_visible(s); await w(2); var pos = s.get_global_rect().get_center()
	if k: var e = InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = true; Input.parse_input_event(e); await w(1)
	for d in ([true, false, true, false] if double else [true, false]):
		var e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = d; e.position = pos; e.global_position = pos; e.alt_pressed = k == KEY_ALT; e.double_click = double and d and i in Palettes.current_palette.colors and not g.swatches[i].empty; Input.parse_input_event(e); await w(2)
		if pan.hidden_color_picker.get_popup().visible: break
	if k: var e = InputEventKey.new(); e.keycode = k; e.physical_keycode = k; Input.parse_input_event(e); await w(1)
	await w(3)
func pick(c): cp._on_color_picker_color_changed(c); await w(2)
func settle(): Palettes.editor.finish_editing(); await w(3)
func main(): return Tools.get_assigned_color(MOUSE_BUTTON_LEFT).to_html(false)
func sub(): return Tools.get_assigned_color(MOUSE_BUTTON_RIGHT).to_html(false)
func marked(): return range(g.swatches.size()).filter(func(i): return g.swatches[i].show_left_highlight)
func palette(cs):
	var q = Palette.new("clicks", 4, 3); q.is_project_palette = true
	for i in cs: q.colors[i] = Palette.PaletteColor.new(cs[i], i)
	Global.current_project.palettes["clicks"] = q; Palettes.select_palette("clicks"); Palettes.file_palettes_changed.emit(); await w(5)
func check(mode, indexed):
	var pr = await fresh(Vector2i(8, 6), indexed); await palette({0: Color.RED, 1: Color.GREEN, 2: Color.RED, 3: Color(0, 0, 1, 0)}); var E = Palettes.editor; E.is_locked = true
	var right = cp.right_color_rect.get_parent(); var left = cp.left_color_rect.get_parent()
	Tools.assign_color(Color.WHITE, MOUSE_BUTTON_LEFT); Tools.assign_color(Color.BLACK, MOUSE_BUTTON_RIGHT); right.button_pressed = true; await w(2)
	await click(1); ok(mode + "main color although the secondary one is chosen", main() == "00ff00" and sub() == "000000" and Tools.picking_color_for == MOUSE_BUTTON_LEFT and left.button_pressed and cp.color_picker.color.to_html(false) == "00ff00")
	for i in [2, 0, 2]: await click(i); ok(mode + "equal colors, pressed %s marked %s" % [i, marked()], Palettes.left_selected_color == i and marked() == [i] and main() == "ff0000")
	await click(1, KEY_ALT); ok(mode + "alt: secondary color", sub() == "00ff00" and main() == "ff0000" and Palettes.right_selected_color == 1 and Palettes.left_selected_color == 2)
	await click(3); ok(mode + "transparent color %s" % Tools.get_assigned_color(1), Tools.get_assigned_color(1) == Color(0, 0, 1, 0) and marked() == [3])
	# empty swatches
	await click(2); await click(5); ok(mode + "same color in an empty swatch %s" % hexes(), hexes().get(5) == "ff0000" and Palettes.left_selected_color == 5 and marked() == [5])
	await click(6); ok(mode + "and in the next one", hexes().get(6) == "ff0000" and marked() == [6]); await click(7, KEY_ALT); ok(mode + "alt in an empty one", hexes().get(7) == "00ff00" and Palettes.right_selected_color == 7 and marked() == [6])
	await undo(); await undo(); ok(mode + "undo %s" % hexes(), hexes().keys() == [0, 1, 2, 3, 5]); await redo(); await redo(); ok(mode + "redo", hexes().get(6) == "ff0000" and hexes().get(7) == "00ff00")
	var count = hexes().size(); await click(6); pan.add_color_button.pressed.emit(); await w(4); ok(mode + "the button still finds the same color", hexes().size() == count and g.swatches[0]._flash_alpha > 0)
	# locked and unlocked
	await click(6); var before = hexes(); await pick(Color("123456")); await settle(); ok(mode + "locked", main() == "123456" and hexes() == before)
	E.is_locked = false; await click(5); await pick(Color("334455")); ok(mode + "unlocked", main() == "334455" and hexes()[5] == "334455" and hexes()[6] == "ff0000" and hexes()[2] == "ff0000" and marked() == [5]); await settle()
	await click(8); ok(mode + "the changed color in another empty swatch %s" % marked(), hexes().get(8) == "334455" and marked() == [8]); await pick(Color("a0b0c0")); ok(mode + "only that one changes", hexes()[8] == "a0b0c0" and hexes()[5] == "334455"); await settle()
	cp._on_hex_edit_text_submitted("#0a0b0c"); await settle(); ok(mode + "color code", hexes()[8] == "0a0b0c" and main() == "0a0b0c"); cp.set_model(0); cp._sliders[2].value = 60; await settle(); ok(mode + "slider %s" % main(), hexes()[8] == main() and main() != "0a0b0c")
	await undo(); ok(mode + "undo the slider", hexes()[8] == "0a0b0c" and main() == "0a0b0c" and marked() == [8]); await redo()
	# double click on an empty swatch
	await click(9, 0, true); ok(mode + "double click", hexes().get(9) == main() and pan.hidden_color_picker.get_popup().visible and pan.edited_swatch_index == 9)
	pan._on_ColorPicker_color_changed(Color("778899")); await w(2); pan.hidden_color_picker.get_popup().hide(); await w(4); ok(mode + "changes the pressed swatch %s" % hexes(), hexes()[9] == "778899" and main() == "778899" and marked() == [9])
	if indexed: # the pixels get the index of the pressed swatch, although other ones have the same color
		await click(2); Tools.active_button = MOUSE_BUTTON_LEFT; await stroke(MOUSE_BUTTON_LEFT, Vector2i(1, 1), Vector2i(1, 1)); Tools.active_button = -1; ok(mode + "index %s" % cel().image.indices_image.get_pixelv(Vector2i(1, 1) - cel().offset).r8, cel().image.indices_image.get_pixelv(Vector2i(1, 1) - cel().offset).r8 == 3)
	E.is_locked = true
func _ready():
	await start(); pan = Global.control.find_child("Palettes", true, false); g = pan.palette_grid; cp = Global.control.find_child("Color Picker", true, false); await w(5)
	var row = pan.add_color_button.get_parent(); var r = pan.registered_palettes_button; ok("registered palettes are first", r.get_index() == 0 and pan.add_color_button.get_index() == 1 and row.get_children().all(func(c): return c == r or not c.visible or c.position.y > r.position.y or c.position.x > r.position.x))
	Tools.assign_tool("Pencil", MOUSE_BUTTON_LEFT); await w(3)
	await check("", false); await check("indexed: ", true)
	await shot("pal"); done()
