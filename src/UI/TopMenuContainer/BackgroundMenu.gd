class_name BackgroundMenu
extends PopupMenu
## Changes the colors and the size of the checkers that are behind the transparent pixels.

enum Items {
	EXTRA_LIGHT,
	LIGHT,
	DARK,
	EXTRA_DARK,
	TRANSPARENT_INDEX,
	CUSTOM,
	SIZE_8,
	SIZE_16,
	SIZE_CUSTOM,
	DEFAULT,
}

const DEFAULT_COLORS: Array[Color] = [Color(0.47, 0.47, 0.47), Color(0.34, 0.35, 0.34)]
const DEFAULT_SIZE := 10
# The values can not be packed arrays, since they do not work in constant dictionaries.
const PRESETS: Dictionary[int, Array] = {
	Items.EXTRA_LIGHT: [Color("ffffff"), Color("e8e8e8")],
	Items.LIGHT: [Color("d0d0d0"), Color("b4b4b4")],
	Items.DARK: [Color("606060"), Color("4c4c4c")],
	Items.EXTRA_DARK: [Color("2c2c2c"), Color("202020")],
}
const SIZES: Dictionary[int, int] = {Items.SIZE_8: 8, Items.SIZE_16: 16}
const CONFIG_KEY := "background_uses_transparent_index"

var size_submenu := PopupMenu.new()
var _uses_transparent_index := false
var _palette: Palette


func _init() -> void:
	add_radio_check_item("Extra light", Items.EXTRA_LIGHT)
	add_radio_check_item("Light", Items.LIGHT)
	add_radio_check_item("Dark", Items.DARK)
	add_radio_check_item("Extra dark", Items.EXTRA_DARK)
	add_separator()
	add_radio_check_item("Color of the transparent index", Items.TRANSPARENT_INDEX)
	add_radio_check_item("Custom...", Items.CUSTOM)
	add_separator()
	size_submenu.add_radio_check_item("8", Items.SIZE_8)
	size_submenu.add_radio_check_item("16", Items.SIZE_16)
	size_submenu.add_radio_check_item("Custom...", Items.SIZE_CUSTOM)
	MenuBuilder.add_submenu(self, "Checker size", size_submenu)
	add_separator()
	add_item("Reset to default", Items.DEFAULT)
	id_pressed.connect(_on_id_pressed)
	size_submenu.id_pressed.connect(_on_id_pressed)
	about_to_popup.connect(_update_items)


func _ready() -> void:
	_uses_transparent_index = Global.config_cache.get_value("view_menu", CONFIG_KEY, false)
	Global.project_switched.connect(_update_colors)
	Palettes.palette_selected.connect(func(_name: String): _update_colors())


func _on_id_pressed(id: int) -> void:
	if id in PRESETS:
		_set_colors(PRESETS[id])
	elif id in SIZES:
		_set_size(SIZES[id])
	elif id == Items.DEFAULT:
		_set_colors(DEFAULT_COLORS)
		_set_size(DEFAULT_SIZE)
	elif id == Items.TRANSPARENT_INDEX:
		_set_uses_transparent_index(true)
	else:
		_set_uses_transparent_index(false)
		Global.top_menu_container._open_preferences("Canvas")


func _set_colors(colors: Array) -> void:
	Global.config_cache.set_value("preferences", "checker_color_1", colors[0])
	Global.config_cache.set_value("preferences", "checker_color_2", colors[1])
	_set_uses_transparent_index(false)


func _set_size(checker_size: int) -> void:
	Global.checker_size = checker_size
	Global.config_cache.set_value("preferences", "checker_size", checker_size)


func _set_uses_transparent_index(value: bool) -> void:
	_uses_transparent_index = value
	Global.config_cache.set_value("view_menu", CONFIG_KEY, value)
	_update_colors()


## The colors of the settings are only replaced while an indexed project is shown.
func _update_colors() -> void:
	if is_instance_valid(_palette) and _palette.data_changed.is_connected(_update_colors):
		_palette.data_changed.disconnect(_update_colors)
	_palette = Palettes.current_palette
	var color_1: Color = Global.config_cache.get_value(
		"preferences", "checker_color_1", DEFAULT_COLORS[0]
	)
	var color_2: Color = Global.config_cache.get_value(
		"preferences", "checker_color_2", DEFAULT_COLORS[1]
	)
	if _uses_transparent_index and is_instance_valid(_palette):
		_palette.data_changed.connect(_update_colors)
		var swatch := _palette.colors.get(_palette.transparent_index) as Palette.PaletteColor
		if Global.current_project.is_indexed() and swatch != null:
			color_1 = Color(swatch.color, 1.0)
			color_2 = color_1
	Global.checker_color_1 = color_1
	Global.checker_color_2 = color_2


func _update_items() -> void:
	var is_preset := false
	for id in PRESETS:
		var is_checked := (
			not _uses_transparent_index
			and Global.checker_color_1.is_equal_approx(PRESETS[id][0])
			and Global.checker_color_2.is_equal_approx(PRESETS[id][1])
		)
		is_preset = is_preset or is_checked
		set_item_checked(get_item_index(id), is_checked)
	set_item_checked(get_item_index(Items.TRANSPARENT_INDEX), _uses_transparent_index)
	set_item_checked(get_item_index(Items.CUSTOM), not is_preset and not _uses_transparent_index)
	for id in SIZES:
		size_submenu.set_item_checked(
			size_submenu.get_item_index(id), Global.checker_size == SIZES[id]
		)
	size_submenu.set_item_checked(
		size_submenu.get_item_index(Items.SIZE_CUSTOM), Global.checker_size not in SIZES.values()
	)
