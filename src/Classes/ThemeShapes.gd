class_name ThemeShapes
## Gives all controls of the main theme the same corners, margins and borders.
##
## [ThemeUtils] only decides the colors. Everything else that makes the interface look consistent
## is in this class, so that it can be changed in one place.

const CONTROL_RADIUS := 2
## The outline of selected buttons, and the background of the control below the mouse.
const BUTTON_RADIUS := 4
const DIGIT_OFFSET := 2
## The cels of the timeline
const CELL_RADIUS := 1
const CHECK_BOX_SIZE := 18
const PANEL_RADIUS := 1
## The outermost corners of menus, popups, dialogs, and windows outside of the main one.
const WINDOW_RADIUS := 8
## The thickness of the lines of sliders, see [ValueSlider].
const SLIDER_LINE_WIDTH := 4
const SHADOW_SIZE := 3
const SHADOW_ALPHA := 0.22
const SHADOW_OFFSET := Vector2(0, 1)
## The horizontal and vertical distance between the border of a control and its content.
const CONTROL_MARGIN := Vector2i(8, 4)
const PANEL_MARGIN := Vector2i(4, 2)
## The panels around these already have a margin, see [constant PanelOutline.MARGIN].
const TOOLBAR_MARGIN := Vector2i(4, 0)
const TOOLS_MARGIN := Vector2i.ZERO
const FILE_TABS_MARGIN := Vector2i(4, 0)
## The distance between the edges of the row with the files and what is drawn of its tabs,
## so that they do not cover the line of the row. It is a part of the tabs, which are pressed there.
const FILE_TAB_INSET := 3
const STATUS_BAR_MARGIN := Vector2i(8, 0)
const CHECK_BOX_MARGIN := Vector2i(4, 3)
## The menus are in a row that is only 24 pixels high.
const MENU_BAR_MARGIN := Vector2i(4, 2)
const TAB_MARGIN := Vector2i(8, 1)
const DIALOG_TAB_MARGIN := Vector2i(12, 4)
const POPUP_MARGIN := Vector2i(4, 4)
const SETTINGS_POPUP_MARGIN := Vector2i(14, 12)

const CHECKED_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18">
<rect width="18" height="18" rx="1" fill="%s"/>
<path d="M4.6 9.4 7.6 12.4 13.4 6.2" fill="none" stroke="%s" stroke-width="2"
stroke-linecap="round" stroke-linejoin="round"/></svg>"""
const UNCHECKED_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="18" height="18">
<rect x="0.75" y="0.75" width="16.5" height="16.5" rx="0.25" fill="none" stroke="%s"
stroke-width="1.5"/></svg>"""
const RADIO_CHECKED_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16">
<circle cx="8" cy="8" r="7" fill="%s"/><circle cx="8" cy="8" r="3" fill="%s"/></svg>"""
const RADIO_UNCHECKED_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16">
<circle cx="8" cy="8" r="6.25" fill="none" stroke="%s" stroke-width="1.5"/></svg>"""
const MINIMIZE_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16">
<path d="M3.5 8h9" stroke="%s" stroke-width="1.3" stroke-linecap="round"/></svg>"""
const MAXIMIZE_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16">
<rect x="3.5" y="3.5" width="9" height="9" rx="1" fill="none" stroke="%s"
stroke-width="1.3"/></svg>"""
const CLOSE_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16">
<path d="M4 4 12 12M12 4 4 12" stroke="%s" stroke-width="2" stroke-linecap="round"/></svg>"""
const UP_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="12" height="8">
<path d="M3 5.5 6 2.5 9 5.5" fill="none" stroke="%s" stroke-width="1.5"
stroke-linecap="round"/></svg>"""
const DOWN_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="12" height="8">
<path d="M3 2.5 6 5.5 9 2.5" fill="none" stroke="%s" stroke-width="1.5"
stroke-linecap="round"/></svg>"""
## The arrows of [ValueSlider], which are close to its height so that they are easy to press.
const VALUE_ARROW_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="16" height="13">
<path d="M5 4.5 8 7.5 11 4.5" fill="none" stroke="#fff" stroke-opacity="%s" stroke-width="1.5"
stroke-linecap="round" stroke-linejoin="round"/></svg>"""
## The pipette of Lucide, see res://assets/graphics/Lucide-License.txt.
const SCREEN_PICKER_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"
viewBox="0 0 24 24"><g fill="none" stroke="%s" stroke-width="1.9" stroke-linecap="round"
stroke-linejoin="round"><path d="m12 9-8.414 8.414A2 2 0 0 0 3 18.828v1.344a2 2 0 0 1-.586 1.414A2 2
0 0 1 3.828 21h1.344a2 2 0 0 0 1.414-.586L15 12"/>
<path d="m18 9 .4.4a1 1 0 1 1-3 3l-3.8-3.8a1 1 0 1 1
3-3l.4.4 3.4-3.4a1 1 0 1 1 3 3z"/><path d="m2 22 .414-.414"/></g></svg>"""
## The gear of res://assets/graphics/misc/settings.svg.
const SMALL_SIZE := 'width="12" height="12"'
## The gear is as large as with [constant SMALL_SIZE], but the area that can be pressed is wider.
const PADDED_SIZE := 'width="16" height="12"'
const PADDED_VIEW_BOX := 'viewBox="-4 0 32 24"'
const MENU_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"
viewBox="0 0 24 24"><g fill="none" stroke="#fff" stroke-width="1.9"
stroke-linecap="round" stroke-linejoin="round"><path d="M9.671 4.136a2.34 2.34 0 0 1 4.659 0 2.34
2.34 0 0 0 3.319 1.915 2.34 2.34 0 0 1 2.33 4.033 2.34 2.34 0 0 0 0 3.831 2.34 2.34 0 0 1-2.33
4.033 2.34 2.34 0 0 0-3.319 1.915 2.34 2.34 0 0 1-4.659 0 2.34 2.34 0 0 0-3.32-1.915 2.34 2.34 0 0
1-2.33-4.033 2.34 2.34 0 0 0 0-3.831A2.34 2.34 0 0 1 6.35 6.051a2.34 2.34 0 0 0 3.319-1.915"/>
<circle cx="12" cy="12" r="3"/></g></svg>"""
const SLIDER_SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8">
<rect width="8" height="8" rx="3" fill="#fff"/></svg>"""


## [param frame] is the color of the area around the panels,
## and [param pressed] that of buttons that are turned on.
static func apply(theme: Theme, palette: PackedColorArray, frame: Color, pressed: Color) -> void:
	var background := palette[0]
	var primary := palette[1]
	var secondary := palette[2]
	var accent := palette[3]
	var text := palette[5]
	var strong_text := Color.WHITE if primary.get_luminance() < 0.5 else Color.BLACK
	var pressed_text := theme.get_color(&"selected_text", DesignColors.THEME_TYPE)
	var icon := theme.get_color(&"icon", DesignColors.THEME_TYPE)
	var is_outlined := theme.get_color(&"selected_fill", DesignColors.THEME_TYPE).a == 0.0
	if is_outlined:
		strong_text = text
	var outline := Color(secondary, 0.6)

	_set_buttons(theme, accent)
	for type: StringName in [&"Button", &"MenuButton", &"MenuBar", &"PopupMenu", &"OptionButton"]:
		theme.set_color(&"font_hover_color", type, strong_text)
	theme.set_color(&"font_color", &"Button", icon)
	theme.set_color(&"font_focus_color", &"Button", icon)
	theme.set_color(&"icon_normal_color", &"Button", icon)
	theme.set_color(&"modulate_color", &"Icons", icon)
	if is_outlined:
		for state: StringName in [&"pressed", &"hover_pressed", &"hover"]:
			theme.set_color("icon_%s_color" % state, &"Button", text)
	# The text of these is a value, and not the name of an action.
	for item: StringName in [&"font_color", &"font_focus_color"]:
		theme.set_color(item, &"OptionButton", text)
	for item: StringName in [&"font_pressed_color", &"font_hover_pressed_color"]:
		theme.set_color(item, &"OptionButton", pressed_text)
	theme.set_color(&"font_pressed_color", &"Button", pressed_text)
	theme.set_color(&"font_hover_pressed_color", &"Button", pressed_text)
	for type: StringName in [&"CheckBox", &"CheckButton"]:
		for item: StringName in [&"font_pressed_color", &"font_hover_pressed_color"]:
			theme.set_color(item, type, text)
		theme.set_color(&"font_hover_color", type, strong_text)
	theme.set_color(&"font_hovered_color", &"ItemList", strong_text)

	# Panels
	theme.set_stylebox(&"panel", &"Panel", _create(frame, 0, Vector2i.ZERO))
	theme.set_stylebox(&"panel", &"PanelContainer", _create(primary, PANEL_RADIUS, PANEL_MARGIN))
	var margins: Dictionary[StringName, Vector2i] = {
		&"ToolbarPanel": TOOLBAR_MARGIN,
		&"ToolsPanel": TOOLS_MARGIN,
		&"FileTabsPanel": FILE_TABS_MARGIN,
		&"StatusBarPanel": STATUS_BAR_MARGIN,
	}
	for type in margins:
		theme.set_type_variation(type, &"PanelContainer")
		theme.set_stylebox(&"panel", type, _create(primary, PANEL_RADIUS, margins[type]))
	# The background of a [Panel] is the color between the panels, except for this one.
	theme.set_type_variation(&"FilledPanel", &"Panel")
	theme.set_stylebox(&"panel", &"FilledPanel", _create(primary, 0, Vector2i.ZERO))
	theme.set_type_variation(&"FlatPanelContainer", &"PanelContainer")
	theme.set_stylebox(&"panel", &"FlatPanelContainer", _create(Color.TRANSPARENT, 0, PANEL_MARGIN))
	_set_radius(theme, &"panel", &"FoldableContainer", CONTROL_RADIUS)
	_set_radius(theme, &"panel", &"AcceptDialog", PANEL_RADIUS)
	var popup_color := theme.get_color(&"panel", DesignColors.THEME_TYPE)
	var tooltip_color := theme.get_color(&"hover", DesignColors.THEME_TYPE)
	var popup := _create_popup(popup_color, POPUP_MARGIN, outline)
	theme.set_stylebox(&"panel", &"PopupMenu", popup)
	theme.set_stylebox(&"panel", &"PopupPanel", popup.duplicate())
	# Popups that contain several settings, with the same space around them as dialogs.
	theme.set_type_variation(&"SettingsPopup", &"PopupPanel")
	var settings_popup := _create_popup(popup_color, SETTINGS_POPUP_MARGIN, outline)
	theme.set_stylebox(&"panel", &"SettingsPopup", settings_popup)
	theme.set_stylebox(
		&"panel",
		&"TooltipPanel",
		_create(tooltip_color, CONTROL_RADIUS, CONTROL_MARGIN, 1, outline)
	)
	var menu_hover := theme.get_color(&"hover", DesignColors.THEME_TYPE) if is_outlined else pressed
	theme.set_stylebox(&"hover", &"PopupMenu", _create(menu_hover, BUTTON_RADIUS, CONTROL_MARGIN))
	theme.set_color(&"font_hover_color", &"PopupMenu", pressed_text)
	for item: StringName in [&"embedded_border", &"embedded_unfocused_border"]:
		_set_radius(theme, item, &"Window", WINDOW_RADIUS)
		var border := theme.get_stylebox(item, &"Window") as StyleBoxFlat
		if border:
			_add_shadow(border)

	# Text fields and lists
	for type: StringName in [&"LineEdit", &"TextEdit"]:
		theme.set_stylebox(
			&"normal", type, _create(background, CONTROL_RADIUS, CONTROL_MARGIN, 1, outline)
		)
		theme.set_stylebox(
			&"read_only", type, _create(primary, CONTROL_RADIUS, CONTROL_MARGIN, 1, outline)
		)
		theme.set_stylebox(
			&"focus", type, _create(background, CONTROL_RADIUS, CONTROL_MARGIN, 1, accent)
		)
	var selected_row := _create(
		theme.get_color(&"selected_row", DesignColors.THEME_TYPE), CONTROL_RADIUS, Vector2i(6, 2)
	)
	for type: StringName in [&"ItemList", &"Tree"]:
		theme.set_stylebox(
			&"panel", type, _create(primary.lerp(frame, 0.5), CONTROL_RADIUS, PANEL_MARGIN)
		)
		theme.set_stylebox(&"focus", type, _create_focus(accent))
		theme.set_stylebox(&"cursor", type, _create_focus(Color(accent, 0.6)))
		theme.set_stylebox(&"cursor_unfocused", type, StyleBoxEmpty.new())
		theme.set_stylebox(&"selected", type, selected_row)
		theme.set_stylebox(&"selected_focus", type, selected_row)
		theme.set_color(&"font_selected_color", type, strong_text)
	theme.set_stylebox(&"focus", &"ScrollContainer", _create_focus(accent))

	for side: StringName in [&"margin_left", &"margin_right"]:
		theme.set_constant(side, &"MarginContainer", 4)

	theme.set_color(
		&"font_color", &"ValueSlider", theme.get_color(&"value", DesignColors.THEME_TYPE)
	)
	_set_sliders(theme)
	_set_tabs(theme, primary, accent, strong_text)
	_set_labels(theme)
	_set_icons(theme, text, theme.get_color(&"check", DesignColors.THEME_TYPE))


static func _set_buttons(theme: Theme, accent: Color) -> void:
	var selected := theme.get_color(&"selected", DesignColors.THEME_TYPE)
	var selected_fill := theme.get_color(&"selected_fill", DesignColors.THEME_TYPE)
	var hover := theme.get_color(&"hover", DesignColors.THEME_TYPE)
	var styles: Dictionary[StringName, Color] = {
		&"normal": Color.TRANSPARENT,
		&"hover": hover,
		&"pressed": selected_fill,
		&"hover_pressed": hover if selected_fill.a == 0.0 else selected_fill.lerp(accent, 0.2),
		&"disabled": Color.TRANSPARENT,
	}
	# The outline cannot be seen if there is also a background.
	var outlines: Dictionary[StringName, Color] = {
		&"pressed": selected,
		&"hover_pressed": selected if selected_fill.a == 0.0 else styles[&"hover_pressed"],
	}
	var border := theme.get_color(&"border", DesignColors.THEME_TYPE)
	for item in styles:
		var border_color: Color = outlines.get(item, border)
		theme.set_stylebox(
			item, &"Button", _create(styles[item], BUTTON_RADIUS, CONTROL_MARGIN, 1, border_color)
		)
		# These look like text fields.
		var stylebox := _create(styles[item], CONTROL_RADIUS, CONTROL_MARGIN, 1, border_color)
		theme.set_stylebox(item, &"OptionButton", stylebox)
		if item != &"hover_pressed":
			# Used instead of the others in languages that are written from right to left.
			theme.set_stylebox(item + "_mirrored", &"OptionButton", stylebox)
		var menu_stylebox := _create(Color.TRANSPARENT, 0, MENU_BAR_MARGIN)
		theme.set_stylebox(item, &"MenuBar", menu_stylebox)
		theme.set_stylebox(item + "_mirrored", &"MenuBar", menu_stylebox)
	theme.set_stylebox(&"focus", &"Button", _create_focus(accent, BUTTON_RADIUS))
	theme.set_stylebox(&"focus", &"OptionButton", _create_focus(accent))

	# Buttons that only have an icon do not need a background until they are being used.
	theme.set_type_variation(&"IconButton", &"Button")
	for item in styles:
		theme.set_stylebox(
			item,
			&"IconButton",
			_create(
				styles[item],
				BUTTON_RADIUS,
				CONTROL_MARGIN,
				1 if item in outlines else 0,
				outlines.get(item, Color.TRANSPARENT)
			)
		)
	if selected_fill.a == 0.0:
		for type: StringName in [&"Button", &"IconButton", &"OptionButton"]:
			var radius := CONTROL_RADIUS if type == &"OptionButton" else BUTTON_RADIUS
			for item in outlines:
				var frame := SharpFrame.new(selected, radius, CONTROL_MARGIN, styles[item])
				theme.set_stylebox(item, type, frame)
	# The button that confirms a dialog
	theme.set_type_variation(&"PrimaryButton", &"Button")
	var primary := theme.get_color(&"text", DesignColors.THEME_TYPE)
	var primary_text := theme.get_color(&"inset", DesignColors.THEME_TYPE)
	for item in styles:
		var color := primary
		if item == &"disabled":
			color = theme.get_color(&"text_disabled", DesignColors.THEME_TYPE)
		elif item != &"normal":
			color = primary.lerp(primary_text, 0.15 if item == &"hover" else 0.3)
		theme.set_stylebox(
			item, &"PrimaryButton", _create(color, BUTTON_RADIUS, CONTROL_MARGIN, 1, color)
		)
	for item: StringName in [
		&"font_color",
		&"font_hover_color",
		&"font_pressed_color",
		&"font_hover_pressed_color",
		&"font_focus_color",
		&"font_disabled_color"
	]:
		theme.set_color(item, &"PrimaryButton", primary_text)

	for type: StringName in [&"CheckBox", &"CheckButton"]:
		for item: StringName in [&"normal", &"pressed", &"disabled"]:
			theme.set_stylebox(
				item, type, _create(Color.TRANSPARENT, CONTROL_RADIUS, CHECK_BOX_MARGIN)
			)
		for item: StringName in [&"hover", &"hover_pressed"]:
			var stylebox := _create(Color(hover, 0.5), BUTTON_RADIUS, CHECK_BOX_MARGIN)
			theme.set_stylebox(item, type, stylebox)

	# The buttons of the timeline touch each other, so they only have small corners.
	_set_timeline(theme)


## Cels have a transparent border, so there are gaps between them that can still be clicked.
static func _set_timeline(theme: Theme) -> void:
	var empty := theme.get_color(&"empty", DesignColors.THEME_TYPE)
	var filled := theme.get_color(&"filled", DesignColors.THEME_TYPE)
	var hover := theme.get_color(&"hover", DesignColors.THEME_TYPE)
	var value := theme.get_color(&"value", DesignColors.THEME_TYPE)
	var colors: Dictionary[StringName, Color] = {
		&"normal": empty,
		&"guide": empty.lerp(hover, 0.6),
		&"filled": filled,
		&"filled_guide": filled.lerp(value, 0.15),
		&"hover": hover,
		&"pressed": value,
		&"hover_pressed": value,
	}
	for item in colors:
		var stylebox := _create(
			colors[item], CELL_RADIUS, Vector2i.ZERO, 1, Color(colors[item], 0.0)
		)
		theme.set_stylebox(item, &"CelButton", stylebox)
	var selected := theme.get_color(&"selected", DesignColors.THEME_TYPE)
	var is_outlined := theme.get_color(&"selected_fill", DesignColors.THEME_TYPE).a == 0.0
	(theme.get_stylebox(&"hover", &"CelButton") as StyleBoxFlat).set_corner_radius_all(
		BUTTON_RADIUS
	)
	if is_outlined:
		for item: StringName in [&"pressed", &"hover_pressed"]:
			var color := filled if item == &"pressed" else hover
			theme.set_stylebox(
				item, &"CelButton", SharpFrame.new(selected, BUTTON_RADIUS, Vector2i.ZERO, color)
			)
	var row := theme.get_color(&"selected_row", DesignColors.THEME_TYPE)
	theme.set_stylebox(
		&"normal", &"LayerFrameButton", _create(Color.TRANSPARENT, CELL_RADIUS, Vector2i(4, 0))
	)
	theme.set_stylebox(&"hover", &"LayerFrameButton", _create(hover, CELL_RADIUS, Vector2i(4, 0)))
	for item: StringName in [&"pressed", &"hover_pressed"]:
		theme.set_stylebox(item, &"LayerFrameButton", _create(row, CELL_RADIUS, Vector2i(4, 0)))
	# The numbers of the frames
	theme.set_type_variation(&"FrameNumberButton", &"LayerFrameButton")
	theme.set_stylebox(
		&"hover", &"FrameNumberButton", _create(hover, BUTTON_RADIUS, Vector2i(4, 0))
	)
	if is_outlined:
		for item: StringName in [&"pressed", &"hover_pressed"]:
			var color := Color.TRANSPARENT if item == &"pressed" else hover
			theme.set_stylebox(
				item,
				&"FrameNumberButton",
				SharpFrame.new(selected, BUTTON_RADIUS, Vector2i(4, 0), color)
			)
	# Digits are below the center of their line, since they have nothing under the baseline.
	for item: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		if not theme.has_stylebox(item, &"FrameNumberButton"):
			var stylebox := theme.get_stylebox(item, &"LayerFrameButton").duplicate() as StyleBox
			theme.set_stylebox(item, &"FrameNumberButton", stylebox)
		theme.get_stylebox(item, &"FrameNumberButton").content_margin_bottom = DIGIT_OFFSET


## Only vertical ones, since the color picker of the engine uses horizontal ones for its colors.
static func _set_sliders(theme: Theme) -> void:
	@warning_ignore("integer_division")
	var radius := SLIDER_LINE_WIDTH / 2
	var colors: Dictionary[StringName, StringName] = {
		&"slider": &"border", &"grabber_area": &"value", &"grabber_area_highlight": &"value"
	}
	for item in colors:
		var color := theme.get_color(colors[item], DesignColors.THEME_TYPE)
		theme.set_stylebox(item, &"VSlider", _create(color, radius, Vector2i(radius, 0)))


static func _set_tabs(theme: Theme, primary: Color, accent: Color, strong_text: Color) -> void:
	var hover := theme.get_color(&"hover", DesignColors.THEME_TYPE)
	var items: Array[StringName] = [
		&"tab_unselected", &"tab_disabled", &"tab_hovered", &"tab_selected"
	]
	# The tabs of dialogs are not as low as those of the main window.
	theme.set_type_variation(&"DialogTabBar", &"TabBar")
	theme.set_type_variation(&"DialogTabContainer", &"TabContainer")
	for type: StringName in [&"TabBar", &"TabContainer", &"DialogTabBar", &"DialogTabContainer"]:
		var margin := DIALOG_TAB_MARGIN if type.begins_with("Dialog") else TAB_MARGIN
		for item in items:
			var color := hover if item == &"tab_hovered" else Color.TRANSPARENT
			var stylebox := _create(color, 0, margin)
			stylebox.content_margin_bottom += 1  # The space of the underline
			theme.set_stylebox(item, type, stylebox)
	for type: StringName in [&"TabBar", &"TabContainer"]:
		theme.set_stylebox(&"tab_focus", type, _create_focus(accent))
		theme.set_color(&"font_selected_color", type, strong_text)
		theme.set_color(&"font_hovered_color", type, strong_text)
		theme.set_color(
			&"font_unselected_color", type, theme.get_color(&"text_sub", DesignColors.THEME_TYPE)
		)
	theme.set_type_variation(&"FileTabBar", &"TabBar")
	for item in items:
		var is_filled := item == &"tab_hovered" or item == &"tab_selected"
		var file_tab := _create_flat(
			hover if is_filled else Color.TRANSPARENT,
			CONTROL_RADIUS,
			TAB_MARGIN + Vector2i(0, FILE_TAB_INSET)
		)
		file_tab.content_margin_bottom += 1
		file_tab.expand_margin_top = -FILE_TAB_INSET
		file_tab.expand_margin_bottom = -FILE_TAB_INSET
		theme.set_stylebox(item, &"FileTabBar", file_tab)
	theme.set_stylebox(
		&"tabbar_background", &"TabContainer", _create(primary, PANEL_RADIUS, Vector2i.ZERO)
	)
	theme.set_stylebox(&"panel", &"TabContainer", _create(primary, PANEL_RADIUS, Vector2i.ZERO))


## Most labels are the names of options, so they are less prominent than the options.
static func _set_labels(theme: Theme) -> void:
	var text := theme.get_color(&"text", DesignColors.THEME_TYPE)
	theme.set_color(&"font_color", &"Label", theme.get_color(&"text_sub", DesignColors.THEME_TYPE))
	for type: StringName in [&"HeaderSmall", &"BoldLabel", &"ContentLabel"]:
		theme.set_type_variation(type, &"Label")
		theme.set_color(&"font_color", type, text)


static func _set_icons(theme: Theme, text: Color, accent: Color) -> void:
	var line := "#" + Color(text, 1.0).lerp(Color.GRAY, 0.4).to_html(false)
	var fill := "#" + accent.to_html(false)
	var mark := "#fff" if accent.get_luminance() < 0.4 else "#1b1b1b"
	if theme.get_color(&"selected_fill", DesignColors.THEME_TYPE).a == 0.0:
		mark = "#" + theme.get_color(&"text", DesignColors.THEME_TYPE).to_html(false)
	var icons: Dictionary[StringName, DPITexture] = {
		&"checked": DPITexture.create_from_string(CHECKED_SVG % [fill, mark]),
		&"unchecked": DPITexture.create_from_string(UNCHECKED_SVG % line),
		&"radio_checked": DPITexture.create_from_string(RADIO_CHECKED_SVG % [fill, mark]),
		&"radio_unchecked": DPITexture.create_from_string(RADIO_UNCHECKED_SVG % line),
	}
	for icon in icons:
		for type: StringName in [&"CheckBox", &"PopupMenu", &"Tree"]:
			theme.set_icon(icon, type, icons[icon])
	# The icons of the engine are always white, which makes them invisible in light themes.
	var close := DPITexture.create_from_string(CLOSE_SVG % line)
	theme.set_icon(&"close", &"TabBar", close)
	# The menus of the panels. The dots on the left side of the panels are for moving them.
	for icon: StringName in [&"menu", &"menu_highlight"]:
		var color := line if icon == &"menu" else "#" + Color(text, 1.0).to_html(false)
		var gear := DPITexture.create_from_string(MENU_SVG.replace("#fff", color))
		theme.set_icon(icon, &"TabContainer", gear)
		# Low titles do not have enough space for the other one.
		var small_svg := MENU_SVG.replace("#fff", color).replace(
			'width="16" height="16"', SMALL_SIZE
		)
		var small_gear := DPITexture.create_from_string(small_svg)
		theme.set_icon(&"small_" + icon, &"TabContainer", small_gear)
		var padded_svg := small_svg.replace(SMALL_SIZE, PADDED_SIZE).replace(
			'viewBox="0 0 24 24"', PADDED_VIEW_BOX
		)
		var padded_gear := DPITexture.create_from_string(padded_svg)
		theme.set_icon(&"padded_" + icon, &"TabContainer", padded_gear)
	theme.set_icon(&"close", &"Window", close)
	theme.set_icon(&"close_pressed", &"Window", close)
	theme.set_icon(&"minimize", &"Window", DPITexture.create_from_string(MINIMIZE_SVG % line))
	theme.set_icon(&"maximize", &"Window", DPITexture.create_from_string(MAXIMIZE_SVG % line))
	theme.set_constant(&"modulate_arrow", &"OptionButton", 1)
	for direction: String in ["up", "down"]:
		var svg := UP_SVG if direction == "up" else DOWN_SVG
		var arrow := DPITexture.create_from_string(svg % line)
		for state: String in ["", "_hover", "_pressed", "_disabled"]:
			theme.set_icon(direction + state, &"SpinBox", arrow)
			theme.set_color("%s%s_icon_modulate" % [direction, state], &"SpinBox", Color.WHITE)
	theme.set_icon(
		&"screen_picker", &"ColorPicker", DPITexture.create_from_string(SCREEN_PICKER_SVG % line)
	)
	var arrow_alphas := {&"arrow_normal": 0.8, &"arrow_hover": 1.0, &"arrow_pressed": 1.0}
	for icon: StringName in arrow_alphas:
		var value_arrow := DPITexture.create_from_string(VALUE_ARROW_SVG % arrow_alphas[icon])
		theme.set_icon(icon, &"ValueSlider", value_arrow)
	var slider := DPITexture.create_from_string(SLIDER_SVG)
	theme.set_icon(&"texture_under", &"ValueSlider", slider)
	theme.set_icon(&"texture_progress", &"ValueSlider", slider)


static func _add_shadow(stylebox: StyleBoxFlat) -> StyleBoxFlat:
	stylebox.shadow_size = SHADOW_SIZE
	stylebox.shadow_color = Color(0, 0, 0, SHADOW_ALPHA)
	stylebox.shadow_offset = SHADOW_OFFSET
	return stylebox


static func _create(
	color: Color, radius: int, margin: Vector2i, border := 0, border_color := Color.TRANSPARENT
) -> StyleBox:
	if border > 0 and border_color.a > 0.0:
		return SharpFrame.new(border_color, radius, margin, color)
	return _create_flat(color, radius, margin, border, border_color)


## Popups only leave space for the shadow of a [StyleBoxFlat]. See [PopupFrame].
static func _create_popup(color: Color, margin: Vector2i, border_color: Color) -> StyleBoxFlat:
	return _add_shadow(_create_flat(color, WINDOW_RADIUS, margin, 1, border_color))


static func _create_flat(
	color: Color, radius: int, margin: Vector2i, border := 0, border_color := Color.TRANSPARENT
) -> StyleBoxFlat:
	var stylebox := StyleBoxFlat.new()
	stylebox.bg_color = color
	stylebox.set_corner_radius_all(radius)
	stylebox.set_border_width_all(border)
	stylebox.border_color = border_color
	stylebox.content_margin_left = margin.x
	stylebox.content_margin_right = margin.x
	stylebox.content_margin_top = margin.y
	stylebox.content_margin_bottom = margin.y
	return stylebox


## Only an outline, which is drawn over the control that has the focus.
static func _create_focus(color: Color, radius := CONTROL_RADIUS) -> SharpFrame:
	return SharpFrame.new(color, radius, CONTROL_MARGIN)


static func _set_radius(theme: Theme, item: StringName, type: StringName, radius: int) -> void:
	var stylebox := theme.get_stylebox(item, type) as StyleBoxFlat
	if stylebox:
		stylebox.set_corner_radius_all(radius)
