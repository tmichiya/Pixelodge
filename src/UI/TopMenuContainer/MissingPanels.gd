class_name MissingPanels
## Adds the panels of newer versions to layouts that have been saved by older ones.


static func add_to_layout(layout: DockableLayout) -> void:
	_add_missing_panel(layout, "Magnifier", "Canvas Preview")
	_add_missing_panel(layout, "Assets", "Canvas Preview")
	_add_missing_panel(layout, "Sprite Clips", "Animation Timeline")
	_add_missing_panel(layout, "Sprite Frame", "Canvas Preview")


## Layouts that were saved before a panel existed would show it in their first tab group.
## Put it, hidden, next to [param neighbor] instead.
static func _add_missing_panel(
	layout: DockableLayout, panel_name: String, neighbor: String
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
