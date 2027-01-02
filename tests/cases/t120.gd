func tip(n):
	var b = Tools.tools[n].button_node
	return b._make_custom_tooltip("")
func texts(c): return c.find_children("*", "Label", true, false).map(func(l): return l.text)
func setk(a, k):
	InputMap.action_erase_events(a)
	if k: var e = InputEventKey.new(); e.keycode = k; InputMap.action_add_event(a, e)
func _ready():
	await start()
	await w(20)
	for n in Tools.tools:
		var c = tip(n); add_child(c); await w(1); var tt = Tools.tools[n]; var ls = ToolHints.get_lines(tt)
		print("DBG ", n, " | ", texts(c)); ok(n + " lines", ls.size() <= 3 and texts(c)[0] == tt.get_text() and (c.get_child_count() == (1 if ls.is_empty() else 2)))
		for l in ls: ok(n + " short", (l.text.length() <= 15 and not l.text.ends_with("ます") or l.text.length() <= 20 and l.text == ToolHints.get_layer_hint(tt)) and l.text != "" and l.input != "None")
		ok(n + " plain", not tt.button_node.tooltip_text.contains("%s") and not tt.button_node.tooltip_text.contains("変更") or n == "Crop"); c.free()
	for n in ToolHints.HINTS: ok("known " + n, n in Tools.tools and ToolHints.HINTS[n].size() <= 3)
	for n in ToolHints.HINTS: for h in ToolHints.HINTS[n]: ok("action", h[0] in ["", "Click", "Drag", "Double-click", "Other button"] or InputMap.has_action(h[0]))
	# keys that are changed are shown at once
	setk("draw_create_line", KEY_F9); setk("left_pencil_tool", KEY_F7); setk("right_pencil_tool", KEY_F8)
	var c = tip("Pencil"); ok("changed keys %s" % [texts(c)], texts(c) == ["ペン", "F7", "右 F8", "F9", "直線を描画", "Ctrl+クリック", "レイヤーを選択", "Ctrl+Alt+クリック", "塗りつぶし"]); c.free()
	setk("draw_create_line", 0); setk("left_pencil_tool", 0); c = tip("Pencil"); ok("only right %s" % [texts(c)], texts(c) == ["ペン", "右 F8", "Ctrl+クリック", "レイヤーを選択", "Ctrl+Alt+クリック", "塗りつぶし"]); c.free()
	setk("right_pencil_tool", 0); c = tip("Pencil"); ok("none %s" % [texts(c)], texts(c) == ["ペン", "Ctrl+クリック", "レイヤーを選択", "Ctrl+Alt+クリック", "塗りつぶし"]); c.free()
	# extensions
	ExtensionsApi.tools.add_tool("ZzTool", "Zz tool", "res://src/Tools/UtilityTools/Pan.tscn", PackedInt32Array(), "Hold %s to test", "pencil", PackedStringArray(["shape_perfect"])); await w(3)
	c = tip("ZzTool"); ok("extension %s" % [texts(c)], texts(c)[-1].begins_with("Hold ") and not texts(c)[-1].contains("%s")); c.free(); ExtensionsApi.tools.remove_tool("ZzTool"); await w(3)
	# all themes
	for i in Themes.themes.size():
		Themes.change_theme(i); await w(3); c = tip("Pencil"); add_child(c); var h = c._header_color; var b = c._body_color
		var bg = Tools.tools["Pencil"].button_node.get_theme_stylebox("panel", "TooltipPanel").bg_color
		ok("theme %s h %s b %s old %s" % [Themes.themes[i].name, h.to_html(false), b.to_html(false), bg.to_html(false)], h.get_luminance() < b.get_luminance() - .04 and h.get_luminance() < .3 and absf(b.get_luminance() - bg.get_luminance()) < .16)
		print("DBG theme ", Themes.themes[i].name, " ", h.to_html(false), " ", b.to_html(false), " ", bg.to_html(false)); c.free()
	Themes.change_theme(9)
	Global.set_locale("en_US"); await w(5); c = tip("LineTool"); print("DBG en ", texts(c)); ok("english", "Snap the angle" in texts(c)); c.free()
	done()
