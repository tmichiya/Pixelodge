# Icons of dialogs that are loaded after the theme was chosen have the color of the theme.
func check(n):
	var bad = {}
	for t in get_tree().root.find_children("*", "TextureRect", true, false):
		if t.texture == null or not t.texture.resource_path.ends_with(".svg") or not t.get_parent() is BaseButton: continue
		if not (t.modulate.v < .5 or t.self_modulate.v < .5 or t.get_parent().modulate.v < .5): bad[str(t.get_path()).right(110)] = 1
	ok("%s %s %s" % [n, bad.size(), bad.keys().slice(0, 12)], bad.is_empty())
func _ready():
	await start(); Themes.change_theme(2); await w(5); check("light theme")
	var top = Global.top_menu_container; var n = 0
	for p in top.get_property_list():
		var v = top.get(p.name); if v is Object and is_instance_valid(v) and "node" in v and v.has_method("popup") and not v is Window: v.popup(); await w(3); n += 1; if v.node: v.node.hide()
	await w(3); check("%d dialogs" % n); done()
