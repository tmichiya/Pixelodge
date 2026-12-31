# nodes that a scene adds inside an instance are lost in the exported app if the scene has no "editable path" for the instance
func scenes(folder):
	var found = []
	for f in DirAccess.get_files_at(folder): if f.ends_with(".tscn"): found.append(folder.path_join(f))
	for d in DirAccess.get_directories_at(folder): found.append_array(scenes(folder.path_join(d)))
	return found
func lost(text):
	var node = RegEx.create_from_string("(?m)^\\[node name=\"([^\"]*)\"[^\\n]*? parent=\"([^\"]*)\"([^\\n]*)\\]$"); var instances = []; var result = []
	for m in node.search_all(text):
		var parent = m.get_string(2)
		for i in instances: if parent.begins_with(i + "/") and not text.contains("[editable path=\"%s\"]" % i): result.append(parent + "/" + m.get_string(1))
		if m.get_string(3).contains("instance="): instances.append(m.get_string(1) if parent == "." else parent + "/" + m.get_string(1))
	return result
func _ready():
	await start(); var all = scenes("res://src") + scenes("res://addons"); ok("scenes", all.size() > 100)
	ok("finds a lost node", lost("[node name=\"A\" parent=\".\" instance=1]\n[node name=\"C\" type=\"Node\" parent=\"A/B\" index=\"0\"]\n") == ["A/B/C"])
	for s in all: var l = lost(FileAccess.get_file_as_string(s)); ok("no lost nodes in %s %s" % [s.get_file(), l], l.is_empty())
	var panel = get_tree().root.find_child("DynamicsPanel", true, false); ok("previews of the thresholds", panel.pressure_preview is ProgressBar and panel.velocity_preview is ProgressBar)
	done()
