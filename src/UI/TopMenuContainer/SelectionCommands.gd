class_name SelectionCommands
extends Node
## Commands of the selection menu that store the shape of the selection, without its content.

enum Options { COPY = 200, PASTE }

## The part of the selection that has pixels.
static var _copied_map: Image
static var _copied_position := Vector2i.ZERO

var _menu: PopupMenu


## Adds the items of the commands to [param menu].
func _init(menu: PopupMenu) -> void:
	_menu = menu
	MenuBuilder.add_item(menu, Options.COPY, "Copy selection", &"copy_selection")
	MenuBuilder.add_item(menu, Options.PASTE, "Paste selection", &"paste_selection")
	menu.add_separator()
	menu.id_pressed.connect(_on_id_pressed)
	menu.about_to_popup.connect(_update_items)
	menu.add_child(self)


## Remembers the shape and the position of the selection. The clipboard does not change.
static func copy_selection(project: Project) -> void:
	Global.canvas.selection.transform_content_confirm()
	if not project.has_selection:
		return
	_copied_map = project.selection_map.get_region(project.selection_map.get_used_rect())
	_copied_position = project.selection_map.get_selection_rect(project).position


## Replaces the selection with the copied one, at the same position.
## If that is outside of the canvas, it is moved to the top left.
static func paste_selection(project: Project) -> void:
	if not is_instance_valid(_copied_map):
		return
	var position := _copied_position
	var canvas_rect := Rect2i(Vector2i.ZERO, project.size)
	if not canvas_rect.intersects(Rect2i(position, _copied_map.get_size())):
		position = Vector2i.ZERO
	select_map(project, _copied_map, position)


## Replaces the selection with [param map], and leaves out what is outside of the canvas.
static func select_map(project: Project, map: Image, position: Vector2i) -> void:
	var image := Image.create_empty(project.size.x, project.size.y, false, map.get_format())
	image.blit_rect(map, Rect2i(Vector2i.ZERO, map.get_size()), position)
	Global.canvas.selection.select_visible_pixels(image)


func _update_items() -> void:
	var has_selection := Global.current_project.has_selection
	_menu.set_item_disabled(_menu.get_item_index(Options.COPY), not has_selection)
	_menu.set_item_disabled(_menu.get_item_index(Options.PASTE), not is_instance_valid(_copied_map))


func _on_id_pressed(id: int) -> void:
	var project := Global.current_project
	match id:
		Options.COPY:
			copy_selection(project)
		Options.PASTE:
			paste_selection(project)
