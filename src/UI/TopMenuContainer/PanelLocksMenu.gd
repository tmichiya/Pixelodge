class_name PanelLocksMenu
extends PopupMenu
## Locks and unlocks all of the panels at once.

enum { LOCK_WINDOWS, UNLOCK_WINDOWS, LOCK_SIZES, UNLOCK_SIZES }

var _container: DockableContainer
var _panels: Array[Node]


func _init(container: DockableContainer, panels: Array[Node]) -> void:
	_container = container
	_panels = panels
	add_item("Turn on the window lock of all windows", LOCK_WINDOWS)
	add_item("Turn off the window lock of all windows", UNLOCK_WINDOWS)
	add_separator()
	add_item("Turn on the size lock of all windows", LOCK_SIZES)
	add_item("Turn off the size lock of all windows", UNLOCK_SIZES)
	id_pressed.connect(_on_id_pressed)
	about_to_popup.connect(update_items)


## Disables the items that would not change anything.
func update_items() -> void:
	var panels := _get_panels()
	var sizable := panels.filter(_can_lock_size)
	_set_disabled(LOCK_WINDOWS, panels.all(_container.is_window_locked))
	_set_disabled(UNLOCK_WINDOWS, not panels.any(_container.is_window_locked))
	_set_disabled(LOCK_SIZES, sizable.all(_container.is_size_locked))
	_set_disabled(UNLOCK_SIZES, not panels.any(_container.is_size_locked))


func _set_disabled(id: int, is_disabled: bool) -> void:
	set_item_disabled(get_item_index(id), is_disabled)


func _get_panels() -> Array[Node]:
	return _panels.filter(is_instance_valid)


## Panels that are hidden do not have a size that they could keep.
func _can_lock_size(panel: Control) -> bool:
	return not _container.is_control_hidden(panel) and _container.can_lock_size(panel)


func _on_id_pressed(id: int) -> void:
	var panels := _get_panels()
	match id:
		LOCK_WINDOWS, UNLOCK_WINDOWS:
			_container.set_window_locked(panels, id == LOCK_WINDOWS)
		LOCK_SIZES:
			_container.set_size_locked(panels.filter(_can_lock_size), true)
		UNLOCK_SIZES:
			_container.set_size_locked(panels, false)
