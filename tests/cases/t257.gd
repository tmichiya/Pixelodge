# Masks that are stacked on top of each other: all of them affect the layer below them
const SZ := Vector2i(12, 9)
var rng = RandomNumberGenerator.new()
var bad := {}
func rimg():
	var i = Image.create(SZ.x, SZ.y, false, Image.FORMAT_RGBA8)
	for y in SZ.y: for x in SZ.x: i.set_pixel(x, y, Color8(rng.randi() % 256, rng.randi() % 256, rng.randi() % 256, [0, 0, 128, 255, 255][rng.randi() % 5]))
	return i
func gen(pr, parent, depth, n):
	for k in n:
		var g = depth < 2 and rng.randf() < .3
		if g:
			var grp = GroupLayer.new(pr, "G"); gen(pr, grp, depth + 1, rng.randi_range(0, 3)); setup(grp, parent); pr.layers.append(grp)
		else:
			var l = PixelLayer.new(pr, "L"); setup(l, parent); pr.layers.append(l)
func setup(l, parent):
	l.parent = parent; l.visible = rng.randf() > .25; l.opacity = [1.0, 1.0, 1.0, .5, .3][rng.randi() % 5]
	var m = [0, 1, 2, 3, 2, 3, 2, 3][rng.randi() % 8]; l.clipping_mask = m == 1; l.mask_mode = m if m in [2, 3] else 0
	if l.mask_mode == 3: l.mask_mode = BaseLayer.MaskModes.HIDE
	elif l.mask_mode == 2: l.mask_mode = BaseLayer.MaskModes.SHOW
	if l is GroupLayer: l.blend_mode = BaseLayer.BlendModes.PASS_THROUGH if rng.randf() < .5 else BaseLayer.BlendModes.NORMAL
# --- the reference, which does not use any code of the app
func blank():
	var a = []; a.resize(SZ.x * SZ.y); a.fill(Color(0, 0, 0, 0)); return a
func over(p: Color, c: Color) -> Color:
	# the formula of the blend shader for the normal mode
	if c.a <= 0.001: return p
	var r = Color(lerpf(p.r, c.r, c.a), lerpf(p.g, c.g, c.a), lerpf(p.b, c.b, c.a), p.a * (1 - c.a) + c.a)
	return c.lerp(r, p.a)
func sibs(pr, parent): return pr.layers.filter(func(l): return l.parent == parent)
func pix(fr, l):
	if l is GroupLayer: return comp(fr, l.project, l, blank())
	var c = fr.cels[l.index]; var out = blank(); var im = c.get_image()
	for y in SZ.y: for x in SZ.x:
		var q = Vector2i(x, y) - c.offset
		if Rect2i(Vector2i.ZERO, im.get_size()).has_point(q): out[y * SZ.x + x] = im.get_pixelv(q)
	return out
func ismask(s, i): return s[i].mask_mode != 0 and s[i].visible and i > 0
func involved(s, i):
	if ismask(s, i) or base(s, i) >= 0 or stacked(s, i).any(func(j): return s[j].visible): return true
	for j in s.size(): if base(s, j) == i: return true
	return false
func base(s, i):
	if not s[i].clipping_mask or s[i].mask_mode != 0: return -1
	for j in range(i - 1, -1, -1): if not s[j].clipping_mask and s[j].mask_mode == 0: return j
	return -1
func opa(fr, l): return l.opacity * fr.cels[l.index].opacity
func stacked(s, i): # the masks that lie directly on top of each other above a layer, also the hidden ones
	var r = []
	for j in range(i + 1, s.size()):
		if s[j].mask_mode == 0: break
		r.append(j)
	return r
func factor(fr, s, i):
	var f = []; f.resize(SZ.x * SZ.y); f.fill(1.0)
	for j in stacked(s, i):
		if not s[j].visible: continue
		var m = pix(fr, s[j])
		for k in f.size():
			var a = m[k].a * opa(fr, s[j]); f[k] *= a if s[j].mask_mode == BaseLayer.MaskModes.SHOW else 1 - a
	return f
func fade(old, new, o): # a folder that passes through is faded as a whole
	for k in old.size():
		var a = lerpf(old[k].a, new[k].a, o); var c = (old[k] * (old[k].a * (1 - o)) + new[k] * (new[k].a * o)) / a if a > 0 else Color(0, 0, 0, 0); c.a = a; new[k] = c
	return new
func comp(fr, pr, parent, acc):
	var s = sibs(pr, parent)
	for i in s.size():
		var l = s[i]
		if not l.visible or ismask(s, i): continue
		if l is GroupLayer and l.blend_mode == BaseLayer.BlendModes.PASS_THROUGH and not involved(s, i):
			acc = fade(acc, comp(fr, pr, l, acc.duplicate()), opa(fr, l)); continue
		var img = pix(fr, l); var f = factor(fr, s, i); var o = opa(fr, l); var b = base(s, i)
		var bi; var bf
		if b >= 0:
			if not s[b].visible: continue
			bi = pix(fr, s[b]); bf = factor(fr, s, b); o *= opa(fr, s[b])
		for k in img.size():
			var c = img[k]; c.a *= f[k] * o
			if b >= 0: c.a *= bi[k].a * bf[k]
			acc[k] = over(acc[k], c)
	return acc
func diff(img: Image, r, pre := false):
	var d = 0.0
	for k in r.size():
		var c = img.get_pixel(k % SZ.x, k / SZ.x); if pre and c.a > 0: c = Color(c.r / c.a, c.g / c.a, c.b / c.a, c.a)
		var e = r[k]
		d = maxf(d, maxf(absf(c.a - e.a), maxf(absf(c.r * c.a - e.r * e.a), maxf(absf(c.g * c.a - e.g * e.a), absf(c.b * c.a - e.b * e.a)))))
	return d * 255
func desc(pr):
	var t = ""
	for l in pr.layers: t += "%s%s%s%s%s/%.1f " % ["-".repeat(l.get_hierarchy_depth()), "P" if l.blend_mode == -2 else ("G" if l is GroupLayer else "L"), "" if l.visible else "(hidden)", ["", "show", "hide"][l.mask_mode], "clip" if l.clipping_mask else "", l.opacity]
	return t
func check(n, img, r, pr):
	var d = diff(img, r, n.begins_with("screen"))
	if d > 5: bad[n] = bad.get(n, 0) + 1; if bad[n] <= 4: print("DBG BAD ", n, " ", snappedf(d, .1), " | ", desc(pr))
	elif not bad.has(n): bad[n] = 0
func screen(): await w(3); return Global.canvas.currently_visible_frame.get_texture().get_image()
func export_img(pr):
	var i = Image.create(SZ.x, SZ.y, false, Image.FORMAT_RGBA8); DrawingAlgos.blend_layers(i, pr.frames[0], Vector2i.ZERO, pr); return i
var M = BaseLayer.MaskModes; var view; var preview; var effect
func draw_with(mat): var i = flat(Color(0, 0, 0, 0)); ShaderImageEffect.new().generate_image(i, DrawingAlgos.blend_layers_shader, {"layers": mat.get_shader_parameter("layers"), "metadata": mat.get_shader_parameter("metadata")}, SZ); return i
func others(r, pr): # everything else that shows the blended layers
	view.state = ViewState.from_current(); view._update_layers(); check("view", draw_with(view.material), r, pr)
	var shown = preview.material; preview.frame_index = 0; preview.material = preview.animation_material; preview._draw_layers(); preview.material = shown; check("preview", draw_with(preview.animation_material), r, pr)
	var i = flat(Color(0, 0, 0, 0)); effect.blend_layers(i, pr.frames[0], {"offset": Vector2.ZERO, "wrap_around": false}); check("offset and scale", i, r, pr)
func add(pr): Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); Global.canvas.queue_redraw_all_layers()
func flat(c): var i = Image.create(SZ.x, SZ.y, false, Image.FORMAT_RGBA8); i.fill(c); return i
func box(r, a = 1.0): var i = Image.create(SZ.x, SZ.y, false, Image.FORMAT_RGBA8); i.fill_rect(r, Color(0, 0, 0, a)); return i
func simple(list): # [mask mode, image] from the bottom to the top
	var pr = Project.new([], "s", SZ)
	for e in list: var l = PixelLayer.new(pr, "L"); l.mask_mode = e[0]; l.index = pr.layers.size(); pr.layers.append(l)
	pr.frames.append(pr.new_empty_frame()); pr.order_layers()
	for i in list.size(): pr.frames[0].cels[i].image.copy_from_custom(list[i][1])
	add(pr); return pr
func alphas(img, points): return points.map(func(q): return snappedf(img.get_pixelv(q).a, .01))
func both(n, pr, points, wanted):
	Global.canvas.update_all_layers = true; Global.canvas.queue_redraw(); var a = alphas(await screen(), points); var b = alphas(export_img(pr), points)
	ok("%s: %s %s, not %s" % [n, a, b, wanted], a == b and range(a.size()).all(func(i): return absf(a[i] - wanted[i]) < .02))
func _ready():
	await start(); rng.seed = 4; Global.canvas.currently_visible_frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	preview = get_tree().get_first_node_in_group("CanvasPreviews"); view = ViewRenderer.new(); add_child(view); view.visible = false; effect = preload("res://src/UI/Dialogs/ImageEffects/OffsetScaleImage.tscn").instantiate(); Global.control.add_child(effect); await w(2)
	# The left half, the top half, and points that are in none, the left, the top and both of them
	var left = Rect2i(0, 0, 6, 9); var top = Rect2i(0, 0, 12, 4); var pts = [Vector2i(9, 7), Vector2i(2, 7), Vector2i(9, 1), Vector2i(2, 1)]; var red = flat(Color.RED)
	var pr = await simple([[0, red], [M.HIDE, box(left)], [M.HIDE, box(top)]]); await both("hide, hide", pr, pts, [1, 0, 0, 0])
	var l = pr.layers; l[1].mask_mode = M.SHOW; l[2].mask_mode = M.SHOW; await both("show, show", pr, pts, [0, 0, 0, 1])
	l[2].mask_mode = M.HIDE; await both("show, hide", pr, pts, [0, 1, 0, 0]); l[1].mask_mode = M.HIDE; l[2].mask_mode = M.SHOW; await both("hide, show", pr, pts, [0, 0, 1, 0])
	l[1].opacity = .5; await both("opacity", pr, pts, [0, 0, 1, .5]); l[1].opacity = 1; l[1].visible = false; await both("hidden mask between", pr, pts, [0, 0, 1, 1])
	l[1].visible = true; l[2].visible = false; await both("only the lowest", pr, pts, [1, 0, 1, 0]); l[2].visible = true
	l[0].visible = false; await both("hidden layer", pr, pts, [0, 0, 0, 0]); l[0].visible = true
	pr = await simple([[0, red], [M.HIDE, box(left)], [0, flat(Color.BLUE)], [M.HIDE, box(top)]]); await both("layer between", pr, pts, [1, 1, 1, 0])
	pr.layers[2].visible = false; await both("a hidden layer stops the masks", pr, pts, [1, 0, 1, 0])
	# The order of the cels: the blue layer is moved between the masks, and the masks change places
	pr = await simple([[0, red], [M.HIDE, box(left)], [M.HIDE, box(top)], [0, flat(Color(0, 0, 1, 1))]]); var cels = pr.frames[0].cels
	pr.layers[3].visible = false; cels[1].z_index = 1; pr.order_layers(); await both("other order", pr, pts, [1, 0, 0, 0]); cels[1].z_index = 0
	cels[3].z_index = -1; pr.order_layers(); await both("moved between", pr, pts, [1, 0, 1, 0]); cels[3].z_index = 0; pr.order_layers()
	# A layer that is clipped above hidden masks belongs to the lowest layer
	pr = await simple([[0, box(left)], [M.HIDE, box(top)], [0, flat(Color.BLUE)]]); pr.layers[2].clipping_mask = true; pr.layers[1].visible = false; await both("clipped above a hidden mask", pr, pts, [0, 1, 0, 1])
	pr.layers[1].visible = true; await both("clipped above a mask", pr, pts, [0, 1, 0, 0])
	# Merging parts of the stack keeps the picture
	for part in [[0, 1], [0, 1, 2], [0, 2], [1, 2]]:
		for modes in [[M.HIDE, M.HIDE], [M.SHOW, M.HIDE], [M.SHOW, M.SHOW]]:
			pr = await simple([[0, red], [modes[0], box(left, .6)], [modes[1], box(top)]]); var idx = PackedInt32Array(part); var img = DrawingAlgos.flatten_layers(pr, pr.frames[0], idx, true)
			var r0 = comp(pr.frames[0], pr, null, blank())
			if part == [1, 2]: r0 = blank(); for m in [1, 2]: var mp = pix(pr.frames[0], pr.layers[m]); for k in r0.size(): r0[k] = over(r0[k], mp[k])
			elif part != [0, 1, 2]:
				var old = pr.layers[3 - part[1]].visible; pr.layers[3 - part[1]].visible = false; r0 = comp(pr.frames[0], pr, null, blank()); pr.layers[3 - part[1]].visible = old
			ok("merging %s %s %s" % [part, modes, snappedf(diff(img, r0), .1)], diff(img, r0) < 3)
			if part != [1, 2]: var r1 = comp(pr.frames[0], pr, null, blank()); Global.animation_timeline.flatten_layers(idx); await w(3); ok("picture after merging %s %s" % [part, modes], diff(export_img(pr), r1) < 3)
	# Layer effects change the area of a mask
	pr = await simple([[0, red], [M.HIDE, box(Rect2i(4, 4, 1, 1))], [M.HIDE, box(top)]]); var fx = LayerEffect.new("Outline", load("res://src/Shaders/Effects/OutlineInline.gdshaderinc"), "Procedural", {"color": Color.BLACK, "width": 1.0, "brush": 0}); pr.layers[1].effects.append(fx); pr.layers[1].effects_enabled = true
	await both("effect", pr, [Vector2i(9, 7), Vector2i(4, 4), Vector2i(4, 5), Vector2i(2, 1)], [1, 0, 0, 0])
	# Random files with many masks
	var N = 60
	for t in N:
		pr = Project.new([], "t%s" % t, SZ); gen(pr, null, 0, rng.randi_range(3, 6)); for i in pr.layers.size(): pr.layers[i].index = i
		pr.frames.append(pr.new_empty_frame()); pr.order_layers()
		for x in pr.layers: if x is PixelLayer: pr.frames[0].cels[x.index].image.copy_from_custom(rimg())
		add(pr); var r = comp(pr.frames[0], pr, null, blank()); check("screen", await screen(), r, pr); check("export", export_img(pr), r, pr); others(r, pr)
		check("merge all", DrawingAlgos.flatten_layers(pr, pr.frames[0], PackedInt32Array(range(pr.layers.size())), false), r, pr)
		var l2 = pr.layers[rng.randi() % pr.layers.size()]; l2.visible = not l2.visible; Global.canvas.update_all_layers = true; Global.canvas.queue_redraw(); r = comp(pr.frames[0], pr, null, blank()); check("screen after hiding", await screen(), r, pr)
		var px = pr.layers.filter(func(x): return x is PixelLayer)
		if px.size(): var x = px[rng.randi() % px.size()]; pr.selected_cels.clear(); pr.change_cel(0, x.index); pr.frames[0].cels[x.index].image.copy_from_custom(rimg()); Global.canvas.update_texture(x.index); Global.canvas.queue_redraw(); r = comp(pr.frames[0], pr, null, blank()); check("screen after drawing", await screen(), r, pr)
	# The preview plays another frame than the canvas, with other pictures in the folder, and another order
	pr = Project.new([], "two", SZ); var g = GroupLayer.new(pr, "G"); var la = [PixelLayer.new(pr, "a"), PixelLayer.new(pr, "b"), g, PixelLayer.new(pr, "m"), PixelLayer.new(pr, "n")]
	la[0].parent = g; la[1].parent = g; la[3].mask_mode = M.HIDE; la[4].mask_mode = M.SHOW
	for i in la.size(): la[i].index = i; pr.layers.append(la[i])
	for i in 2: pr.frames.append(pr.new_empty_frame())
	for i in 2: for x in pr.layers: if x is PixelLayer: pr.frames[i].cels[x.index].image.copy_from_custom(rimg())
	pr.order_layers(); add(pr); await w(3); pr.frames[1].cels[0].z_index = 1; var wanted = Image.create(SZ.x, SZ.y, false, Image.FORMAT_RGBA8); DrawingAlgos.blend_layers(wanted, pr.frames[1], Vector2i.ZERO, pr); var order = pr.ordered_layers.duplicate()
	preview.frame_index = 1; preview._draw_layers(); var seen = draw_with(preview.animation_material); var pixels = []; for y in SZ.y: for x in SZ.x: pixels.append(wanted.get_pixel(x, y))
	ok("preview of another frame %s" % snappedf(diff(seen, pixels), .1), diff(seen, pixels) < 3 and pr.ordered_layers == order); preview.frame_index = 0
	for n in bad: ok("%s: %d of %d wrong" % [n, bad[n], N], bad[n] == 0)
	done()
