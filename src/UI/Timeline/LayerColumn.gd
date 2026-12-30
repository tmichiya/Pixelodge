class_name LayerColumn
extends Node
## The width of the column with the layers in the timeline, and whether their names are shown.
##
## The names are hidden with a button, or by making the column so narrow that nothing is left of
## them. The column has its smallest width then, with the buttons and the icon of each layer.

signal names_toggled

## The width of the buttons of a layer and of the icon of its type.
const SMALLEST_WIDTH := 112
const DEFAULT_WIDTH := 252
## The names are only shown if there is at least this much space for them.
const SMALLEST_NAME_WIDTH := 12
const SECTION := "timeline"
## Older versions saved the position of the divider, but the column could not be smaller than
## [constant DEFAULT_WIDTH].
const OLD_KEY := "layer_size"

var shows_names := true
## The width that the column gets back when the names are shown with the button.
var restored_width := DEFAULT_WIDTH

var _timeline: Control
## The containers of the numbers of the frames and of the cels. Their dividers move together.
var _splits: Array[SplitContainer] = []
var _button: Button
var _drag_start_width := 0


func _init(timeline: Control) -> void:
	_timeline = timeline
	_splits = [timeline.get_node("%LayerFrameHeaderHSplit"), timeline.get_node("%LayerFrameHSplit")]
	_button = timeline.get_node("%LayerNamesButton")


func _ready() -> void:
	for node in ["%LayerContainer", "%LayerHeaderContainer"]:
		(_timeline.get_node(node) as Control).custom_minimum_size.x = SMALLEST_WIDTH
	var config := Global.config_cache
	var old_width := maxi(config.get_value(SECTION, OLD_KEY, 0), DEFAULT_WIDTH)
	set_width(config.get_value(SECTION, "layer_width", old_width))
	restored_width = config.get_value(SECTION, "restored_layer_width", get_width())
	_set_names_shown(config.get_value(SECTION, "shows_layer_names", true))
	_button.pressed.connect(toggle_names)
	for split in _splits:
		split.drag_started.connect(_on_drag_started)
		split.dragged.connect(_on_dragged)
		split.drag_ended.connect(_on_drag_ended)


func get_width() -> int:
	return maxi(_splits[0].split_offset, SMALLEST_WIDTH)


func set_width(width: int) -> void:
	for split in _splits:
		split.split_offset = maxi(width, SMALLEST_WIDTH)


func toggle_names() -> void:
	if shows_names:
		restored_width = get_width()
		set_width(SMALLEST_WIDTH)
	else:
		set_width(maxi(restored_width, SMALLEST_WIDTH + SMALLEST_NAME_WIDTH))
	_set_names_shown(not shows_names)
	_save()


func _set_names_shown(value: bool) -> void:
	var file_name := "layer_names_visible.svg" if value else "layer_names_hidden.svg"
	Global.change_button_texturerect(_button.get_child(0), file_name)
	if shows_names != value:
		shows_names = value
		names_toggled.emit()


func _on_drag_started() -> void:
	_drag_start_width = get_width() if shows_names else 0


func _on_dragged(offset: int) -> void:
	set_width(offset)
	var has_space := offset >= SMALLEST_WIDTH + SMALLEST_NAME_WIDTH
	if has_space == shows_names:
		return
	if not has_space and _drag_start_width > 0:
		restored_width = _drag_start_width
	_set_names_shown(has_space)


func _on_drag_ended() -> void:
	if not shows_names:
		set_width(SMALLEST_WIDTH)
	_save()
	_timeline.update_minimum_size.call_deferred()


func _save() -> void:
	Global.config_cache.set_value(SECTION, "layer_width", get_width())
	Global.config_cache.set_value(SECTION, "restored_layer_width", restored_width)
	Global.config_cache.set_value(SECTION, "shows_layer_names", shows_names)
