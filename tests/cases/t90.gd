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
func _ready():
	await start(); rng.seed = 7
	Global.canvas.currently_visible_frame.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var N = 40
	for t in N:
		var pr = Project.new([], "t%s" % t, SZ); gen(pr, null, 0, rng.randi_range(2, 5))
		for i in pr.layers.size(): pr.layers[i].index = i
		pr.frames.append(pr.new_empty_frame()); pr.order_layers()
		for l in pr.layers:
			if l is PixelLayer: pr.frames[0].cels[l.index].image.copy_from_custom(rimg())
		Global.projects.append(pr); pr.change_project(); Global.tabs.current_tab = Global.projects.find(pr); Global.canvas.queue_redraw_all_layers(); await w(3)
		var r = comp(pr.frames[0], pr, null, blank()); ok("shown %s" % t, Global.current_project == pr)
		check("screen", await screen(), r, pr); check("export", export_img(pr), r, pr)
		# drawing into a layer, and changing the settings of another one
		var px = pr.layers.filter(func(l): return l is PixelLayer)
		if px.size():
			var l = px[rng.randi() % px.size()]; pr.selected_cels.clear(); pr.change_cel(0, l.index); var c = pr.frames[0].cels[l.index]; c.image.copy_from_custom(rimg()); Global.canvas.update_texture(l.index); Global.canvas.queue_redraw()
			r = comp(pr.frames[0], pr, null, blank()); check("screen after drawing", await screen(), r, pr); check("export after drawing", export_img(pr), r, pr)
		var l2 = pr.layers[rng.randi() % pr.layers.size()]; l2.visible = not l2.visible; Global.canvas.update_all_layers = true; Global.canvas.queue_redraw()
		r = comp(pr.frames[0], pr, null, blank()); check("screen after hiding", await screen(), r, pr)
		var q = Edge3Parser.new().read(Edge3Writer.new().write(pr.file), "x"); var qp = q.file.assets[0] if q.file.assets.size() else q
		var same = qp.layers.size() == pr.layers.size()
		if same:
			for i in pr.layers.size(): same = same and qp.layers[i].mask_mode == pr.layers[i].mask_mode and qp.layers[i].clipping_mask == pr.layers[i].clipping_mask and qp.layers[i].visible == pr.layers[i].visible and is_equal_approx(qp.layers[i].opacity, pr.layers[i].opacity)
		if not same: bad["edg3 settings"] = bad.get("edg3 settings", 0) + 1
		check("edg3", export_img(qp), comp(qp.frames[0], qp, null, blank()), qp)
		if not pr.layers.any(func(l): return l.blend_mode == -2 and l.opacity < 1): check("edg3 = original", export_img(qp), r, pr)
		var pth = OS.get_user_data_dir() + "/zz90.pxo"; OpenSave.save_pxo_file(pth, false, pr); var np = Global.projects.size(); OpenSave.open_pxo_file(pth); await w(4)
		var o = Global.current_project; check("pxo", export_img(o), r, pr); DirAccess.remove_absolute(pth)
		Global.tabs.current_tab = Global.projects.find(pr); await w(2)
		var ds = desc(pr); var all = PackedInt32Array(range(pr.layers.size())); Global.animation_timeline.flatten_layers(all, true); await w(3)
		if diff(export_img(pr), r) > 5: print("DBG from ", ds, " size ", all.size(), " cur ", pr.current_layer)
		check("flatten visible", export_img(pr), r, pr); await undo(); check("flatten undone", export_img(pr), r, pr)
	for n in bad: ok("%s: %d of %d wrong" % [n, bad[n], N], bad[n] == 0)
	done()
