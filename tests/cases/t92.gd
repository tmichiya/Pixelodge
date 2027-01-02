const SZ := Vector2i(12, 9)
var rng = RandomNumberGenerator.new()
var bad := {}
func rimg():
	var i = Image.create(SZ.x, SZ.y, false, Image.FORMAT_RGBA8)
	for y in SZ.y: for x in SZ.x: i.set_pixel(x, y, Color8(rng.randi() % 256, rng.randi() % 256, rng.randi() % 256, [0, 0, 128, 255, 255][rng.randi() % 5]))
	return i
func gen(pr, parent, depth, n):
	for k in n:
		var g = depth < 2 and rng.randf() < .4
		if g:
			var grp = GroupLayer.new(pr, "G"); gen(pr, grp, depth + 1, rng.randi_range(0, 3)); setup(grp, parent); pr.layers.append(grp)
		else:
			var l = PixelLayer.new(pr, "L"); setup(l, parent); pr.layers.append(l)
func setup(l, parent):
	l.parent = parent; l.visible = rng.randf() > .15; l.opacity = [1.0, 1.0, 1.0, .5, .3][rng.randi() % 5]
	var m = rng.randi() % 6; l.clipping_mask = m in [1, 4]; l.mask_mode = m if m in [2, 3] else 0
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
# flattening parts of a file with folders: the result has to look like the parts on their own
func _ready():
	await start(); rng.seed = 21
	Global.canvas.currently_visible_frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var M = BaseLayer.MaskModes; var NORMAL = BaseLayer.BlendModes.NORMAL; var PT = BaseLayer.BlendModes.PASS_THROUGH
	# every mask, with the folder above and below, pass through and normal, drawn and flattened
	for mode in ["clip", "show", "hide"]: for above in [true, false]: for bm in [NORMAL, PT]: for nested in [false, true]: for op in [1.0, .5]:
		var pr = Project.new([], "f", SZ); var outer = null; if nested: outer = GroupLayer.new(pr, "O")
		var g = GroupLayer.new(pr, "G"); g.blend_mode = bm; g.opacity = op; var l = PixelLayer.new(pr, "L"); var a = PixelLayer.new(pr, "a"); var b = PixelLayer.new(pr, "b"); a.parent = g; b.parent = g
		for x in ([l, a, b, g] if above else [a, b, g, l]): pr.layers.append(x)
		g.parent = outer; l.parent = outer
		if nested: pr.layers.append(outer)
		var top = g if above else l; top.clipping_mask = mode == "clip"; top.mask_mode = {"clip": M.NONE, "show": M.SHOW, "hide": M.HIDE}[mode]
		for i in pr.layers.size(): pr.layers[i].index = i
		pr.frames.append(pr.new_empty_frame()); pr.order_layers()
		for x in [l, a, b]: pr.frames[0].cels[x.index].image.copy_from_custom(rimg())
		Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); Global.canvas.queue_redraw_all_layers()
		var r = comp(pr.frames[0], pr, null, blank()); check("screen", await screen(), r, pr); check("export", export_img(pr), r, pr)
		check("merge", DrawingAlgos.flatten_layers(pr, pr.frames[0], PackedInt32Array(range(pr.layers.size())), true), r, pr)
		# the folder on its own: masks without their layer are drawn as they are
		var keep = [top.clipping_mask, top.mask_mode]; var idx = PackedInt32Array([a.index, b.index, g.index]); var res = DrawingAlgos.flatten_layers(pr, pr.frames[0], idx, true)
		var alone = comp(pr.frames[0], pr, g, blank()); if bm == NORMAL or pr.layers.any(func(z): return z.clipping_mask or z.mask_mode): for k in alone.size(): alone[k].a *= op
		check("folder alone", res, alone, pr)
		# a hidden mask has no effect, and a hidden base hides what is clipped to it
		var other = l if above else g
		top.visible = mode == "clip"; other.visible = mode != "clip"; Global.canvas.update_all_layers = true; Global.canvas.queue_redraw(); r = comp(pr.frames[0], pr, null, blank()); check("screen hidden", await screen(), r, pr); check("hidden, export", export_img(pr), r, pr)
		ok("visibility", true); var before = pr.layers.map(func(z): return z.visible); DrawingAlgos.flatten_layers(pr, pr.frames[0], PackedInt32Array(range(pr.layers.size())), true); if before != pr.layers.map(func(z): return z.visible): ok("visibility restored", false)
	for n in bad: ok("%s: %d wrong" % [n, bad[n]], bad[n] == 0)
	done()
