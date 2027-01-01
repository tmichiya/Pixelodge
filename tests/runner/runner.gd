extends Node
## Runs many tests in one launch, and restores the state of the app between them.
## The names of the tests are in ZZ_TESTS, their scripts in res://zz/.
const SKIP := ["current_project_index", "layouts", "pixelorama_has_loaded", "can_draw", "has_focus"]
var log_errors := ErrLog.new()
var snap := {}
class ErrLog extends Logger:
	var scripts := 0; var in_test := false
	func _log_error(_fn, file, _line, _code, _why, _ed, type, traces):
		if type == ERROR_TYPE_SCRIPT:
			scripts += 1
			if "/zz/" in file: in_test = true
			for t in traces: if t.get_frame_count() > 0 and "/zz/" in t.get_frame_file(0): in_test = true
func frames(n): for i in n: await get_tree().process_frame
func simple(v): return typeof(v) in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME, TYPE_COLOR, TYPE_VECTOR2, TYPE_VECTOR2I, TYPE_RECT2, TYPE_RECT2I, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_INT32_ARRAY]
func props(o):
	var d := {}
	for p in o.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not p.name in SKIP and not p.name.begins_with("_"):
			var v = o.get(p.name); if simple(v): d[p.name] = v
	return d
func put(o, d):
	for k in d:
		if typeof(o.get(k)) != typeof(d[k]) or o.get(k) != d[k]: o.set(k, d[k])
func objs(): return [Global, Tools, Global.camera, Global.animation_timeline, Tools.dithering, Tools.edit_unit, Tools.hidden_area_lock, OpenSave]
func deep():
	var d := {}
	for o in [Global, Tools, Global.camera, Global.animation_timeline, Global.canvas, Global.canvas.selection, Global.canvas.selection.transformation_handles, Global.top_menu_container, Global.control, Tools.edit_unit, Tools.hidden_area_lock, Tools.dithering, Palettes, Global.tabs, OpenSave]:
		for p in o.get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var v = o.get(p.name); d[(o.name if o is Node else str(o.get_script().get_global_name())) + "." + p.name] = str(v).left(80) if simple(v) or v == null else ("null" if v is Object and not is_instance_valid(v) else type_string(typeof(v)) + (str(v.size()) if v is Array or v is Dictionary else ""))
	return d
func grids():
	var d := {}
	for i in Global.grids.size(): d[i] = props(Global.grids[i])
	return d
func fonts(): var t = Global.control.theme; return [t, t.default_font, t.default_font_size, Global.font_size, Global.theme_font_name, Global.theme_font]
func take():
	var cfg = Global.config_cache.encode_to_text(); snap.cfg = cfg
	snap.props = objs().map(props); snap.locale = TranslationServer.get_locale();
	snap.inputs = {}; for a in InputMap.get_actions(): snap.inputs[a] = InputMap.action_get_events(a).map(func(e): return e.duplicate())
	snap.profile = Keychain.profile_index; snap.binds = Keychain.profiles.map(func(p): return p.bindings.duplicate(true)); snap.nprof = Keychain.profiles.size()
	snap.hide_single_tab = Global.top_menu_container.main_ui.hide_single_tab; snap.grids = grids(); snap.scale = get_window().content_scale_factor; snap.size = get_window().size; snap.mode = get_window().mode; snap.tools = [Tools.get_tool(1).tool_node.name, Tools.get_tool(2).tool_node.name]
	snap.colors = [Tools.get_assigned_color(1), Tools.get_assigned_color(2)]; snap.lay = Global.top_menu_container.selected_layout; snap.nlay = Global.layouts.size(); snap.root = get_tree().root.get_children(); snap.ctl = Global.control.get_children()
func close_projects():
	while Global.projects.size() > 1:
		Global.projects[0].has_changed = false; Global.tabs.delete_tab(0); await frames(1)
	while Global.tabs.tab_count > 1: Global.tabs.remove_tab(0)
func restore():
	Input.flush_buffered_events()
	for b in [1, 2, 3]:
		var e = InputEventMouseButton.new(); e.button_index = b; e.pressed = false; Input.parse_input_event(e)
	for k in [KEY_SHIFT, KEY_CTRL, KEY_ALT]:
		if Input.is_key_pressed(k): var e = InputEventKey.new(); e.keycode = k; e.pressed = false; Input.parse_input_event(e)
	if get_viewport().gui_is_dragging(): get_viewport().gui_cancel_drag()
	get_tree().paused = false; Engine.time_scale = 1.0
	Global.animation_timeline.play_animation(false, true) if Global.animation_timeline.has_method("play_animation") and Global.animation_timeline.animation_timer and not Global.animation_timeline.animation_timer.is_stopped() else null
	for x in get_tree().root.find_children("*", "Window", true, false):
		if x.visible and not x is FloatingWindow: x.hide()
	await frames(2)
	for x in get_tree().root.get_children(): if not x in snap.root and x != self: x.queue_free()
	var p = Project.new([], "untitled", Vector2i(64, 64)); p.layers.append(PixelLayer.new(p)); p.frames.append(p.new_empty_frame()); Global.projects.append(p); p.change_project(); Global.tabs.current_tab = Global.tabs.tab_count - 1; await frames(2)
	await close_projects()
	Global.config_cache.clear(); Global.config_cache.parse(snap.cfg); Global.config_cache.save(Global.CONFIG_PATH)
	while Keychain.profiles.size() > snap.nprof: Keychain.profiles.pop_back()
	for i in snap.nprof: Keychain.profiles[i].bindings = snap.binds[i].duplicate(true)
	Keychain.change_profile(snap.profile)
	for a in snap.inputs:
		if not InputMap.has_action(a): InputMap.add_action(a)
		InputMap.action_erase_events(a); for e in snap.inputs[a]: InputMap.action_add_event(a, e)
	var o = objs(); for i in o.size(): put(o[i], snap.props[i])
	if grids() != snap.grids: Global.update_grids(snap.grids.duplicate(true))
	if TranslationServer.get_locale() != snap.locale: Global.set_locale(snap.locale)
	if Global.control.theme != snap.get("themeobj"): Themes.change_theme(Global.theme_preset_index); snap.themeobj = Global.control.theme
	if fonts() != snap.get("fonts"):
		Themes.apply_font_size(Global.control.theme); Themes.apply_fonts(Global.control.theme); snap.fonts = fonts()
	if get_window().content_scale_factor != snap.scale: Global.control.set_display_scale()
	if get_window().mode != snap.mode: get_window().mode = snap.mode
	if get_window().size != snap.size: get_window().size = snap.size; await frames(4) # the layout keeps the sizes of the panels that it has now
	var top = Global.top_menu_container; var ui = top.main_ui
	while Global.layouts.size() > snap.nlay: Global.layouts.pop_back()
	if top.zen_mode: top.zen_mode = false
	if ui.hide_single_tab != snap.hide_single_tab: top.window_menu_id_pressed(Global.WindowMenu.MOVABLE_PANELS)
	for layout in Global.layouts:
		for d in Global.default_layouts: if layout.resource_path.get_file() == d.resource_path.get_file(): layout.layout_reset_path = d.resource_path
		layout.reset(); LayoutTools.reset(layout)
	top.populate_layouts_submenu(); top.set_layout(snap.lay); ui.restore_windows()
	for i in 2: Tools.assign_tool(snap.tools[i], i + 1, true); Tools.assign_color(snap.colors[i], i + 1)
	TileSetPanel.placing_tiles = false; TileSetPanel.tile_editing_mode = TileSetPanel.TileEditingMode.AUTO
	Global.dialog_open(false); Global.can_draw = true; get_viewport().gui_release_focus(); await frames(6)
	print("STATE projects ", Global.projects.size(), " tabs ", Global.tabs.tab_count, " tab ", Global.tabs.current_tab, " index ", Global.current_project_index, " same ", Global.current_project == Global.projects[-1], " cel ", Global.current_project.current_frame, ",", Global.current_project.current_layer, " win ", get_window().size, " auto ", Global.autosave_interval if "autosave_interval" in Global else "")
func _ready():
	# Waiting for the screen and for tooltips takes most of the time of the tests.
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); OS.low_processor_usage_mode_sleep_usec = 1000
	OS.add_logger(log_errors); await Global.pixelorama_opened; await frames(10)
	for x in get_tree().root.find_children("*", "Window", true, false): if x.visible and not x is PopupMenu and not x is FloatingWindow: x.hide()
	var alone = OS.get_environment("ZZ_ALONE") != ""; take()
	if not alone: await restore()
	var before = deep(); var limit = float(OS.get_environment("ZZ_LIMIT")) if OS.has_environment("ZZ_LIMIT") else 60.0
	for t in OS.get_environment("ZZ_TESTS").split(" ", false):
		print("TEST ", t); var t0 = Time.get_ticks_msec(); log_errors.in_test = false; log_errors.scripts = 0
		var s = load("res://zz/%s.gd" % t)
		if s == null or not s.can_instantiate(): print("FAIL cannot load"); print("END %s fails 1 script 1 ms 0" % t); continue
		var n = s.new(); get_tree().root.add_child(n)
		while not n.finished and Time.get_ticks_msec() - t0 < limit * 1000 and not log_errors.in_test: await get_tree().process_frame
		if log_errors.in_test: await frames(3)
		elif not n.finished: print("FAIL timeout"); n.fails += 1
		var ms = Time.get_ticks_msec() - t0; print("END %s fails %d script %d ms %d" % [t, n.fails, log_errors.scripts, ms]); n.finished = true
		if alone: break
		n.queue_free(); await frames(2); t0 = Time.get_ticks_msec(); await restore(); print("RESTORE ms ", Time.get_ticks_msec() - t0)
		if OS.has_environment("ZZ_LEAKS"):
			var a = deep(); for k in a: if a[k] != before.get(k): print("LEAK ", t, " ", k, ": ", before.get(k), " -> ", a[k])
			before = a
	print("ALL DONE"); get_tree().quit()
