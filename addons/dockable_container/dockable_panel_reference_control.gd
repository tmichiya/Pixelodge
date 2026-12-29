@tool
class_name DockableReferenceControl
extends Container
## Control that mimics its own visibility and rect into another Control.
## Nodes in the group [constant PADDED_GROUP] get a margin, which is smaller in narrow panels.

const PADDED_GROUP := &"PaddedPanels"
const TINY_MARGIN := 4
const NARROW_MARGIN := 8
const WIDE_MARGIN := 16
const TINY_WIDTH := 140.0
const NARROW_WIDTH := 220.0
const WIDE_WIDTH := 320.0

var reference_to: Control:
	get:
		return _reference_to
	set(control):
		if _reference_to != control:
			if is_instance_valid(_reference_to):
				_reference_to.renamed.disconnect(_on_reference_to_renamed)
				_reference_to.minimum_size_changed.disconnect(update_minimum_size)
			_reference_to = control

			minimum_size_changed.emit()
			if not is_instance_valid(_reference_to):
				return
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
		_reference_to.visible = visible
	elif what == NOTIFICATION_TRANSFORM_CHANGED and _reference_to:
		_reposition_reference()


func _get_minimum_size() -> Vector2:
	if not _reference_to:
		return Vector2.ZERO
	# The panel already has the smallest margin, see [constant PanelOutline.MARGIN].
	return _reference_to.get_combined_minimum_size()


## Returns the area of the control that is shown, relative to this container.
func get_content_rect() -> Rect2:
	if not _reference_to:
		return Rect2(Vector2.ZERO, size)
	var rect := get_padded_rect(_reference_to, size + Vector2(PanelOutline.MARGIN * 2, 0))
	rect.position.x -= PanelOutline.MARGIN
	if not _reference_to.is_in_group(PADDED_GROUP):
		return Rect2(Vector2.ZERO, size)
	return rect


## Returns the area that [param control] uses in a panel with the size [param panel_size].
static func get_padded_rect(control: Control, panel_size: Vector2) -> Rect2:
	var rect := Rect2(Vector2.ZERO, panel_size)
	if not control.is_in_group(PADDED_GROUP):
		return rect
	var minimum_size := control.get_combined_minimum_size()
	minimum_size.x = maxf(minimum_size.x, _get_scrolled_width(control, panel_size.y))
	var weight := clampf(inverse_lerp(NARROW_WIDTH, WIDE_WIDTH, panel_size.x), 0.0, 1.0)
	var margin := roundf(lerpf(NARROW_MARGIN, WIDE_MARGIN, weight))
	if panel_size.x < TINY_WIDTH:
		margin = TINY_MARGIN
	margin = clampf(floorf((panel_size.x - minimum_size.x) / 2), TINY_MARGIN, margin)
	var top := clampf(panel_size.y - minimum_size.y, 0.0, NARROW_MARGIN)
	return rect.grow_individual(-margin, -top, -margin, 0)


func _reposition_reference() -> void:
	var rect := get_content_rect()
	_reference_to.global_position = global_position + rect.position
	_reference_to.set_deferred("size", rect.size)


## Returns the width that a panel needs to show everything without a horizontal scroll bar,
## which is not a part of the minimum size of a [ScrollContainer].
static func _get_scrolled_width(control: Control, height: float) -> float:
	var extra := 0.0
	var scroll := control as ScrollContainer
	if not scroll and control.get_child_count() > 0:
		scroll = control.get_child(0) as ScrollContainer
		if scroll and control is PanelContainer:
			extra = control.get_theme_stylebox(&"panel").get_minimum_size().x
	if not scroll or scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
		return 0.0
	var content_size := Vector2.ZERO
	for child in scroll.get_children():
		if child is Control and child.visible:
			content_size = content_size.max(child.get_combined_minimum_size())
	if content_size.y > height:
		extra += scroll.get_v_scroll_bar().get_combined_minimum_size().x
	return content_size.x + extra


func _on_reference_to_renamed() -> void:
	name = _reference_to.name
