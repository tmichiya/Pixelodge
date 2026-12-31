extends Node

signal theme_added(theme: Theme)
signal theme_removed(theme: Theme)
## Emitted when the theme is switched. Unlike [signal Control.theme_changed],
## this doesn't get emitted when a stylebox of a control changes, only when the
## main theme gets switched to another.
signal theme_switched

const MAIN_THEME := preload("uid://dog5j8wjiwikc")
const CUSTOM_THEME_INDEX := -99999
const DEFAULT_THEME_INDEX := 11

var system_base_color := Color(DisplayServer.get_base_color(), 1.0)
var system_accent_color := Color(DisplayServer.get_accent_color(), 1.0)
var system_theme := ThemeVariation.new(MAIN_THEME, "System", system_base_color, system_accent_color)
var system_theme_index := -1
var themes: Array[ThemeVariation] = [
	ThemeVariation.new(MAIN_THEME, "Dark"),
	system_theme,
	ThemeVariation.new(MAIN_THEME, "Light", Color("e7f1f7"), Color("484b68")),
	ThemeVariation.new(MAIN_THEME, "Black (OLED)", Color.BLACK, Color("7c8dbf"), 0.0),
	ThemeVariation.new(MAIN_THEME, "Gray", Color("333333"), Color("a7b2ea")),
	ThemeVariation.new(MAIN_THEME, "Blue", Color("47526e"), Color("92a8e0")),
	ThemeVariation.new(MAIN_THEME, "Caramel", Color("b16832"), Color("ffcd86")),
	ThemeVariation.new(MAIN_THEME, "Purple", Color("433057"), Color("d093dd")),
	ThemeVariation.new(MAIN_THEME, "Rose", Color("a53753"), Color("f69bb2")),
	(
		ThemeVariation
		. new(
			MAIN_THEME,
			"EDGE3 Dark",
			Color("464646"),
			Color("6fb1e4"),
			0.3,
			{
				"primary": Color("323232"),
				"secondary": Color("646464"),
				"window_border": Color("181818"),
				"canvas": Color("1f1f1f"),
				"pressed": Color("3d6f99"),
				"frame": Color("232323"),
			}
		)
	),
	(
		ThemeVariation
		. new(
			MAIN_THEME,
			"EDGE3 Classic",
			Color("f0f0f0"),
			Color("2a6fb0"),
			0.3,
			{
				"primary": Color("e1e1e1"),
				"secondary": Color("c4c4c4"),
				"window_border": Color("a0a0a0"),
				"canvas": Color("808080"),
				"pressed": Color("b9d6f0"),
				"frame": Color("cbcbcb"),
			}
		)
	),
	ThemeVariation.new(
		MAIN_THEME,
		"Pixelodge",
		DesignColors.PIXELODGE["inset"],
		DesignColors.PIXELODGE["value"],
		0.3,
		DesignColors.PIXELODGE
	),
]


class ThemeVariation:
	var theme: Theme
	var name := ""
	var base_color: Color
	var accent_color: Color
	var contrast := 0.3
	## Replaces colors that are otherwise determined by the base and the accent color.
	## Can contain "primary", "secondary", "window_border", "canvas", "pressed", "frame",
	## which is the color of the area around the panels, and the names of [DesignColors].
	var fixed_colors: Dictionary[String, Color] = {}

	func _init(
		_theme: Theme,
		_name: String,
		_base_color := Color.TRANSPARENT,
		_accent_color := Color.TRANSPARENT,
		_contrast := 0.3,
		_fixed_colors: Dictionary[String, Color] = {}
	) -> void:
		theme = _theme
		name = _name
		base_color = _base_color
		accent_color = _accent_color
		contrast = _contrast
		fixed_colors = _fixed_colors

	func get_name() -> String:
		if name.is_empty():
			return theme.resource_name
		return name

	func get_base_color() -> Color:
		if base_color.is_equal_approx(Color.TRANSPARENT):
			var panel_stylebox := theme.get_stylebox(&"panel", &"Panel")
			if SharpFrame.has_colors(panel_stylebox):
				return Color(panel_stylebox.bg_color, 1.0)
			elif panel_stylebox is StyleBoxTexture:
				var sub_region := (panel_stylebox as StyleBoxTexture).region_rect
				var image := (panel_stylebox as StyleBoxTexture).texture.get_image()
				image = image.get_region(sub_region)
				return Color(image.get_pixel(0, 0), 1.0)
		return base_color

	func get_accent_color() -> Color:
		if accent_color.is_equal_approx(Color.TRANSPARENT):
			var button_stylebox := theme.get_stylebox(&"pressed", &"Button")
			if SharpFrame.has_colors(button_stylebox):
				return button_stylebox.border_color
			elif button_stylebox is StyleBoxTexture:
				var sub_region := (button_stylebox as StyleBoxTexture).region_rect
				var image := (button_stylebox as StyleBoxTexture).texture.get_image()
				image = image.get_region(sub_region)
				return image.get_pixel(0, 0)
		return accent_color

	func has_custom_colors() -> bool:
		return not (
			base_color.is_equal_approx(Color.TRANSPARENT)
			or accent_color.is_equal_approx(Color.TRANSPARENT)
		)


func _enter_tree() -> void:
	get_tree().node_added.connect(_on_node_added)


func _ready() -> void:
	DisplayServer.set_system_theme_change_callback(_on_set_system_theme_changed)
	system_theme_index = themes.find(system_theme)
	var theme_id: int = Global.config_cache.get_value(
		"preferences", "theme_preset_index", DEFAULT_THEME_INDEX
	)
	## Wait so that extensions are loaded
	await Global.pixelorama_opened
	IconPack.load_active()
	if theme_id >= themes.size():
		theme_id = DEFAULT_THEME_INDEX
	Global.theme_preset_index = theme_id


func add_theme(
	theme: Theme,
	theme_name := "",
	base_color := Color.TRANSPARENT,
	accent_color := Color.TRANSPARENT,
	contrast := 0.3
) -> void:
	var theme_var := ThemeVariation.new(theme, theme_name, base_color, accent_color, contrast)
	themes.append(theme_var)
	theme_added.emit(theme)


func remove_theme(theme: Theme) -> void:
	for i in themes.size():
		var theme_var := themes[i]
		if theme_var.theme == theme:
			if i == Global.theme_preset_index:
				Global.theme_preset_index = 0
			themes.erase(theme_var)
	theme_removed.emit(theme)


func change_theme(id: int) -> void:
	if id != CUSTOM_THEME_INDEX:
		var theme_var := themes[id]
		Global.theme_base_color = theme_var.get_base_color()
		Global.theme_accent_color = theme_var.get_accent_color()
		Global.theme_color_contrast = theme_var.contrast
		apply_theme(theme_var)
	else:
		# Custom
		apply_theme(themes[0])


func apply_theme(base_theme_var: ThemeVariation) -> void:
	var base_theme := base_theme_var.theme
	var theme_var := base_theme_var
	if base_theme == MAIN_THEME:
		theme_var = ThemeVariation.new(
			base_theme,
			"",
			Global.theme_base_color,
			Global.theme_accent_color,
			Global.theme_color_contrast,
			base_theme_var.fixed_colors
		)
	var theme := ThemeUtils.generate_theme(theme_var)
	PanelOutline.add_to(theme)
	SharpLine.add_to(theme)
	SplitButton.add_to(theme)
	apply_fonts(theme)
	apply_font_size(theme)
	Global.control.theme = theme
	change_clear_color()
	update_icon_color()
	ToolColors.update()
	get_tree().set_group(&"DropHighlights", &"color", DesignColors.get_color(&"drop_area"))
	Global.config_cache.save(Global.CONFIG_PATH)
	theme_switched.emit()


## Numbers use the font of the interface too, but all of their digits have the same width.
func apply_fonts(theme: Theme) -> void:
	theme.default_font = InterfaceFont.get_text_font()
	theme.set_font(&"font", &"ValueSlider", InterfaceFont.get_number_font())
	theme.set_font(&"font", &"BoldLabel", InterfaceFont.get_bold_font())
	theme.set_font(&"font", &"HeaderSmall", InterfaceFont.get_bold_font())


func apply_font_size(theme: Theme) -> void:
	theme.default_font_size = Global.font_size
	for type: StringName in [&"Label", &"HeaderSmall", &"ValueSlider"]:
		theme.set_font_size(&"font_size", type, Global.font_size - 1)
	for type: StringName in [&"BoldLabel", &"ContentLabel"]:
		theme.set_font_size(&"font_size", type, Global.font_size)
	var key_size := maxi(Global.font_size - KeyBadge.FONT_SIZE_DIFFERENCE, KeyBadge.MIN_FONT_SIZE)
	theme.set_font_size(&"font_size", KeyBadge.TYPE, key_size)


func change_clear_color() -> void:
	var clear_color: Color = Global.control.theme.get_color("clear_color", "Misc")
	if not clear_color:
		var panel_stylebox: StyleBox = Global.control.theme.get_stylebox("panel", "PanelContainer")
		if SharpFrame.has_colors(panel_stylebox):
			clear_color = panel_stylebox.bg_color
		else:
			clear_color = Color.GRAY
	Global.modulate_clear_color = clear_color
	RenderingServer.set_default_clear_color(Global.modulate_clear_color)


## Icon packs can have icons that are supposed to keep their own colors.
func update_icon_color() -> void:
	var icon_color: Color = Global.control.theme.get_color("modulate_color", "Icons")
	if IconPack.current and IconPack.current.is_colored:
		icon_color = Color.WHITE
	Global.modulate_icon_color = icon_color
	change_icon_colors()


## Selected buttons have a brighter icon if they do not have a background.
## Only icons with one of the two colors are changed, since others have colors with a meaning.
func update_button_icon(button: Button) -> void:
	if IconPack.current and IconPack.current.is_colored:
		return
	var normal := Color(Global.modulate_icon_color, 1.0)
	var selected := normal
	if DesignColors.is_outlined():
		selected = DesignColors.get_color(&"selected_text")
	var is_selected := button.button_pressed
	if button is ToolButton:
		is_selected = button.is_tool_selected()
	for child in button.get_children():
		if child is not TextureRect:
			continue
		var color := Color(child.modulate, 1.0)
		if color.is_equal_approx(normal) or color.is_equal_approx(selected):
			var alpha: float = child.modulate.a
			child.modulate = Color(selected if is_selected else normal, alpha)
			return


func change_icon_colors() -> void:
	for node in get_tree().get_nodes_in_group(&"UIButtons"):
		_change_icon_color(node)


func _change_icon_color(node: Node) -> void:
	if node is TextureRect or node is Sprite2D or node is NinePatchRect:
		node.modulate = Global.modulate_icon_color
	elif node is TextureButton:
		node.modulate = Global.modulate_icon_color
		if node.disabled and not node is RestoreDefaultButton:
			node.modulate.a = 0.5
	elif node is Button:
		var texture: TextureRect
		for child in node.get_children():
			if child is TextureRect and child.name != "Background":
				texture = child
				break
		if is_instance_valid(texture):
			if node.theme_type_variation.is_empty():
				node.theme_type_variation = &"IconButton"
			texture.modulate = Global.modulate_icon_color
			if node.disabled:
				texture.modulate.a = 0.5
			node.queue_redraw()


func get_font() -> Font:
	if Global.control.theme.has_default_font():
		return Global.control.theme.default_font
	return ThemeDB.fallback_font


func get_font_size() -> int:
	if Global.control.theme.has_default_font_size():
		return Global.control.theme.default_font_size
	return ThemeDB.fallback_font_size


func _on_set_system_theme_changed() -> void:
	system_base_color = Color(DisplayServer.get_base_color(), 1.0)
	system_accent_color = Color(DisplayServer.get_accent_color(), 1.0)
	system_theme = ThemeVariation.new(MAIN_THEME, "System", system_base_color, system_accent_color)
	themes[system_theme_index] = system_theme
	if Global.theme_preset_index == system_theme_index:
		change_theme(system_theme_index)


## Styles the parts of the controls of the engine that a [Theme] cannot change.
func _on_node_added(node: Node) -> void:
	if node is PopupMenu or node is PopupPanel:
		PopupFrame.attach(node)
	# Dialogs that are loaded later than the theme would keep their white icons.
	if node.is_in_group(&"UIButtons") and not node.is_node_ready():
		node.ready.connect(_change_icon_color.bind(node), CONNECT_ONE_SHOT)
	if node is Window:
		DisplayScale.update_window(node)
		if not node.is_node_ready():
			node.ready.connect(DialogFrame.attach.bind(node), CONNECT_ONE_SHOT)
	if node is TabBar:
		TabTitles.attach(node)
	elif node is PopupPanel:
		if node.theme_type_variation == &"TooltipPanel":
			ButtonTooltip.replace(node)
	elif node.get_class() == "Button":
		var button := node as Button
		# Buttons are also drawn again if their state changes without a signal.
		# A button that moves to another parent is added again.
		var update_icon := update_button_icon.bind(button)
		if not button.draw.is_connected(update_icon):
			button.draw.connect(update_icon)
		if button.text.is_empty() and button.theme_type_variation.is_empty():
			button.theme_type_variation = &"IconButton"
	elif node is AcceptDialog:
		var dialog := node as AcceptDialog
		dialog.get_label().theme_type_variation = &"ContentLabel"
		if dialog is ConfirmationDialog:
			dialog.get_ok_button().theme_type_variation = &"PrimaryButton"
		var buttons := dialog.get_ok_button().get_parent()
		if not buttons.child_order_changed.is_connected(_align_dialog_buttons.bind(buttons)):
			buttons.child_order_changed.connect(_align_dialog_buttons.bind(buttons))
			_align_dialog_buttons(buttons)


## The buttons are on the right side. The spaces between them are controls.
func _align_dialog_buttons(buttons: Control) -> void:
	var is_first := true
	for child: Control in buttons.get_children(true):
		if child is BaseButton or child.get_class() != "Control":
			continue
		child.size_flags_horizontal = Control.SIZE_EXPAND_FILL if is_first else Control.SIZE_FILL
		is_first = false
