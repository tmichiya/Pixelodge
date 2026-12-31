class_name DockedToolbars
extends RefCounted
## Makes the toolbars panels of the [DockableContainer], so that they can be moved like the others.

const CANVAS_PANEL := "Main Canvas"

## The toolbars by the names of the old settings that stored if they are shown.
var toolbars: Dictionary[String, Control] = {}

var _container: DockableContainer
var _canvas_panels: PackedStringArray
var _hidden_in_zen_mode: Array[Control] = []


func _init(
	container: DockableContainer,
	main_toolbar: Control,
	canvas_toolbars: Dictionary[String, Control]
) -> void:
	_container = container
	toolbars["show_main"] = main_toolbar
	toolbars.merge(canvas_toolbars)


## Adds the toolbars to the container. [param canvas_panels] are the panels that can be beside
## the canvas without being the end of the column that the toolbars are placed in.
func setup(canvas_panels: PackedStringArray) -> void:
	_canvas_panels = canvas_panels
	for toolbar: Control in toolbars.values():
		_container.toolbar_names.append(toolbar.name)
		_container.add_child(toolbar)


## Layouts that have been saved before the toolbars were panels do not contain them.
## The first toolbar is placed above everything else, and the others are below the canvas.
func add_to_layout(layout: DockableLayout) -> void:
	var names := layout.get_names()
	var is_first := true
	for key in toolbars:
		var toolbar := toolbars[key]
		if toolbar.name not in names:
			var leaf: DockableLayoutPanel
			if is_first:
				leaf = layout.split_with_leaf(layout.root, DockableLayout.MARGIN_TOP, 0.0)
			else:
				leaf = layout.split_with_leaf(
					_find_canvas_column(layout), DockableLayout.MARGIN_BOTTOM, 1.0
				)
			leaf.push_name(toolbar.name)
			if not Global.config_cache.get_value("toolbars", key, true):
				layout.hidden_tabs[String(toolbar.name)] = true
		is_first = false


## Returns the largest part of the layout around the canvas that has no other panels on its
## left and right side.
func _find_canvas_column(layout: DockableLayout) -> DockableLayoutNode:
	var column := _find_canvas_leaf(layout.root)
	if not column:
		return layout.root
	while column != layout.root and column.parent:
		var parent := column.parent
		var sibling := parent.second if parent.first == column else parent.first
		if (
			parent.is_horizontal()
			and _has_visible_panels(layout, column)
			and _has_visible_panels(layout, sibling)
			and not _has_only_canvas_panels(sibling)
		):
			break
		column = parent
	return column


func _find_canvas_leaf(node: DockableLayoutNode) -> DockableLayoutNode:
	if node is DockableLayoutPanel:
		return node if CANVAS_PANEL in node.names else null
	if node is DockableLayoutSplit:
		var leaf := _find_canvas_leaf(node.first)
		return leaf if leaf else _find_canvas_leaf(node.second)
	return null


func _has_visible_panels(layout: DockableLayout, node: DockableLayoutNode) -> bool:
	return Array(node.get_names()).any(func(n: String): return not layout.is_tab_hidden(n))


func _has_only_canvas_panels(node: DockableLayoutNode) -> bool:
	return Array(node.get_names()).all(func(n: String): return n in _canvas_panels)


func is_shown(toolbar: Control) -> bool:
	return toolbar in _hidden_in_zen_mode or not _container.is_control_hidden(toolbar)


func toggle(toolbar: Control) -> void:
	if toolbar in _hidden_in_zen_mode:
		return
	if is_shown(toolbar):
		_container.set_control_hidden(toolbar, true)
	else:
		_container.show_in_window(toolbar)


func set_zen_mode(is_enabled: bool) -> void:
	if is_enabled:
		for toolbar: Control in toolbars.values():
			if is_shown(toolbar) and toolbar not in _hidden_in_zen_mode:
				_hidden_in_zen_mode.append(toolbar)
				_container.set_control_hidden(toolbar, true)
	else:
		for toolbar in _hidden_in_zen_mode:
			_container.set_control_hidden(toolbar, false)
		_hidden_in_zen_mode.clear()
