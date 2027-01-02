# the list behind the three dots also has the tools that can not be used on the current layer, and their tooltips say why
const L = MOUSE_BUTTON_LEFT; const R = MOUSE_BUTTON_RIGHT; const TILES = "タイルマップレイヤーでのみ使用できます"; const SOLID = "3Dレイヤーでのみ使用できます"
var tb; var btn
func nm(b): return String(Tools.get_tool(b).tool_node.name)
func shown(): return tb.get_children().filter(func(b): return b.visible).map(func(b): return String(b.name))
func names(rows): return rows.map(func(r): return "|" if r is HSeparator else String(r.name))
func rows(): btn.pressed.emit(); await w(4); return btn.popup._rows.get_children()
func close(): btn.popup.hide(); await w(2)
func wanted(): # first the hidden ones, then the ones that do not fit to the layer
	var order = Array(Tools.get_tool_order()); var a = order.filter(func(n): return Tools.tools[n].is_hidden); var b = order.filter(func(n): return not Tools.tools[n].is_hidden and not Tools.can_use_tool(Tools.tools[n])); return a + (["|"] if a and b else []) + b
func texts(node): return node.find_children("*", "Label", true, false).map(func(l): return l.text.replace("\n", ""))
func hover(v, pos): # the texts of the tooltip that appears at this place
	for p in [pos + Vector2(3, 0), pos]: var m = InputEventMouseMotion.new(); m.position = p; m.global_position = p; v.push_input(m, true); await w(1)
	for i in 90:
		for t in get_tree().root.find_children("*", "PopupPanel", true, false): if t.theme_type_variation == &"TooltipPanel" and t.visible: return texts(t)
		await w(1)
	return []
func _ready():
	await start(); tb = Tools._tool_buttons; btn = tb.hidden_tools_button; var pr = await fresh(Vector2i(16, 16)); var tl = Global.animation_timeline; Tools.assign_tool("Pencil", L); Tools.assign_tool("Eraser", R); await w(3); var before = shown()
	ok("dots %s" % [before.slice(-2)], btn.is_visible_in_tree() and before[-1] == "HiddenTools" and not before.has("TilesPropertyPainter")); ok("name", tr(btn.tooltip_text).begins_with("ほかのツール\n"))
	var list = await rows(); await shot("ut_list"); ok("both tools %s" % [names(list)], names(list) == wanted() and names(list).size() == 2 and names(list).has("TilesPropertyPainter") and names(list).has("3DShapeEdit")); ok("can not be pressed", list.all(func(r): return r.disabled and r.get_child(0).modulate.a == .5 and r.size.y == 28))
	ok("only the name in the list %s" % [texts(list[0])], list.all(func(r): return texts(r).all(func(t): return not "のみ" in t)))
	var q = btn.popup; var row = q._rows.get_node("TilesPropertyPainter"); var place = row.get_global_transform_with_canvas() * (row.size / 2); var got = await hover(get_viewport(), place + Vector2(q.position)); await shot("ut_tip"); ok("tooltip %s" % [got], got.has(TILES) and got.has(Tools.tools["TilesPropertyPainter"].get_text()))
	for b in [L, R]:
		for down in [true, false]: var e = InputEventMouseButton.new(); e.button_index = b; e.pressed = down; e.position = place + Vector2(q.position); e.global_position = e.position; get_viewport().push_input(e, true); await w(1)
	ok("nothing happens", nm(L) == "Pencil" and nm(R) == "Eraser"); await close()
	# the texts
	Tools.update_hint_tooltips()
	for t in Tools.tools.values():
		var hint = ToolHints.get_layer_hint(t); var tip = ToolTooltip.new(t, t.icon, Color.BLACK); var in_tip = texts(tip).any(func(x): return "でのみ使用できます" in x); tip.free()
		var expected = {"TilesPropertyPainter": TILES, "3DShapeEdit": SOLID}.get(t.name, ""); if hint != expected or in_tip != (expected != "") or t.button_node.tooltip_text.ends_with("でのみ使用できます") != in_tip: ok("text of %s: %s" % [t.name, hint], false)
	ok("texts of all tools", ToolHints.get_layer_hint(Tools.Tool.new("Pencil", "x", "", "", [Global.LayerTypes.THREE_D, Global.LayerTypes.GROUP])) == "3Dレイヤー / フォルダーでのみ使用できます"); TranslationServer.set_locale("en"); ok("english", ToolHints.get_layer_hint(Tools.tools["TilesPropertyPainter"]) == "Can only be used on tilemap layers"); TranslationServer.set_locale("ja_JP")
	var menu = PopupMenu.new(); add_child(menu); VisibleToolsMenu.setup(menu); menu.about_to_popup.emit(); var tips = {}
	for i in menu.item_count: if menu.get_item_tooltip(i): tips[menu.get_item_metadata(i)] = menu.get_item_tooltip(i)
	ok("menu %s" % tips, tips == {"TilesPropertyPainter": TILES, "3DShapeEdit": SOLID}); menu.queue_free()
	# hidden ones come first, and unchecking moves a tool
	for n in ["Blur", "TilesPropertyPainter"]: Tools.set_tool_shown(n, false)
	await w(2); list = await rows(); await shot("ut_both"); ok("line %s" % [names(list)], names(list) == wanted() and names(list)[2] == "|" and names(list).size() == 4 and not list[0].disabled == (names(list)[0] == "Blur")); await close()
	for n in ["Blur", "TilesPropertyPainter"]: Tools.set_tool_shown(n, true)
	# other layers, also while the list is open
	await rows(); var ts = TileSetCustom.new(Vector2i(4, 4), "tiles"); pr.tilesets.append(ts); tl.add_layer(LayerTileMap.new(pr, ts, "map"), pr); await w(5); ok("tilemap %s" % [names(q._rows.get_children())], q.visible and names(q._rows.get_children()) == wanted() and not "TilesPropertyPainter" in wanted() and "3DShapeEdit" in wanted()); await close()
	ok("button %s" % [shown().slice(-3)], "TilesPropertyPainter" in shown() and btn.visible); var b = Tools.tools["TilesPropertyPainter"].button_node; tb.scroll_container.ensure_control_visible(b); await w(2); got = await hover(get_viewport(), b.get_global_rect().get_center()); ok("tooltip of the button %s" % [got], got.has(TILES))
	tl.on_add_layer_list_id_pressed(Global.LayerTypes.THREE_D); await w(5); list = await rows(); await shot("ut_3d"); ok("3D %s" % list.size(), names(list) == wanted() and list.size() > 15 and Rect2(get_viewport().get_visible_rect()).encloses(Rect2(q.position, q.size)) and "3DShapeEdit" in shown()); await close()
	pr.selected_cels.clear(); pr.change_cel(0, 0); await w(4); ok("back %s" % nm(L), names(await rows()) == ["3DShapeEdit", "TilesPropertyPainter"] or names(q._rows.get_children()) == wanted()); await close(); ok("same buttons", shown() == before)
	# without any of them
	for n in ["3DShapeEdit", "TilesPropertyPainter"]: Tools.tools[n].layer_types.append(Global.LayerTypes.PIXEL)
	Tools.update_tool_buttons(); ok("no dots", not btn.visible and shown().size() == before.size() + 1)
	for n in ["3DShapeEdit", "TilesPropertyPainter"]: Tools.tools[n].layer_types.remove_at(1)
	Tools.update_tool_buttons(); ok("dots again", shown() == before); done()
