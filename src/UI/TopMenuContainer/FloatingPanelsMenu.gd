class_name FloatingPanelsMenu
extends PopupMenu
## Moves the panels to their own windows, and back to the main one.

const DOCK_ALL_ID := 1000

var _container: DockableContainer
var _panels: Array[Node]


func _init(container: DockableContainer, panels: Array[Node]) -> void:
	_container = container
	_panels = panels
	hide_on_checkable_item_selection = false
	id_pressed.connect(_on_id_pressed)
	about_to_popup.connect(update_items)
	container.floating_changed.connect(update_items)
	container.locks_changed.connect(update_items)


func _ready() -> void:
	update_items()


func update_items() -> void:
	clear()
	var has_windows := false
	for i in _panels.size():
		var panel := _panels[i] as Control
		if not is_instance_valid(panel):
			continue
		var is_floating := _container.get_floating_window(panel) != null
		var is_locked := _container.is_window_locked(panel)
		has_windows = has_windows or (is_floating and not is_locked)
		add_check_item(panel.name, i)
		set_item_checked(-1, is_floating)
		set_item_disabled(-1, is_locked)
	add_separator()
	add_item("Move all panels back", DOCK_ALL_ID)
	set_item_disabled(-1, not has_windows)


func _on_id_pressed(id: int) -> void:
	if id == DOCK_ALL_ID:
		for panel in _panels:
			if is_instance_valid(panel) and not _container.is_window_locked(panel):
				_container.make_docked(panel)
	elif _container.get_floating_window(_panels[id]):
		_container.make_docked(_panels[id])
	else:
		_container.make_floating(_panels[id])
