# no English text is left on the screens in Japanese, and the words follow DESIGN.md
const SCENE_TEXT := "(?m)^(?:text|tooltip_text|placeholder_text|title|suffix|prefix|ok_button_text|cancel_button_text|dialog_text|popup/item_\\d+/text|item_\\d+/text|tab_\\d+/title) = \"((?:[^\"\\\\]|\\\\.)*)\""
const CODE_TEXT := "(?:\\btr|\\.translate|popup_error|notification_label)\\(\\s*\"((?:[^\"\\\\]|\\\\.)*)\"\\s*[,)]"
# names of keys, formats, licenses, algorithms and devices, versions and addresses
const ALLOWED := [
	"^(px|OK|EDGE3|RGBA?8?|HSV|HSL|OKHSL|JSON|FPS|FFmpeg|README|FBM|sRGB|Oklab|Rotxel|cleanEdge|OmniScale|Scale3X|Lanczos|Bayer \\d+x\\d+|MSDF|ACES|AgX|Reinhard|Burley|Lambert( Wrap)?|SchlickGGX|[XYZ]{2,3}:?|EDGE3 Classic)$",
	"^(auto|winink|wintab|dummy)$",
	"^Pixelodge( UI JP)?$", "v?\\d+\\.\\d+\\.\\d+", "://|^/|^[A-Z]:/|flatpak override", "^\\d+ FPS$", "^\\d+x\\d+ - ", "^\\d+px X \\d+px$", "^\\.\\w+; ",
	"^((Ctrl|Alt|Shift|Meta|Command|Control)(\\+| / |$))+", "^(Kp \\w+|Escape|Enter|Space|Equal|Minus|Tab|Home|End|Delete|Insert|QuoteLeft|Comma|Period|Backspace|Left|Right|Up|Down|Page ?Up|Page ?Down|F\\d+)$", " - Physical$",
	"^((Left|Middle|Right) Mouse Button|Mouse (Wheel|Thumb) .*|(Left|Right|Middle) Button|Wheel \\w+ Button|Button( \\d+.*)?|Axis( \\d+.*)?)$",
	"MIT License", "^©", "\\[[a-z]{2}_[A-Z]{2}\\]$", "backup\\)-\\d", "\\.(pxo|edg3|aseprite|ase|png|gif|psd|kra|ora)$", "^(CC0?|PDM|OFL|FAL|OGA)-|^(Public-Domain|Unlicense|ARR|Royalty-Free|Rights-Managed|\\w+-License|\\w+-Use-Only)$",
]
# these show the names of files, brushes, palettes, people and licenses
const NAMES := ["/AboutDialog/", "/FileBrushContainer/", "/PatternContainer/", "/Palettes/PaletteVBoxContainer/@TabBar"]
var japanese := RegEx.create_from_string("[\\x{3040}-\\x{30ff}\\x{4e00}-\\x{9fff}]")
var english := RegEx.create_from_string("[A-Za-z]{2}")
var allowed: Array = ALLOWED.map(func(x): return RegEx.create_from_string(x))
var fonts := {}
var found := {}
func is_left(raw):
	var t = tr(raw)
	return english.search(t) != null and japanese.search(t) == null and not raw in fonts and not allowed.any(func(x): return x.search(t) != null)
func note(raw, where):
	raw = str(raw)
	if not raw.strip_edges().is_empty() and is_left(raw): found.get_or_add(raw, where)
func items(m, where):
	for i in m.item_count:
		if m.has_method("get_item_metadata") and m.get_item_metadata(i) is Font: continue
		note(m.get_item_text(i), where)
		if m.has_method("get_item_tooltip"): note(m.get_item_tooltip(i), where)
		if m is PopupMenu and m.get_item_submenu_node(i): items(m.get_item_submenu_node(i), where)
func rows(it, columns, where):
	while it:
		for c in columns:
			note(it.get_text(c), where); note(it.get_tooltip_text(c), where)
			for b in it.get_button_count(c): note(it.get_button_tooltip_text(c, b), where)
		rows(it.get_first_child(), columns, where); it = it.get_next()
func one(n, where):
	if n.auto_translate_mode == Node.AUTO_TRANSLATE_MODE_DISABLED and n is Button and n.tooltip_text.is_absolute_path(): return
	if n is AcceptDialog: note(n.ok_button_text, where); note(n.dialog_text, where)
	if n is Control: note(n.tooltip_text, where)
	if n is TextEdit or n is LineEdit: note(n.placeholder_text, where)
	elif "text" in n and not n is OptionButton: note(n.text, where)
	for p in ["suffix", "prefix", "title", "suffix_x", "suffix_y"]:
		if p in n and n.get(p) is String: note(n.get(p), where)
	if n is FramePaletteButton or n is RegisteredPalettesButton: return # names of palettes, also of the ones of the tests before this
	if n is PopupMenu or n is OptionButton or n is ItemList: items(n, where)
	if n is MenuButton: items(n.get_popup(), where)
	if n is TabBar or n is TabContainer:
		for i in n.get_tab_count(): note(n.get_tab_title(i), where); note(n.get_tab_tooltip(i), where)
	if n is Tree and n.get_root(): rows(n.get_root(), n.columns, where)
func walk(n):
	if NAMES.any(func(x): return str(n.get_path()).contains(x)): return
	one(n, "%s %s" % [n.get_class(), str(n.get_path()).right(80)])
	for c in n.get_children(): if c != self: walk(c)
func result(n):
	for t in found: print("DBG LEFT ", JSON.stringify(t), "  @ ", found[t])
	ok("%s: %s texts without a translation%s" % [n, found.size(), "" if found.is_empty() else " %s" % [found]], found.is_empty()); found.clear()
func wide(page):
	return page.find_children("*", "Control", true, false).any(func(c): return c.is_visible_in_tree() and c.size.x > page.get_parent().size.x + 1)
func files(path, res):
	for f in DirAccess.get_files_at(path): if f.get_extension() in ["tscn", "gd"]: res.append(path.path_join(f))
	for d in DirAccess.get_directories_at(path): files(path.path_join(d), res)
	return res
func sources():
	var scene = RegEx.create_from_string(SCENE_TEXT); var code = RegEx.create_from_string(CODE_TEXT); var count = 0
	for f in files("res://src", []) + files("res://addons/keychain", []):
		for m in (scene if f.ends_with("tscn") else code).search_all(FileAccess.get_file_as_string(f)): note(m.get_string(1).c_unescape(), f); count += 1
	ok("read the sources: %s" % count, count > 1500); result("sources")
func words():
	var text = FileAccess.get_file_as_string("res://Translations/ja_JP.po"); var bad = RegEx.create_from_string("(?m)^(?:msgstr )?\".*使[うえいっわ].*$").search_all(text).map(func(m): return m.get_string())
	ok("使用 is written instead of 使う %s" % [bad], bad.is_empty())
func _ready():
	await start(); var locale = TranslationServer.get_locale(); Global.set_locale("ja_JP"); await w(5); sources(); words()
	var pr = await fresh(Vector2i(16, 16)); var tm = Global.top_menu_container
	for f in OS.get_system_fonts(): fonts[f] = true
	for f in Global.get_available_font_names() if Global.has_method("get_available_font_names") else []: fonts[f] = true
	walk(get_tree().root); result("main window")
	for p in tm.get_property_list():
		var d = tm.get(p.name)
		if not d is TopMenuContainer.Dialog or p.name == "about_dialog": continue
		d.instantiate_scene(); await w(1); d.node.popup_centered(); await w(3); walk(d.node); d.node.hide(); await w(1)
	result("dialogs")
	var pd = tm.preferences_dialog.node; pd.popup_centered(); await w(3); var bad = []
	for i in pd.list.item_count:
		pd.list.select(i); pd.list.item_selected.emit(i); await w(3)
		if wide(pd.right_side): bad.append(pd.list.get_item_text(i))
	ok("%s pages of the preferences fit in the width %s" % [pd.list.item_count, bad], pd.list.item_count > 10 and bad.is_empty()); pd.hide()
	for t in Tools.tools: Tools.assign_tool(t, MOUSE_BUTTON_LEFT); await w(2); walk(Tools._slots[MOUSE_BUTTON_LEFT].tool_node)
	result("tools")
	var fx = get_tree().root.find_children("*", "PanelContainer", true, false).filter(func(x): return x is LayerFXPanel)[0]
	for e in fx.effects: var n = fx._create_effect_node(pr.layers[0], e.duplicate()); add_child(n); note(e.name, "effect"); walk(n); n.free()
	result("layer effects")
	var l3 = Layer3D.new(pr); Global.animation_timeline.add_layer(l3, pr); await w(5); Tools.assign_tool("3DShapeEdit", MOUSE_BUTTON_LEFT); await w(3)
	var tool = Tools._slots[MOUSE_BUTTON_LEFT].tool_node; tool.layer_3d = l3; walk(tool)
	for t in Layer3D.ObjectType:
		var o = l3.create_node(Layer3D.ObjectType[t], BoxMesh.new() if t == "ARRAY_MESH" else null); note(o.name, "object")
		if not o.is_inside_tree(): l3.add_new_node(o)
		for c in tool._create_object_property_nodes(o): walk(c); c.free()
	walk(get_tree().root.find_child("3D Object Tree", true, false)); result("3D objects"); Global.set_locale(locale); done()
