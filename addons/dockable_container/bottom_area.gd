extends RefCounted
## A control below a column of panels, which is as wide as the column.

var control: Control
## The part of the layout that is above the control.
var column: DockableLayoutNode
var content_minimum_size := Vector2.ZERO

var _main_names: PackedStringArray


func _init(new_control: Control, main_names: PackedStringArray) -> void:
	control = new_control
	_main_names = main_names


## Finds the largest part of the layout around the main panel that has no other panels
## on its left and right side.
func update_column(root: DockableLayoutNode, has_visible_panels: Callable) -> void:
	column = _find_leaf(root)
	if not column:
		column = root
	while column != root and column.parent:
		var parent := column.parent
		var sibling := parent.second if parent.first == column else parent.first
		if (
			parent.is_horizontal()
			and has_visible_panels.call(column)
			and has_visible_panels.call(sibling)
			and not _has_only_main_names(sibling)
		):
			break
		column = parent


func get_layout_minimum_size() -> Vector2:
	var minimum_size := _get_control_minimum_size()
	return Vector2(
		maxf(content_minimum_size.x, minimum_size.x), content_minimum_size.y + minimum_size.y
	)


## Returns the part of the [param rect] of the column that the control needs.
func get_control_rect(rect: Rect2) -> Rect2:
	var height := minf(_get_control_minimum_size().y, rect.size.y)
	return Rect2(rect.position.x, rect.end.y - height, rect.size.x, height)


func _get_control_minimum_size() -> Vector2:
	return control.get_combined_minimum_size() if control.visible else Vector2.ZERO


func _find_leaf(node: DockableLayoutNode) -> DockableLayoutNode:
	if node is DockableLayoutPanel:
		return node if _main_names[0] in node.names else null
	if node is DockableLayoutSplit:
		var leaf := _find_leaf(node.first)
		return leaf if leaf else _find_leaf(node.second)
	return null


func _has_only_main_names(node: DockableLayoutNode) -> bool:
	for node_name in node.get_names():
		if node_name not in _main_names:
			return false
	return true
