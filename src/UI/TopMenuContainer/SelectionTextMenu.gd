class_name SelectionTextMenu
extends PopupMenu
## Copies the position and the size of the selection as text.

enum Format { SIZE, EDGES, JSON_OBJECT }


func _init() -> void:
	add_item("x, y, width, height", Format.SIZE)
	add_item("left, top, right, bottom", Format.EDGES)
	add_item("JSON", Format.JSON_OBJECT)
	id_pressed.connect(_on_id_pressed)
	about_to_popup.connect(_update_items)


## The right and the bottom are the last pixels that are inside of [param rect].
static func get_text(rect: Rect2i, format: Format) -> String:
	var position := rect.position
	var size := rect.size
	match format:
		Format.EDGES:
			return "%s, %s, %s, %s" % [position.x, position.y, rect.end.x - 1, rect.end.y - 1]
		Format.JSON_OBJECT:
			return (
				'{ "x": %s, "y": %s, "w": %s, "h": %s }' % [position.x, position.y, size.x, size.y]
			)
	return "%s, %s, %s, %s" % [position.x, position.y, size.x, size.y]


func _update_items() -> void:
	for i in item_count:
		set_item_disabled(i, not Global.current_project.has_selection)


func _on_id_pressed(id: int) -> void:
	Global.canvas.selection.transform_content_confirm()
	var project := Global.current_project
	if not project.has_selection:
		return
	var text := get_text(project.selection_map.get_selection_rect(project), id as Format)
	DisplayServer.clipboard_set(text)
	Global.notification_label(tr("Copied: %s") % text)
