class_name ToolColors
## The default colors of the left and the right tool, which depend on the theme.

## The names of the preferences, and those of their default values in [DesignColors].
const PREFERENCES: Dictionary[String, String] = {
	"left_tool_color": "left_tool", "right_tool_color": "right_tool"
}
const SECTION := "preferences"
## Increased when the default colors change.
const VERSION := 2
const VERSION_KEY := "tool_colors_version"


## If the colors of the tools have not been chosen by the user, they are those of the theme.
static func update() -> void:
	for preference in PREFERENCES:
		if not Global.config_cache.has_section_key(SECTION, preference):
			Global.set(preference, DesignColors.get_color(PREFERENCES[preference]))


## Returns the color of the lines that a tool draws on the canvas.
static func get_line_color(is_left: bool) -> Color:
	var color := Global.left_tool_color if is_left else Global.right_tool_color
	if color.is_equal_approx(DesignColors.PIXELODGE["left_tool" if is_left else "right_tool"]):
		return DesignColors.LEFT_TOOL if is_left else DesignColors.RIGHT_TOOL
	return color


## Older versions could save the default colors of the tools as if the user had chosen them.
static func convert_old_settings(config: ConfigFile) -> void:
	if config.get_value(SECTION, VERSION_KEY, 1) >= VERSION:
		return
	var old_colors: Dictionary[String, Color] = {
		"left_tool_color": DesignColors.LEFT_TOOL, "right_tool_color": DesignColors.RIGHT_TOOL
	}
	for preference in old_colors:
		var saved_color = config.get_value(SECTION, preference, null)
		if saved_color is Color and saved_color.is_equal_approx(old_colors[preference]):
			config.erase_section_key(SECTION, preference)
	config.set_value(SECTION, VERSION_KEY, VERSION)
