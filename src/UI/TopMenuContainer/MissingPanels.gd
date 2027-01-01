class_name MissingPanels
## Adds the panels of newer versions to layouts that have been saved by older ones,
## and removes what is left of the ones that do not exist anymore.

## They are in the main toolbar now.
const REMOVED_PANELS: PackedStringArray = ["Global Tool Options"]


static func add_to_layout(layout: DockableLayout) -> void:
	_add_missing_panel(layout, "Magnifier", "Canvas Preview")
	_add_missing_panel(layout, "Assets", "Canvas Preview")
	_add_missing_panel(layout, "Sprite Clips", "Animation Timeline")
	_add_missing_panel(layout, "Sprite Frame", "Canvas Preview")
	_add_missing_panel(layout, "Animation Preview", "Canvas Preview", Vector2i(400, 440))
	_add_missing_panel(layout, "Layer Properties", "Canvas Preview", Vector2i(360, 340))
	for panel_name in REMOVED_PANELS:  # The container removes them from the tabs.
		layout.hidden_tabs.erase(panel_name)
		if layout.windows.has(panel_name):
			layout.save_window_properties(panel_name, {})


## Layouts that were saved before a panel existed would show it in their first tab group.
## Put it, hidden, next to [param neighbor] instead. If [param window_size] is given,
## it has its own window until the user moves it into the main one.
static func _add_missing_panel(
	layout: DockableLayout, panel_name: String, neighbor: String, window_size := Vector2i.ZERO
) -> void:
	var neighbor_panel: DockableLayoutPanel
	var nodes: Array[DockableLayoutNode] = [layout.root]
	while not nodes.is_empty():
		var node: DockableLayoutNode = nodes.pop_back()
		if node is DockableLayoutSplit:
			nodes.append_array([node.first, node.second])
		elif node is DockableLayoutPanel:
			if panel_name in node.names:
				return
			if neighbor in node.names:
				neighbor_panel = node
	if neighbor_panel:
		neighbor_panel.push_name(panel_name)
	layout.hidden_tabs[panel_name] = true
	if window_size != Vector2i.ZERO:
		layout.save_window_properties(panel_name, {"size": window_size})
