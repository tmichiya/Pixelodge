class_name ZoomMenu
extends PopupMenu
## The menu that changes the zoom level of the view that the mouse is on.

enum Options { ZOOM_IN = 100, ZOOM_OUT, ZOOM_100, FIT_TO_FRAME, EDIT_LEVELS }
enum DefaultOptions { FIT, CURRENT, LEVEL }

const ZOOM_IN_ICON := preload("res://assets/graphics/toolbar/zoom_in.svg")
const ZOOM_OUT_ICON := preload("res://assets/graphics/toolbar/zoom_out.svg")
## The zoom levels that can be chosen directly, unless they are changed.
const LEVELS: PackedInt32Array = [1, 2, 3, 4, 6, 8, 12, 16, 20, 24, 28, 32, 36, 40, 44, 48, 56, 64]
## The denominators of the levels that make the canvas smaller.
const REDUCED_LEVELS: PackedInt32Array = [2, 3, 4, 6, 8]
const MAX_LEVEL := 500
## The id of the item of a level is the level itself added to this.
const FIRST_LEVEL_ID := 3000
const LEVELS_KEY := "zoom_levels"
const DEFAULT_KEY := "default_zoom"

## The zoom of the canvas when a project opens. If it is 0, the canvas fits in the window.
static var default_zoom := 0.0

var levels := LEVELS
var reduced_submenu := PopupMenu.new()
var default_submenu := PopupMenu.new()


func _ready() -> void:
	levels = Global.config_cache.get_value("view_menu", LEVELS_KEY, LEVELS)
	default_zoom = Global.config_cache.get_value("view_menu", DEFAULT_KEY, 0.0)
	for denominator in REDUCED_LEVELS:
		reduced_submenu.add_radio_check_item("1/%s" % denominator, denominator)
	reduced_submenu.id_pressed.connect(func(id: int): _get_camera().zoom = Vector2.ONE / id)
	default_submenu.add_radio_check_item("Fit to window", DefaultOptions.FIT)
	default_submenu.add_radio_check_item("", DefaultOptions.LEVEL)
	default_submenu.add_separator()
	default_submenu.add_item("Set the current zoom as the default", DefaultOptions.CURRENT)
	default_submenu.id_pressed.connect(_on_default_submenu_id_pressed)
	_add_items()
	about_to_popup.connect(_update_items)
	id_pressed.connect(_on_id_pressed)


func _add_items() -> void:
	clear()
	MenuBuilder.add_submenu(self, "Reduced view", reduced_submenu)
	add_separator()
	add_level_items(self)
	add_separator()
	MenuBuilder.add_labeled_item(self, Options.ZOOM_IN, "Zoom in", &"zoom_in", ZOOM_IN_ICON)
	MenuBuilder.add_labeled_item(self, Options.ZOOM_OUT, "Zoom out", &"zoom_out", ZOOM_OUT_ICON)
	MenuBuilder.add_item(self, Options.ZOOM_100, "Switch to the actual size", &"zoom_100")
	MenuBuilder.add_item(self, Options.FIT_TO_FRAME, "Fit to window", &"zoom_fit_to_frame")
	add_separator()
	MenuBuilder.add_item(self, Options.EDIT_LEVELS, "Edit zoom levels...")
	MenuBuilder.add_submenu(self, "Default zoom", default_submenu)


## Adds an item for each zoom level to [param menu].
func add_level_items(menu: PopupMenu) -> void:
	for level in levels:
		var text := "Actual size" if level == 1 else "%sx" % level
		menu.add_radio_check_item(text, FIRST_LEVEL_ID + level)


func set_levels(new_levels: PackedInt32Array) -> void:
	levels = new_levels
	Global.config_cache.set_value("view_menu", LEVELS_KEY, levels)
	_add_items()


## Changes the zoom level of the main canvas to the one of the item with the given [param id].
func set_level(id: int) -> void:
	Global.camera.zoom = Vector2.ONE * (id - FIRST_LEVEL_ID)


## Returns the levels that are written in [param text], in ascending order.
static func parse_levels(text: String) -> PackedInt32Array:
	var result := PackedInt32Array()
	for part in text.replace("、", ",").replace(" ", ",").split(",", false):
		var level := part.to_int()
		if level >= 1 and level <= MAX_LEVEL and level not in result:
			result.append(level)
	result.sort()
	return result


func _update_items() -> void:
	var current_zoom := _get_camera().zoom.x
	for level in levels:
		var index := get_item_index(FIRST_LEVEL_ID + level)
		set_item_checked(index, is_equal_approx(current_zoom, level))
	for i in REDUCED_LEVELS.size():
		var is_current := is_equal_approx(current_zoom, 1.0 / REDUCED_LEVELS[i])
		reduced_submenu.set_item_checked(i, is_current)
	var level_index := default_submenu.get_item_index(DefaultOptions.LEVEL)
	default_submenu.set_item_checked(0, is_zero_approx(default_zoom))
	default_submenu.set_item_checked(level_index, default_zoom > 0.0)
	default_submenu.set_item_disabled(level_index, is_zero_approx(default_zoom))
	default_submenu.set_item_text(
		level_index, "%s%%" % _get_percentage(default_zoom) if default_zoom > 0.0 else "-"
	)


func _get_camera() -> CanvasCamera:
	return Global.top_menu_container.get_hovered_camera()


func _on_default_submenu_id_pressed(id: int) -> void:
	if id == DefaultOptions.LEVEL:
		return
	default_zoom = 0.0 if id == DefaultOptions.FIT else Global.camera.zoom.x
	Global.config_cache.set_value("view_menu", DEFAULT_KEY, default_zoom)


func _on_id_pressed(id: int) -> void:
	var camera := _get_camera()
	var view_center: Vector2 = camera.viewport_container.size / 2.0
	match id:
		Options.ZOOM_IN:
			camera.zoom_camera(1, view_center)
		Options.ZOOM_OUT:
			camera.zoom_camera(-1, view_center)
		Options.ZOOM_100:
			camera.zoom_100()
		Options.FIT_TO_FRAME:
			camera.fit_to_frame(Global.current_project.size)
		Options.EDIT_LEVELS:
			_edit_levels()
		_:
			camera.zoom = Vector2.ONE * (id - FIRST_LEVEL_ID)


func _edit_levels() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Edit zoom levels"
	var vbox := VBoxContainer.new()
	var label := Label.new()
	label.text = "Magnifications of the menu, separated by commas:"
	vbox.add_child(label)
	var edit := LineEdit.new()
	edit.custom_minimum_size.x = 480
	edit.text = _levels_to_text(levels)
	edit.text_changed.connect(
		func(text: String): dialog.get_ok_button().disabled = parse_levels(text).is_empty()
	)
	vbox.add_child(edit)
	dialog.add_child(vbox)
	dialog.register_text_enter(edit)
	dialog.add_button("Reset to default", true).pressed.connect(
		func():
			edit.text = _levels_to_text(LEVELS)
			dialog.get_ok_button().disabled = false
	)
	dialog.confirmed.connect(func(): set_levels(parse_levels(edit.text)))
	dialog.visibility_changed.connect(
		func():
			Global.dialog_open(dialog.visible)
			if not dialog.visible:
				dialog.queue_free()
	)
	Global.control.add_child(dialog)
	dialog.popup_centered()


static func _levels_to_text(some_levels: PackedInt32Array) -> String:
	return ", ".join(Array(some_levels).map(str))


static func _get_percentage(a_zoom: float) -> String:
	return String.num(a_zoom * 100.0, 1).trim_suffix(".0")
