# the terms follow CLIP STUDIO PAINT, and words with two meanings have two translations
const MODES := ["通常", "消去", "比較(暗)", "乗算", "焼き込みカラー", "焼き込み(リニア)", "比較(明)", "スクリーン", "覆い焼きカラー", "加算", "オーバーレイ", "ソフトライト", "ハードライト", "差の絶対値", "除外", "減算", "除算", "色相", "彩度", "カラー", "輝度", "交差", "色の一致"]
const OLD := "描画モードの変更|ブレンドモード|ブレンドした|フラット化|色曲線|ポスタライズ|色の反転|スタビライザ|エイリアシング|ブラー|しきい値|許容範囲|矩形|バケツ|差分|排他|除法|レイヤーと統合|レイヤーを統合|アルファをロック"
func texts(m): return range(m.item_count).filter(func(i): return not m.is_item_separator(i)).map(func(i): return tr(m.get_item_text(i)))
func _ready():
	await start(); var locale = TranslationServer.get_locale(); Global.set_locale("ja_JP"); await w(5)
	var pr = await fresh(Vector2i(8, 6)); var tl = Global.animation_timeline; tl.add_layer(PixelLayer.new(pr), pr); await w(3)
	var layers: Array[BaseLayer] = []; layers.assign([pr.layers[0]])
	# blend modes: properties, menu and sprites
	var ob = OptionButton.new(); add_child(ob); BlendModeMenu.fill_button(ob, layers); ok("properties %s" % [texts(ob)], texts(ob) == MODES)
	var heads = range(ob.item_count).filter(func(i): return ob.is_item_separator(i)).map(func(i): return tr(ob.get_item_text(i))); ok("the groups %s" % [heads], heads.slice(0, 2) == ["暗く", "明るく"]); ob.free()
	var menu = Global.top_menu_container.layer_menu.blend_mode_submenu; menu.about_to_popup.emit(); ok("menu", texts(menu) == MODES)
	var bar = PartToolbar.new(); add_child(bar); var parts = texts(bar.blend_mode_button); ok("sprites %s" % [parts], parts.size() == 18 and parts.all(func(x): return x in MODES))
	ok("layer folders", BlendModeMenu.get_mode_text("Pass through") == "通過")
	# the same words in other places
	ok("other places", [tr("Add"), tr("Color"), tr("Lighten"), tr("Darken"), tr("Zoom"), tr("Color Picker")] == ["追加", "色", "明るく", "暗く", "ズーム", "カラーピッカー"])
	ok("tools", ["ColorPicker", "Zoom", "Bucket", "Pan"].map(func(t): return Tools.tools[t].get_text()) == ["スポイト", "虫めがね", "塗りつぶし", "手のひら"])
	Tools.assign_tool("Shading", MOUSE_BUTTON_LEFT); await w(3); var words = []
	for b in Tools.get_tool(1).tool_node.find_children("*", "OptionButton", true, false): words.append_array(texts(b))
	ok("shading %s" % [words], "明るく" in words and "暗く" in words); Tools.assign_tool("ColorPicker", MOUSE_BUTTON_LEFT); await w(3); var label = Tools.get_tool(1).tool_node.get_node("Label"); ok("options of the tool", tr(label.text) == "スポイト")
	# the menu of a layer says what is merged
	var flat = func(list, i):
		pr.selected_cels.clear()
		for l in list: pr.selected_cels.append([0, l])
		pr.change_cel(0, list[-1]); await w(3); var row = tl.layer_vbox.get_children().filter(func(b): return b.layer_index == i)[0]; row._update_popup_menu(); return tr(row.popup_menu.get_item_text(row.popup_menu.get_item_index(row.MenuOptions.FLATTEN)))
	var one = await flat.call([1], 1); var two = await flat.call([0, 1], 1); ok("one layer: %s, two layers: %s" % [one, two], one == "画像を統合" and two == "選択中のレイヤーを結合")
	# a language that does not have the new translations, and back
	Global.set_locale("fr_FR"); await w(5); ok("french: %s" % BlendModeMenu.get_mode_text("Add"), BlendModeMenu.get_mode_text("Add") == tr("Add") and tr("Add") != "Add" and label.text == tr("Color Picker") and texts(bar.blend_mode_button)[7] == tr("Add"))
	Global.set_locale("ja_JP"); await w(5); ok("japanese again", label.text == "スポイト" and texts(bar.blend_mode_button) == parts); bar.free()
	# no old terms are left
	var bad = RegEx.create_from_string("(?m)^(?:msgstr )?\"[^\"]*(?:" + OLD + ").*$").search_all(FileAccess.get_file_as_string("res://Translations/ja_JP.po")).map(func(m): return m.get_string()); ok("old terms %s" % [bad], bad.is_empty())
	await flat.call([0], 0); layers.assign(pr.layers); BlendModeMenu.set_blend_mode(layers, BaseLayer.BlendModes.ADD); ok("history", tr(pr.undo_redo.get_current_action_name()) == "合成モードの変更")
	Global.set_locale(locale); await w(3); done()
