class_name TimelineHeader
extends Node
## The band with the buttons of all layers, the buttons that add frames, and the numbers of the
## frames. Also hides the frame rate next to the playback buttons if there is no space for it.

var _timeline: Control
## The control that contains the numbers of the frames and the cels.
var _body: Control
## The row of the band inside of [member _body].
var _row: Control
var _layer_tools: Control
var _frame_rate: Control
var _playback_scroll: ScrollContainer
var _add_button: Button
var _copy_button: Button
## Where the buttons are if there is no band, see [method move_frame_buttons].
var _other_buttons: Control
var _buttons: Control


func _init(timeline: Control) -> void:
	_timeline = timeline
	_row = timeline.get_node("%LayerFrameHeaderHSplit").get_parent()
	_body = _row.get_parent()
	_layer_tools = timeline.get_node("%LayerTools")
	_frame_rate = timeline.get_node("%FPSValue")
	_playback_scroll = timeline.get_node("%AnimationToolsScrollContainer")
	_add_button = timeline.get_node("%AddFrame")
	_copy_button = timeline.get_node("%CopyFrame")
	_buttons = _add_button.get_parent()
	_other_buttons = timeline.get_node("%FrameButtons")


func _ready() -> void:
	_body.draw.connect(_draw_band)
	_row.item_rect_changed.connect(_body.queue_redraw)
	_row.visibility_changed.connect(_body.queue_redraw)
	_body.get_parent().item_rect_changed.connect(_body.queue_redraw)
	_timeline.resized.connect(_update_frame_rate)
	for control: Control in [_layer_tools, _playback_scroll.get_child(0), _frame_rate]:
		control.minimum_size_changed.connect(_update_frame_rate, CONNECT_DEFERRED)
	_update_frame_rate()


## The timeline of the keyframes has no band, so the buttons are next to the other ones there.
func move_frame_buttons(is_in_band: bool) -> void:
	var parent := _buttons if is_in_band else _other_buttons
	if _add_button.get_parent() == parent:
		return
	_add_button.reparent(parent, false)
	_copy_button.reparent(parent, false)
	if not is_in_band:
		_other_buttons.move_child(_add_button, 0)
		_other_buttons.move_child(_copy_button, 2)


func _draw_band() -> void:
	if not _row.visible:
		return
	var panel := _body.get_parent() as Control
	var rect := Rect2(-_body.position.x, _row.position.y, panel.size.x, _row.size.y)
	_body.draw_rect(rect, DesignColors.get_color(&"band"))


func _update_frame_rate() -> void:
	var row := _frame_rate.get_parent() as Control
	var tools := _layer_tools.get_parent() as Control
	var space := _timeline.size.x - _layer_tools.get_combined_minimum_size().x
	space -= tools.get_theme_constant(&"separation") + row.get_theme_constant(&"separation")
	var buttons := _playback_scroll.get_child(0) as Control
	var needed := buttons.get_combined_minimum_size().x + _frame_rate.get_combined_minimum_size().x
	_frame_rate.visible = needed <= space
