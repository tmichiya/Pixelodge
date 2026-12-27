class_name RegisteredPalettesButton
extends MenuButton
## Copies registered palettes to the current file, and registers the palettes of the file.

enum { REGISTER, UPDATE, DELETE_SUBMENU, FIRST_PALETTE }

const PREVIEW_SIZE := Vector2i(24, 24)

var _palette_names := PackedStringArray()
var _delete_submenu := PopupMenu.new()
var _delete_dialog := ConfirmationDialog.new()
var _name_to_delete := ""


## Saves a copy of the current palette under a name that is not used by a registered palette yet.
static func register_current_palette() -> void:
	var palette := Palettes.current_palette
	var palette_name := Palettes.get_valid_name(palette.name.validate_filename(), null)
	Palettes.register_palette(palette, palette_name, "Register palette")


func _init() -> void:
	text = "Registered palettes"
	tooltip_text = "Palettes that can be used in every file"
	flat = false
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _ready() -> void:
	var popup := get_popup()
	popup.search_bar_enabled = true
	popup.search_bar_min_item_count = 12
	popup.about_to_popup.connect(_update_menu)
	popup.id_pressed.connect(_on_id_pressed)
	_delete_submenu.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_delete_submenu.id_pressed.connect(_on_delete_submenu_id_pressed)
	_delete_dialog.ok_button_text = "Move to Trash"
	_delete_dialog.confirmed.connect(func(): Palettes.unregister_palette(_name_to_delete))
	_delete_dialog.visibility_changed.connect(func(): Global.dialog_open(_delete_dialog.visible))
	add_child(_delete_dialog)


func _update_menu() -> void:
	var popup := get_popup()
	var palette := Palettes.current_palette
	popup.clear()
	_delete_submenu.clear()
	popup.add_item("Register this palette", REGISTER)
	var registered_palette: Palette = Palettes.palettes.get(palette.name)
	if registered_palette != null and not registered_palette.has_same_contents(palette):
		popup.add_item(tr('Replace registered palette "%s"') % palette.name, UPDATE)
	if not Palettes.palettes.is_empty():
		popup.add_submenu_node_item("Delete registered palette", _delete_submenu, DELETE_SUBMENU)
	popup.add_separator("Use in this file")
	_palette_names = PackedStringArray(Palettes.palettes.keys())
	for i in _palette_names.size():
		popup.add_icon_item(
			_create_preview(Palettes.palettes[_palette_names[i]]),
			_palette_names[i],
			FIRST_PALETTE + i
		)
		popup.set_item_auto_translate_mode(-1, Node.AUTO_TRANSLATE_MODE_DISABLED)
		_delete_submenu.add_item(_palette_names[i], i)


## Returns a small picture of the first colors.
func _create_preview(palette: Palette) -> Texture2D:
	const COLUMNS := 4
	var image := Image.create_empty(COLUMNS, COLUMNS, false, Image.FORMAT_RGBA8)
	var indices := palette.colors.keys()
	indices.sort()
	for i in mini(indices.size(), COLUMNS * COLUMNS):
		@warning_ignore("integer_division")
		image.set_pixel(i % COLUMNS, i / COLUMNS, palette.colors[indices[i]].color)
	image.resize(PREVIEW_SIZE.x, PREVIEW_SIZE.y, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)


func _on_id_pressed(id: int) -> void:
	var palette := Palettes.current_palette
	match id:
		REGISTER:
			register_current_palette()
		UPDATE:
			Palettes.register_palette(palette, palette.name, "Replace registered palette")
		_:
			if id >= FIRST_PALETTE:
				Palettes.use_registered_palette(_palette_names[id - FIRST_PALETTE])


func _on_delete_submenu_id_pressed(id: int) -> void:
	_name_to_delete = _palette_names[id]
	_delete_dialog.dialog_text = (
		tr('Delete the registered palette "%s"?\nThe files that use it keep their own copies.')
		% _name_to_delete
	)
	_delete_dialog.popup_centered_clamped()
