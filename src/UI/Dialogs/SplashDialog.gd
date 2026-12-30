extends Window
## The window that opens when the app starts, with the files that have been used last.
## The pictures are in assets/graphics/pixelodge, and can have any size.

const SOURCE_URL := "https://github.com/Orama-Interactive/Pixelorama"
const PREFERRED_SIZE := Vector2i(744, 720)
const MIN_SIZE := Vector2i(300, 180)
const ART_HEIGHT := 303.0
## If there is less space for the art, the content below it can be scrolled.
const MIN_ART_HEIGHT := 72.0
const LEFT_COLUMN_WIDTH := 310.0
const WINDOW_MARGIN := 16

var _is_fitting := false

@onready var background: Panel = $Background
@onready var splash_art: TextureRect = %SplashArt
@onready var version_label: Label = %VersionLabel
@onready var lower_part: Control = %LowerPart
@onready var scroll_container: ScrollContainer = %ScrollContainer
@onready var columns: Control = %Columns
@onready var left_column: Control = %LeftColumn
@onready var open_last_button: Button = %OpenLastButton
@onready var recent_files: VBoxContainer = %RecentFiles
@onready var show_on_startup: CheckBox = %ShowOnStartup


func _ready() -> void:
	window_input.connect(_on_window_input)
	size_changed.connect(_update_layout)
	splash_art.resized.connect(_update_art_filter)
	columns.minimum_size_changed.connect(_update_layout)
	open_last_button.visible = OS.get_name() != "Web"
	_update_theme()


func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what == NOTIFICATION_THEME_CHANGED:
		_update_theme()
	elif what == NOTIFICATION_TRANSLATION_CHANGED and visible:
		_update_recent_files()


func _update_theme() -> void:
	background.add_theme_stylebox_override(&"panel", get_theme_stylebox(&"panel", &"AcceptDialog"))
	var copyright_size := maxi(Themes.get_font_size() - 2, 10)
	%CopyrightLabel.add_theme_font_size_override(&"font_size", copyright_size)
	if visible:
		_update_recent_files()


func _update_recent_files() -> void:
	for child in recent_files.get_children():
		recent_files.remove_child(child)
		child.queue_free()
	var paths: Array = Global.top_menu_container.recent_projects.duplicate()
	paths.reverse()
	for path: String in paths:
		var row := RecentFileButton.new(path)
		row.pressed.connect(_on_recent_file_pressed.bind(path))
		recent_files.add_child(row)
	%NoRecentFiles.visible = paths.is_empty()


func _update_layout() -> void:
	if _is_fitting or not visible:
		return
	_is_fitting = true
	var content_size := get_visible_rect().size
	var scroll_height := scroll_container.get_combined_minimum_size().y
	var lower_height := (
		lower_part.get_combined_minimum_size().y
		- scroll_height
		+ columns.get_combined_minimum_size().y
	)
	var art_height := content_size.y - _get_top() - lower_height
	splash_art.custom_minimum_size.y = roundf(clampf(art_height, MIN_ART_HEIGHT, ART_HEIGHT))
	# The title of the window has the version too.
	version_label.visible = splash_art.custom_minimum_size.y > version_label.position.y + 24
	left_column.custom_minimum_size.x = minf(LEFT_COLUMN_WIDTH, roundf(content_size.x * 0.42))
	_is_fitting = false


## The height of the title bar, if it is inside of the window.
func _get_top() -> float:
	return ($Contents as Control).offset_top


## Pixel art keeps its sharp edges, and pictures that are larger than the window become smooth.
func _update_art_filter() -> void:
	var texture_size := splash_art.texture.get_size()
	var scale := maxf(splash_art.size.x / texture_size.x, splash_art.size.y / texture_size.y)
	var is_enlarged := scale * content_scale_factor >= 1.0
	splash_art.texture_filter = (
		CanvasItem.TEXTURE_FILTER_NEAREST if is_enlarged else CanvasItem.TEXTURE_FILTER_LINEAR
	)


## Uses as much of the screen as it needs, and stays inside of it.
func _fit_into_screen() -> void:
	var area := Rect2i(Vector2i.ZERO, get_tree().root.get_visible_rect().size)
	var title_height := get_theme_constant(&"title_height") if is_embedded() else 0
	if not is_embedded():
		area = DisplayServer.screen_get_usable_rect(current_screen)
	area = area.grow(-WINDOW_MARGIN)
	area.position.y += title_height
	area.size.y -= title_height
	min_size = MIN_SIZE.min(area.size)
	size = Vector2i(PREFERRED_SIZE * content_scale_factor).min(area.size)
	_update_layout()
	# Without this, there would be an empty space below the content if there are only a few files.
	var needed := ceili(
		(
			_get_top()
			+ splash_art.custom_minimum_size.y
			+ lower_part.get_combined_minimum_size().y
			- scroll_container.get_combined_minimum_size().y
			+ columns.get_combined_minimum_size().y
		)
	)
	size.y = clampi(ceili(needed * content_scale_factor), min_size.y, area.size.y)
	position = area.position + (area.size - size) / 2


func _on_about_to_popup() -> void:
	show_on_startup.set_pressed_no_signal(
		not Global.config_cache.get_value("preferences", "startup", true)
	)
	title = "Pixelodge " + Global.current_version
	version_label.text = Global.current_version
	_update_recent_files()


func _on_visibility_changed() -> void:
	if visible:
		_fit_into_screen()
		# The height of the text is only known after it has got its width.
		for i in 2:
			await get_tree().process_frame
		if visible:
			_fit_into_screen()
	else:
		Global.dialog_open(false)


func _on_window_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		hide()


func _on_show_on_startup_toggled(pressed: bool) -> void:
	Global.config_cache.set_value("preferences", "startup", not pressed)
	Global.config_cache.save(Global.CONFIG_PATH)


func _on_recent_file_pressed(path: String) -> void:
	hide()
	get_tree().current_scene.load_recent_project_file(path)


func _on_new_button_pressed() -> void:
	hide()
	Global.top_menu_container.file_menu_id_pressed(Global.FileMenu.NEW)


func _on_open_button_pressed() -> void:
	hide()
	Global.top_menu_container.file_menu_id_pressed(Global.FileMenu.OPEN)


func _on_open_last_button_pressed() -> void:
	hide()
	Global.top_menu_container.file_menu_id_pressed(Global.FileMenu.OPEN_LAST_PROJECT)


func _on_view_pixelorama_pressed() -> void:
	OS.shell_open(SOURCE_URL)


func _on_support_pixelorama_pressed() -> void:
	OS.shell_open(Global.top_menu_container.SUPPORT_URL)
