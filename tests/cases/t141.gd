func _ready():
	await start(); var pr = await fresh(Vector2i(16, 12)); var tl = Global.animation_timeline; for i in 7: tl.add_frame()
	await w(5)
	for r in [6.0, 12.0, 20.0, 24.0, 30.0, 60.0]:
		pr.fps = r; await w(2); var n = [0]; var cb = func(): n[0] += 1
		var rate = 0.0; var is_right = false
		for attempt in 3: # the other tests can slow down a measurement for a moment
			n[0] = 0; Global.cel_switched.connect(cb); tl.play_forward.button_pressed = true; var t0 = Time.get_ticks_usec(); await get_tree().create_timer(2).timeout; rate = n[0] / ((Time.get_ticks_usec() - t0) / 1e6); tl.play_forward.button_pressed = false; Global.cel_switched.disconnect(cb); await w(3)
			print("RATE ", r, " ", rate, " app ", Engine.get_frames_per_second()); is_right = absf(rate - r) < maxf(r * .06, .6); if is_right: break
		ok("rate %s %.2f" % [r, rate], is_right)
	# ping pong, backwards, once
	tl.animation_loop = 2; pr.fps = 30.0; var seen = []; var cb2 = func(): seen.append(pr.current_frame)
	pr.selected_cels.clear(); pr.change_cel(5, 0); Global.cel_switched.connect(cb2); tl.play_forward.button_pressed = true; await get_tree().create_timer(.4).timeout; tl.play_forward.button_pressed = false; print(seen); ok("ping pong", seen.slice(0, 6) == [6, 7, 6, 5, 4, 3]); tl.animation_loop = 0; seen.clear(); tl.play_forward.button_pressed = true; await get_tree().create_timer(.6).timeout; ok("stops", not tl.is_animation_running and tl.animation_timer.is_stopped() and seen[-1] == 7); tl.animation_loop = 1
	seen.clear(); tl.play_backwards.button_pressed = true; await get_tree().create_timer(.3).timeout; tl.play_backwards.button_pressed = false; ok("backwards %s" % [seen], seen.slice(0, 3) == [6, 5, 4])
	done()
