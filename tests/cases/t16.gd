var seen := []
func _ready():
	await start()
	var t = Global.top_menu_container; var tl = Global.animation_timeline
	var pr = await fresh(); tl.add_frame(); await w(3); tl.add_frame(); await w(3); ok("3", pr.frames.size() == 3 and pr.current_frame == 2); pr.fps = 20
	tl.animation_loop = 1
	Global.cel_switched.connect(func(): if seen.is_empty() or seen[-1] != pr.current_frame: seen.append(pr.current_frame))
	await p(t.frame_menu, "Play once from the start"); await get_tree().create_timer(.6).timeout
	ok("once %s" % [seen], seen == [0,1,2] and not tl.is_animation_running and not tl.play_forward.button_pressed)
	seen.clear(); pr.get_current_motion().play_order = Motion.PlayOrder.PING_PONG
	await p(t.frame_menu, "Play once from the start"); await get_tree().create_timer(.8).timeout; ok("pingpong %s" % [seen], seen == [0,1,2,1,0] and not tl.is_animation_running)
	seen.clear(); pr.get_current_motion().play_order = Motion.PlayOrder.BACKWARDS
	await p(t.frame_menu, "Play once from the start"); await get_tree().create_timer(.6).timeout; ok("backwards %s" % [seen], seen == [2,1,0] and not tl.is_animation_running)
	pr.get_current_motion().play_order = 0; seen.clear(); tl.play_forward.button_pressed = true; await get_tree().create_timer(.7).timeout; ok("normal still loops %s" % [seen], seen.size() > 4 and tl.is_animation_running); tl.play_forward.button_pressed = false
	done()
