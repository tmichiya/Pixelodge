func tips(): return get_tree().root.find_children("*", "PopupPanel", true, false).filter(func(q): return q.theme_type_variation == &"TooltipPanel" and q.visible and not q.is_queued_for_deletion())
func hover(b): # a tooltip closes when another window takes the focus
	for i in 10: var q = await hover_once(b); if q: return q; await get_tree().create_timer(.3).timeout
func hover_once(b):
	var v = b.get_viewport(); var pos = b.get_global_transform_with_canvas() * (b.size / 2); var t0 = Time.get_ticks_msec()
	for q in [Vector2(3, 3), null, pos + Vector2(1, 0), pos]:
		if q == null:
			while tips().size() > 0 and Time.get_ticks_msec() - t0 < 1000: await w(1)
			continue
		var e = InputEventMouseMotion.new(); e.position = q; e.global_position = q; e.relative = Vector2(1, 1); v.push_input(e, true); await w(2)
	t0 = Time.get_ticks_msec()
	await w(3); var id = 0; var n = 0 # the tooltip of the last place can still be there for a moment
	while n < 6 and Time.get_ticks_msec() - t0 < 2000:
		var a = tips(); var i = a[-1].get_instance_id() if a.size() > 0 else 0
		n = n + 1 if i != 0 and i == id else 0; id = i; await w(1)
	return instance_from_id(id) if n >= 6 else null
func texts(c): return c.find_children("*", "Label", true, false).map(func(l): return l.text)
func setk(a, k):
	InputMap.action_erase_events(a)
	if k: var e = InputEventKey.new(); e.keycode = k; InputMap.action_add_event(a, e)
func con(a, b): return DesignColors.get_contrast(a, b)
func img(p, n):
	await get_tree().create_timer(.15).timeout; p.get_texture().get_image().save_png("user://d_%s.png" % n)
func _ready():
	await start(); var R = get_tree().root
	var play = R.find_child("PlayForward", true, false); var onion = R.find_child("OnionSkinning", true, false); var pp = R.find_child("PixelPerfect", true, false); var pen = Tools.tools["Pencil"].button_node
	for b in [play, onion, pp, pen, R.find_child("AddLayer", true, false), R.find_child("AddFrame", true, false)]:
		var q = await hover(b)
		if q: print("DBG ", b.name, " ", texts(q), " ", q.size); await img(q, b.name)
	var q = await hover(play); ok("play %s" % [texts(q)], texts(q) == ["再生", "F5"])
	var ls = q.find_children("*", "Label", true, false)
	ok("badge", ls[1] is KeyBadge and ls[1].global_position.x >= ls[0].get_global_rect().end.x + 6); ok("smaller", ls[1].get_theme_font_size("font_size") < ls[0].get_theme_font_size("font_size"))
	var sb = ls[1].get_theme_stylebox("normal"); ok("radius", sb.corner_radius_top_left == ThemeShapes.CONTROL_RADIUS); ok("bg", sb.bg_color == DesignColors.get_color("background")); ok("color", ls[1].get_theme_color("font_color") == DesignColors.get_color("text_sub"))
	ok("inside", Rect2(Vector2.ZERO, q.size).encloses(ls[1].get_global_rect()) and q.size.y < 40)
	setk("onion_skinning_toggle", 0); q = await hover(onion); ok("no key %s" % [texts(q)], texts(q) == ["オニオンスキン"])
	setk("onion_skinning_toggle", KEY_F9); q = await hover(onion); ok("changed %s" % [texts(q)], texts(q) == ["オニオンスキン", "F9"])
	setk("pixel_perfect", 0); q = await hover(pp); ok("lines %s" % [texts(q)], texts(q) == ["ピクセルパーフェクト", "線の角の余分な点を除去"])
	setk("pixel_perfect", KEY_F8); q = await hover(pp); var a = texts(q); ok("lines and key %s" % [a], a.size() == 3 and a[1] == "F8"); await img(q, "pp_key")
	setk("left_pencil_tool", KEY_P); setk("right_pencil_tool", KEY_F7); q = await hover(pen); ok("tool %s" % [texts(q)], q.find_children("*", "Label", true, false).filter(func(l): return l is KeyBadge).size() == 3); await img(q, "pen_both")
	for i in Themes.themes.size():
		Themes.change_theme(i); await w(3); q = await hover(play); var k = q.find_children("*", "Label", true, false)[1]; var s = k.get_theme_stylebox("normal"); var pan = q.get_theme_stylebox("panel").bg_color
		ok("theme %s text %.1f badge %.2f" % [Themes.themes[i].name, con(k.get_theme_color("font_color"), s.bg_color), con(s.bg_color, pan)], con(k.get_theme_color("font_color"), s.bg_color) >= 4.4 and con(s.bg_color, pan) > 1.09); await img(q, "th%d" % i)
		q = await hover(pen); await img(q, "tp%d" % i)
	Themes.change_theme(9); await w(3)
	for sz in [10, 13, 20]:
		Global.font_size = sz; Themes.apply_font_size(Global.control.theme); await w(3); q = await hover(play); var l = q.find_children("*", "Label", true, false); print("DBG font ", sz, " ", l.map(func(x): return x.get_theme_font_size("font_size"))); ok("size", l[1].get_theme_font_size("font_size") >= 10)
	Global.font_size = 13; Themes.apply_font_size(Global.control.theme)
	for s in [1.5, 2.0]:
		Global.shrink = s; Global.control.set_display_scale(); await w(10); q = await hover(play if s < 2 else pen); if q: await img(q, "sc%d" % int(s * 100))
		ok("scale", q != null)
	Global.shrink = 1.0; Global.control.set_display_scale()
	Global.set_locale("en_US"); await w(5); q = await hover(play); print("DBG en ", texts(q)); done()
