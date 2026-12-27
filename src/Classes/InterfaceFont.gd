class_name InterfaceFont
## Finds the font that the interface uses.

## The name that is saved if the font should be chosen automatically.
const AUTOMATIC := ""
## A font of Windows with narrow kana. It can't be bundled, so it is only used if it is installed.
const PREFERRED_SYSTEM_FONT := "Yu Gothic UI"
const BUNDLED_FONT := preload("res://assets/fonts/PixelodgeUIJP-Regular.woff2")
const ROBOTO := preload("res://assets/fonts/Roboto-Regular.ttf")


## If there is no font with that name on this device, it is chosen automatically.
static func get_font(font_name: String) -> Font:
	if font_name != AUTOMATIC and font_name in Global.get_available_font_names():
		for font in Global.loaded_fonts:
			if font.get_font_name() == font_name:
				return font
		return Global.find_font_from_name(font_name)
	if PREFERRED_SYSTEM_FONT in OS.get_system_fonts():
		var system_font := SystemFont.new()
		system_font.font_names = [PREFERRED_SYSTEM_FONT]
		# The hints of the font make the thin lines of the kanji sharper.
		system_font.hinting = TextServer.HINTING_NORMAL
		# Contains the characters that are missing from the font.
		system_font.fallbacks = ROBOTO.fallbacks
		return system_font
	return BUNDLED_FONT


## The font used to be saved as its index in a list that depends on the fonts that are installed.
## Replaces the index by the name, or by [constant AUTOMATIC] if it was the default one.
static func convert_old_setting(config: ConfigFile) -> void:
	if not config.has_section_key("preferences", "theme_font_index"):
		return
	var index: int = config.get_value("preferences", "theme_font_index")
	config.erase_section_key("preferences", "theme_font_index")
	if index == 1 or config.has_section_key("preferences", "theme_font_name"):
		return
	var names := PackedStringArray()
	for font in Global.loaded_fonts:
		if font != BUNDLED_FONT:
			names.append(font.get_font_name())
	if index >= names.size():
		# The list did not contain the same name more than once.
		names = Global.get_available_font_names()
		names.remove_at(names.find(BUNDLED_FONT.get_font_name()))
	if index >= 0 and index < names.size():
		config.set_value("preferences", "theme_font_name", names[index])
