# The button of the gradient tool that uses the selected colors of the palette
const L = MOUSE_BUTTON_LEFT; const RI = MOUSE_BUTTON_RIGHT; const HINT = "Select at least two colors in the palette first."
const COLORS = [Color(1, 0, 0), Color(0, 1, 0, .5), Color(0, 0, 1), null, Color(1, 1, 0), Color(0, 1, 1), Color(1, 0, 1), Color(.5, .5, .5)]
var grid; var n; var b
func colors(m = n): return Array(m.gradient_edit.gradient.colors)
func near(a, c): return a.size() == c.size() and range(a.size()).all(func(i): return a[i].is_equal_approx(c[i]))
func pick(list): return list.map(func(i): return COLORS[i])
func push(button = b): button.pressed.emit(); await w(2)
func off(): return b.disabled and b.tooltip_text == HINT
func _ready():
	await start(); await full_layouts(); var pr = await fresh(Vector2i(32, 8)); var t = Global.top_menu_container
	for x in [L, RI]: Tools.assign_tool("Gradient", x)
	await w(4); n = Tools.get_tool(L).tool_node; b = n.palette_colors_button; grid = t.palette_panel.palette_grid
	var p1 = Palette.new("t256", 4, 2); for i in 8: if COLORS[i] != null: p1.colors[i] = Palette.PaletteColor.new(COLORS[i], i)
	var p2 = Palette.new("t256b", 2, 1); for i in 2: p2.colors[i] = Palette.PaletteColor.new(COLORS[i + 4], i)
	for p in [p1, p2]: pr.palettes[p.name] = p
	Palettes.select_palette("t256"); await w(3)
	for m in [n, Tools.get_tool(RI).tool_node]: var i = m.palette_colors_button.get_index(); ok("place", m.get_child(i - 1) == m.gradient_edit and m.get_child(i + 1).name == "GradientOptions")
	grid.selected_indices = []; ok("nothing selected", off()); grid.select_range(2, 3); ok("one color and an empty swatch", off())
	grid.selected_indices = []; for i in [6, 0, 4]: grid.toggle_selection(i); ok("selected %s" % i, off() == (i == 6))
	ok("text", b.tooltip_text == b.text and tr(b.text) == "パレットで選択中の色からグラデーションを設定" and tr(HINT) == "先にパレットで2色以上を選択")
	var g = n.gradient_edit.gradient.duplicate(); g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC; g.interpolation_color_space = Gradient.GRADIENT_COLOR_SPACE_OKLAB; n.gradient_edit.set_gradient(g); n._shape = 1; n._repeat = 2; n._selected_dither_index = 1; n._fill_area = 2; n.update_config()
	var config = n.get_config(); await push(); ok("order of the clicks %s" % [colors()], near(colors(), pick([6, 0, 4]))); var o = n.gradient_edit.gradient.offsets; ok("equal distances %s" % o, o.size() == 3 and o[0] == 0 and is_equal_approx(o[1], .5) and o[2] == 1)
	var after = n.get_config(); for k in config: if k != "gradient": ok("keeps " + k, config[k] == after[k])
	for k in ["interpolation_mode", "interpolation_color_space"]: ok("keeps " + k, config.gradient[k] == after.gradient[k])
	ok("cursors", n.gradient_edit.get_sorted_cursors().size() == 3 and n.gradient_edit.interpolation_option_button.selected == 2)
	grid.select_range(6, 0); await push(); ok("range %s" % [colors()], near(colors(), pick([0, 1, 2, 4, 5, 6]))); ok("transparency", is_equal_approx(colors()[1].a, .5))
	grid.select_range(5, 1); await push(); ok("column", near(colors(), pick([1, 5])))
	# It is kept when the palette changes, and after creating the tool again
	p1.set_color(1, Color.BLACK); await w(2); ok("no link to the palette", near(colors(), pick([1, 5]))); ok("still two colors", not b.disabled)
	p1.remove_color(1); await w(1); ok("a color was removed", off()); p1.set_color(1, COLORS[1]); p1.colors[1] = Palette.PaletteColor.new(COLORS[1], 1); p1.data_changed.emit(); await w(1); ok("it is back", not b.disabled)
	Palettes.select_palette("t256b"); await w(2); ok("other palette", off()); grid.select_range(0, 1); ok("selected there", not b.disabled); p1.data_changed.emit(); ok("old palette", not b.disabled)
	var r = Tools.get_tool(RI).tool_node; var left = colors(); await push(r.palette_colors_button); ok("right tool", near(colors(r), pick([4, 5]))); if not Global.share_options_between_tools: ok("left tool is not changed", near(colors(), left))
	await push(); Tools.assign_tool("Pencil", L); await w(3); Tools.assign_tool("Gradient", L); await w(4); n = Tools.get_tool(L).tool_node; b = n.palette_colors_button; ok("saved", near(colors(), pick([4, 5]))); ok("new tool knows the selection", not b.disabled)
	n._shape = 0; n._repeat = 0; n._selected_dither_index = 0; var g2 = n.gradient_edit.gradient.duplicate(); g2.interpolation_mode = 0; g2.interpolation_color_space = 0; n.gradient_edit.set_gradient(g2); await stroke(L, Vector2i(-4, 4), Vector2i(36, 4)); ok("drawn %s %s" % [at(0, 4), at(31, 4)], at(0, 4).r > .8 and at(0, 4).b < .2 and at(31, 4).r < .2 and at(31, 4).b > .8)
	# The button does not make the panel wider
	var width = n.get_combined_minimum_size().x; b.hide(); await w(1); ok("width %s" % width, n.get_combined_minimum_size().x == width); b.show(); ok("height", b.size.y >= 28 and b.get_combined_minimum_size().x < 40)
	var ui = t.main_ui; var panel = n; while panel.get_parent() != ui: panel = panel.get_parent()
	ui.set_control_hidden(panel, false); await w(8); ok("visible", b.is_visible_in_tree()); await shot("gp_on"); grid.selected_indices = []; await shot("gp_off")
	var d = t.find_children("*", "", true, false).size(); ok("top menu", d > 0); var gm = load("res://src/UI/Dialogs/ImageEffects/GradientMapDialog.tscn").instantiate(); add_child(gm); await w(2); grid.select_range(0, 1); gm._use_palette_colors(); ok("gradient map", near(Array(gm.gradient_edit.gradient.colors), pick([4, 5])) and gm.palette_button.text == "Use the selected colors of the palette"); gm.queue_free()
	done()
