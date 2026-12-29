func order(finite, at := 0): return TagPlayback.get_order(Global.current_project, at, finite).map(func(i): return i + 1)
func tag(a, b, o, r): 
	var t = AnimationTag.new("t", Color.RED, a, b); t.play_order = o; t.repeat = r; return t
func tags(l): var a: Array[AnimationTag] = []; a.assign(l); Global.current_project.animation_tags = a
func run(n, tl): 
	var a = []
	for i in n:
		tl.animation_timer.stop(); tl._on_AnimationTimer_timeout(); a.append(Global.current_project.current_frame + 1)
	return a
func _ready():
	await start(); var pr = await fresh(Vector2i(8, 8)); var tl = Global.animation_timeline; var F = Motion.PlayOrder.FORWARD; var B = Motion.PlayOrder.BACKWARDS; var P = Motion.PlayOrder.PING_PONG; var Q = Motion.PlayOrder.PING_PONG_BACKWARDS
	for i in 4: tl.add_frame()
	await w(); ok("5 frames", pr.frames.size() == 5); Global.play_only_tags = false
	tags([tag(1, 3, F, 1)]); ok("plain tag not needed", not TagPlayback.is_needed(pr))
	for e in [[F, 2, [1,2,3,1,2,3,4,5]], [P, 1, [1,2,3,4,5]], [P, 2, [1,2,3,2,1,4,5]], [P, 3, [1,2,3,2,1,2,3,4,5]], [Q, 2, [3,2,1,2,3,4,5]], [B, 1, [3,2,1,4,5]]]:
		tags([tag(1, 3, e[0], e[1])]); ok("manual %s" % [e], order(true) == e[2])
	tags([tag(2, 3, F, 0)]); ok("endless inside", order(false, 1) == [2, 3]); ok("endless outside", order(false, 0) == [1,2,3,4,5]); ok("endless once", order(true, 1) == [1,2,3,4,5])
	tl.animation_loop = tl.LoopType.CYCLE
	tags([tag(2, 3, F, 2)]); pr.change_cel(0); tl.play_forward.button_pressed = true; ok("cycle", run(9, tl) == [2,3,2,3,4,5,1,2,3]); tl.play_forward.button_pressed = false
	pr.change_cel(0); tags([tag(2, 3, F, 0)]); tl.play_forward.button_pressed = true; var r = run(6, tl); ok("endless from outside %s" % [r], r == [2,3,4,5,1,2]); pr.change_cel(2); r = run(4, tl); ok("jump inside %s" % [r], r == [2,3,2,3]); tl.play_forward.button_pressed = false
	tags([tag(2, 3, P, 2)]); pr.change_cel(4); tl.play_backwards.button_pressed = true; r = run(6, tl); ok("backwards %s" % [r], r == [4,2,3,2,1,5]); tl.play_backwards.button_pressed = false
	tl.animation_loop = tl.LoopType.PINGPONG; tags([tag(2, 3, B, 1)]); pr.change_cel(0); tl.play_forward.button_pressed = true; r = run(9, tl); ok("ping-pong loop %s" % [r], r == [3,2,4,5,4,2,3,1,3]); tl.play_forward.button_pressed = false
	tl.animation_loop = tl.LoopType.NO; pr.change_cel(0); tl.play_forward.button_pressed = true; r = run(4, tl); ok("no loop", r == [3,2,4,5]); ok("running", tl.is_animation_running); tl._on_AnimationTimer_timeout(); ok("stopped", not tl.is_animation_running and not tl.play_forward.button_pressed and pr.current_frame == 4)
	tl.animation_loop = tl.LoopType.CYCLE; tags([tag(1, 3, B, 1)]); tl.play_once(); ok("once starts at the tag's end", pr.current_frame == 2 and tl.is_animation_running); r = run(4, tl); ok("once", r == [2,1,4,5]); tl._on_AnimationTimer_timeout(); ok("once stops", not tl.is_animation_running)
	Global.play_only_tags = true; tags([tag(1, 5, F, 2), tag(2, 4, P, 1)]); pr.change_cel(1); ok("only tag %s" % [order(false, 1)], order(false, 1) == [2,3,4,3]); ok("only tag once", order(true, 1) == [2,3,4])
	Global.play_only_tags = false; pr.frames[2].is_included = false; ok("excluded frame", order(true) == [1,2,4,5,1,2,4,5]); pr.frames[2].is_included = true
	pr.frames[0].motion.play_order = B; tags([tag(1, 3, B, 1)]); ok("backwards motion %s" % [order(true)], order(true) == [5,4,1,2,3]); pr.frames[0].motion.play_order = F
	tags([tag(1, 3, B, 1)]); var cp = Global.control.find_children("*", "", true, false).filter(func(n): return n.get_script() and n.get_script().resource_path.ends_with("CanvasPreview.gd"))[0]; pr.change_cel(0); cp.frame_index = 0; var a = []
	for i in 6: cp._on_AnimationTimer_timeout(); a.append(cp.frame_index + 1)
	cp.animation_timer.stop(); ok("preview %s" % [a], a == [4,5,3,2,1,4])
	tl.play_forward.button_pressed = true; await get_tree().create_timer(1).timeout; ok("really plays", tl.is_animation_running and not tl.animation_timer.is_stopped()); tl.play_forward.button_pressed = false
	var d = tl.find_child("TagProperties", true, false); if d == null: d = get_tree().root.find_child("TagProperties", true, false)
	d.show_dialog(Rect2i(), 0, true); await w(3); ok("dialog shows", d.play_order_button.selected == B and d.repeat_slider.value == 1); await shot("tag"); d.play_order_button.select(Q); d.repeat_slider.value = 4; d.confirmed.emit(); d.hide(); await w(); var g = pr.animation_tags[0]; ok("dialog sets", g.play_order == Q and g.repeat == 4)
	await undo(); ok("undo", pr.animation_tags[0].play_order == B); await redo(); ok("redo", pr.animation_tags[0].repeat == 4)
	d.show_dialog(Rect2i(), 1, false, PackedInt32Array([3, 4])); ok("new tag defaults", d.play_order_button.selected == F and d.repeat_slider.value == 1); d.confirmed.emit(); d.hide(); await w(); ok("new tag", pr.animation_tags.size() == 2 and not pr.animation_tags[1].changes_playback())
	tl.copy_frames([0, 1, 2], 4, true, pr.animation_tags[0]); await w(); g = pr.animation_tags[-1]; ok("copied tag", g.from == 6 and g.to == 8 and g.play_order == Q and g.repeat == 4)
	var same = func(q): return q != pr and q.animation_tags.size() == 3 and q.animation_tags[0].play_order == Q and q.animation_tags[0].repeat == 4 and not q.animation_tags[1].changes_playback()
	var path = ProjectSettings.globalize_path("user://tag.pxo"); OpenSave.save_pxo_file(path, true, pr); OpenSave.open_pxo_file(path); await w(5); ok("pxo", same.call(Global.current_project)); DirAccess.remove_absolute(path)
	path = ProjectSettings.globalize_path("user://tag.aseprite"); AsepriteExporter.save_aseprite_file(pr, path); AsepriteParser.open_aseprite_file(path); await w(5); ok("aseprite", same.call(Global.current_project)); DirAccess.remove_absolute(path)
	var bytes = Edge3Writer.new().write(pr.file); var e3 = Edge3Parser.new(); var res = e3.read(bytes, "x"); ok("edg3", same.call(res.assets[0] if "assets" in res else res.file.assets[0]))
	done()
