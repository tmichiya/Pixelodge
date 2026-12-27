@tool
extends Control
## A thin title above a panel with a single tab, which can be dragged like the tab.

const FONT_SCALE := 0.75
const MARGIN := 2
const INACTIVE_ALPHA := 0.7

var panel: TabContainer

var _text_line := TextLine.new()
var _is_hovered := false


func _init(new_panel: TabContainer) -> void:
	panel = new_panel
	mouse_default_cursor_shape = CURSOR_MOVE
	tooltip_text = "Drag this title to move the panel to its own window"
	_text_line.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_MOUSE_ENTER, NOTIFICATION_MOUSE_EXIT:
			_is_hovered = what == NOTIFICATION_MOUSE_ENTER
			queue_redraw()
		NOTIFICATION_THEME_CHANGED, NOTIFICATION_TRANSLATION_CHANGED:
			queue_redraw()


func _draw() -> void:
	if panel.get_tab_count() == 0:
		return
	_text_line.clear()
	_text_line.add_string(
		tr(panel.get_tab_title(0)), get_theme_font(&"font", &"Label"), _get_font_size()
	)
	_text_line.width = size.x
	var color := get_theme_color(&"font_color", &"Label")
	if not _is_hovered:
		color.a *= INACTIVE_ALPHA
	var text_position := Vector2(0, (size.y - _text_line.get_size().y) / 2)
	_text_line.draw(get_canvas_item(), text_position, color)


func _get_drag_data(_position: Vector2) -> Variant:
	var preview := Label.new()
	preview.text = panel.get_tab_title(0)
	set_drag_preview(preview)
	# The same data as the one of a dragged tab, so that the tab bars accept it.
	return {
		"type": "tab",
		"tab_type": "tab_container_tab",
		"tab_index": 0,
		"from_path": panel.get_tab_bar().get_path()
	}


func get_height() -> float:
	var font := get_theme_font(&"font", &"Label")
	return ceilf(font.get_height(_get_font_size())) + MARGIN


func _get_font_size() -> int:
	return roundi(get_theme_font_size(&"font_size", &"Label") * FONT_SCALE)
