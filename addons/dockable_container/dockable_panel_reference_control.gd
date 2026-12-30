@tool
class_name DockableReferenceControl
extends Container
## Control that mimics its own visibility and rect into another Control.
## Nodes in the group [constant PADDED_GROUP] get a small margin above them. The panels already have
## the margin at the sides, see [constant PanelOutline.MARGIN].

const PADDED_GROUP := &"PaddedPanels"
const TOP_MARGIN := 2
## The metadata of a control with the instance ID of the container that shows it.
const OWNER_META := &"dockable_reference"

var reference_to: Control:
	get:
		return _reference_to
	set(control):
		if _reference_to != control or (_reference_to and not _is_owner()):
			if is_instance_valid(_reference_to):
				_reference_to.renamed.disconnect(_on_reference_to_renamed)
				_reference_to.minimum_size_changed.disconnect(update_minimum_size)
			_reference_to = control

			minimum_size_changed.emit()
			if not is_instance_valid(_reference_to):
				return
			_reference_to.set_meta(OWNER_META, get_instance_id())
			_reference_to.renamed.connect(_on_reference_to_renamed)
			_reference_to.minimum_size_changed.connect(update_minimum_size)
			_reference_to.visible = visible
			_reposition_reference()

var _reference_to: Control = null


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_notify_transform(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and _reference_to:
		update_minimum_size()
		if _is_owner():
			_reference_to.visible = visible
	elif what == NOTIFICATION_TRANSFORM_CHANGED and _reference_to and _is_owner():
		_reposition_reference()


## While the panels are updated, another container can already show the control. This one would
## show it above the other tabs otherwise.
func _is_owner() -> bool:
	return _reference_to.get_meta(OWNER_META, 0) == get_instance_id()


func _get_minimum_size() -> Vector2:
	if not _reference_to:
		return Vector2.ZERO
	return _reference_to.get_combined_minimum_size()


## Returns the area of the control that is shown, relative to this container.
func get_content_rect() -> Rect2:
	if not _reference_to:
		return Rect2(Vector2.ZERO, size)
	return get_padded_rect(_reference_to, size)


## Returns the area that [param control] uses in a panel with the size [param panel_size].
## Low panels have no margin, so that nothing is cut off.
static func get_padded_rect(control: Control, panel_size: Vector2, side_margin := 0.0) -> Rect2:
	var rect := Rect2(Vector2.ZERO, panel_size)
	if not control.is_in_group(PADDED_GROUP):
		return rect
	var minimum_height := control.get_combined_minimum_size().y
	var top := clampf(panel_size.y - minimum_height, 0.0, TOP_MARGIN)
	return rect.grow_individual(-side_margin, -top, -side_margin, 0)


func _reposition_reference() -> void:
	var rect := get_content_rect()
	_reference_to.global_position = global_position + rect.position
	_reference_to.set_deferred("size", rect.size)


func _on_reference_to_renamed() -> void:
	name = _reference_to.name
