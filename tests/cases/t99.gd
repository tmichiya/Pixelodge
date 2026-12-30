func mouse(p, pressed = null):
	var e = InputEventMouseButton.new() if pressed != null else InputEventMouseMotion.new()
	e.position = p; e.global_position = p
	if pressed != null: e.button_index = 1; e.pressed = pressed; e.button_mask = 1 if pressed else 0
	else: e.button_mask = 1 if get_meta("down", false) else 0
	if pressed != null: set_meta("down", pressed)
	get_viewport().push_input(e, true); await w(2)
func _ready():
	await start(); await full_layouts(); get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1500, 950); await w(8); await fresh(Vector2i(32, 32)); var ui = Global.control.main_ui; var n = 0; Global.layouts[Global.top_menu_container.selected_layout].reset(); await w(8)
	for h in ui._split_container.get_children():
		var hz = h.layout_split.is_horizontal(); ok("grab size", is_equal_approx(h.size.x if hz else h.size.y, 8))
		for side in [-3, 3]:
			var p = h.get_global_rect().get_center() + (Vector2(side, 0) if hz else Vector2(0, side)); var old = h.get_global_rect().position; await mouse(p); var hov = get_viewport().gui_get_hovered_control()
			
			var d = Vector2(-30, 0) if hz else Vector2(0, -30); await mouse(p, true); await mouse(p + d); await mouse(p + d, false); await w(3)
			var mv = h.get_global_rect().position - old; if mv != Vector2.ZERO: n += 1
			var l = mv.x if hz else mv.y; ok("drag %s %s %s" % [h.layout_split.direction, side, l], absf(l) < 1 or absf(l + 30 + (-side if false else 0)) < 5)
	ok("moved %s" % n, n >= 4)
	done()
