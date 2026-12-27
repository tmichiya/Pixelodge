class_name DockedToolbars
extends RefCounted
## Makes the toolbars panels of the [DockableContainer], so that they can be moved like the others.

const CANVAS_PANEL := "Main Canvas"
const BottomArea := preload("res://addons/dockable_container/bottom_area.gd")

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


func _find_canvas_column(layout: DockableLayout) -> DockableLayoutNode:
	var area := BottomArea.new(null, _canvas_panels)
	area.update_column(
		layout.root,
		func(node: DockableLayoutNode) -> bool:
			for node_name in node.get_names():
				if not layout.is_tab_hidden(node_name):
					return true
			return false
	)
	return area.column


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
