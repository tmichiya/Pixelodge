# The direction of the linear gradient: the first color is at the start of the drag, the last one at its end
const L = MOUSE_BUTTON_LEFT; const A = Color(1, 0, 0); const M = Color(0, 1, 0); const B = Color(0, 0, 1)
const DRAGS = [[Vector2i(32, 32), Vector2i(4, 9), Vector2i(27, 9)], [Vector2i(32, 32), Vector2i(27, 9), Vector2i(4, 9)], [Vector2i(40, 12), Vector2i(5, 1), Vector2i(5, 10)], [Vector2i(12, 40), Vector2i(3, 35), Vector2i(3, 2)], [Vector2i(48, 16), Vector2i(3, 2), Vector2i(40, 13)], [Vector2i(16, 48), Vector2i(14, 3), Vector2i(1, 44)], [Vector2i(30, 20), Vector2i(0, 0), Vector2i(29, 19)], [Vector2i(300, 7), Vector2i(150, 3), Vector2i(153, 3)], [Vector2i(20, 20), Vector2i(-6, 4), Vector2i(25, 15)], [Vector2i(20, 20), Vector2i(7, 7), Vector2i(8, 7)]]
var n; var pr
func make(sz): pr = await fresh(sz)
func pic(): return cel().get_image().get_data()
func gradient(offsets, colors, mode = 0): var g = Gradient.new(); g.offsets = offsets; g.colors = colors; g.interpolation_mode = mode; n.gradient_edit.set_gradient(g)
func setup(repeat = 0, dither = 0, shape = 0): n._shape = shape; n._repeat = repeat; n._selected_dither_index = dither; n._fill_area = 2; n.update_config()
func off(a, b): return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), maxf(absf(a.b - b.b), absf(a.a - b.a)))
func along(q, a, b): return Vector2(q - a).dot(b - a) / (b - a).length_squared() # 0 at the start and 1 at the end
func folded(t, repeat):
	if repeat == 1: return fposmod(t, 1)
	return pingpong(t, 1) if repeat == 2 else clampf(t, 0, 1)
func worst(a, b, repeat = 0): # the largest difference between the picture and the expected colors, without the pixels where a repetition begins
	var m = 0.0
	for y in pr.size.y: for x in pr.size.x:
		var t = along(Vector2(x, y), Vector2(a), Vector2(b)); var edge = absf(t - roundf(t)) < .01
		if repeat == 3 and (t < -.0001 or t > 1.0001): m = maxf(m, at(x, y).a); continue
		if repeat == 1 and edge: continue
		m = maxf(m, off(at(x, y), A.lerp(B, folded(t, repeat))))
	return m
func inside(q): return Rect2i(Vector2i.ZERO, pr.size).has_point(q)
func ends(name, a, b, first = A, last = B):
	if inside(a): ok("%s start %s" % [name, at(a.x, a.y)], off(at(a.x, a.y), first) < .005)
	if inside(b): ok("%s end %s" % [name, at(b.x, b.y)], off(at(b.x, b.y), last) < .005)
func _ready():
	await start(); Tools.assign_tool("Gradient", L); await w(4); n = Tools.get_tool(L).tool_node; gradient([0, 1], [A, B])
	for d in DRAGS: for repeat in 4:
		var name = "%s repeat %s" % [d, repeat]; await make(d[0]); setup(repeat); n.draw_start(d[1]); n.draw_move(d[2]); await w(1); var preview = pic(); n.draw_end(d[2]); await w(2)
		ok(name + " preview", pic() == preview); ends(name, d[1], d[2]); var m = worst(d[1], d[2], repeat); ok("%s all %s" % [name, m], m < .03)
	# Dithering only uses the colors of the band, and both ends are plain
	for d in DRAGS.slice(0, 7): for dither in range(1, n.dithering_option_button.item_count):
		await make(d[0]); setup(0, dither); await stroke(L, d[1], d[2]); var name = "%s dither %s" % [d, dither]; ends(name, d[1], d[2]); var other = 0; var wrong = 0; var left = 0; var right = 0
		for y in pr.size.y: for x in pr.size.x:
			var c = at(x, y); var t = along(Vector2(x, y), Vector2(d[1]), Vector2(d[2])); if c != A and c != B: other += 1
			if (t <= 0 and c != A) or (t >= 1 and c != B): wrong += 1
			if t > 0 and t < .5 and c == B: left += 1
			if t > .5 and t < 1 and c == B: right += 1
		ok("%s %s %s %s %s" % [name, other, wrong, left, right], other == 0 and wrong == 0 and right > left)
	# Three colors, a hard band and transparent colors
	await make(Vector2i(41, 5)); setup(); gradient([0, .25, 1], [A, M, B]); await stroke(L, Vector2i(0, 2), Vector2i(40, 2)); ends("three", Vector2i(0, 2), Vector2i(40, 2)); ok("three, second color %s" % at(10, 2), off(at(10, 2), M) < .05)
	await make(Vector2i(41, 5)); gradient([0, .5], [A, B], 1); await stroke(L, Vector2i(40, 0), Vector2i(0, 0)); ok("constant", at(40, 1) == A and at(22, 1) == A and at(18, 1) == B and at(0, 1) == B)
	await make(Vector2i(9, 5)); gradient([0, 1], [Color(1, 0, 0, 0), A]); await stroke(L, Vector2i(0, 0), Vector2i(8, 0)); ok("transparent", at(0, 3).a == 0 and at(8, 3) == A); gradient([0, 1], [A, B])
	# The key for even angles: multiples of 22.5 degrees of the picture, with the length of the drag
	for c in [[Vector2i(40, 20), Vector2i(4, 4), Vector2i(20, 5), 0], [Vector2i(40, 20), Vector2i(4, 4), Vector2i(16, 15), 45], [Vector2i(20, 40), Vector2i(10, 36), Vector2i(11, 8), -90], [Vector2i(40, 20), Vector2i(4, 4), Vector2i(20, 11), 22.5]]:
		await make(c[0]); setup(); Input.action_press("shape_perfect"); n.draw_start(c[1]); n.draw_move(c[2]); await w(1); var preview = pic(); n.draw_end(c[2]); Input.action_release("shape_perfect"); await w(2); ok("angle %s preview" % c[3], pic() == preview)
		var a = Vector2(c[1]); var m = worst(a, a + Vector2.from_angle(deg_to_rad(c[3])) * a.distance_to(c[2])); ok("angle %s: %s" % [c[3], m], m < .03)
	# The key that moves the start, also when the last movement comes with the end of the drag
	for last in [Vector2i(26, 9), Vector2i(28, 11)]:
		await make(Vector2i(40, 20)); setup(); n.draw_start(Vector2i(4, 4)); n.draw_move(Vector2i(20, 6)); n._displace_origin = true; n.draw_move(Vector2i(26, 9)); await w(1); n.draw_end(last); await w(2)
		var moved = Vector2i(4, 4) + last - Vector2i(20, 6); var m = worst(moved, last); ok("moved start %s: %s" % [last, m], m < .03); ends("moved start", moved, last)
	# A click, a selection, undo and redo
	await make(Vector2i(9, 5)); await stroke(L, Vector2i(4, 2), Vector2i(4, 2)); ok("click", at(0, 0) == A and at(4, 2) == A and at(5, 2) == B and at(8, 4) == B)
	await make(Vector2i(20, 10)); await sel(Rect2i(5, 2, 10, 6)); await stroke(L, Vector2i(2, 4), Vector2i(17, 4)); var drawn = pic(); ok("selection", at(4, 4).a == 0 and at(15, 4).a == 0 and off(at(5, 4), A.lerp(B, .2)) < .03 and off(at(14, 4), A.lerp(B, .8)) < .03)
	await undo(); ok("undo", not cel().get_image().get_used_rect().has_area()); await redo(); ok("redo", pic() == drawn)
	# Radial: the pictures from before the change
	var hashes = []
	for d in DRAGS: for repeat in 4: for dither in [0, 2]: await make(d[0]); setup(repeat, dither, 1); await stroke(L, d[1], d[2]); hashes.append(pic())
	print("RADIAL ", hash(hashes)); ok("radial", hash(hashes) == RADIAL); setup()
	done()
const RADIAL = 611021789
