class_name MenuActions
## The shortcuts of the menu items that do the same as the ones of EDGE3.

## The names of the actions of each group. Their default keys are in the project settings.
const ACTIONS: Dictionary[String, Array] = {
	"File menu":
	[
		&"save_file_copy",
		&"save_all_files",
		&"close_all_projects",
		&"show_in_file_manager",
		&"copy_file_path",
		&"duplicate_file",
		&"export_assets",
		&"import_spritesheet",
		&"import_image_sequence",
	],
	"Edit menu":
	[
		&"copy_merged",
		&"paste_color_indices",
		&"paste_in_new_layer",
		&"paste_in_new_window",
		&"paste_in_new_asset",
		&"fill_with_color",
		&"dithering_increment",
		&"dithering_decrement",
		&"dithering_mix_colors",
		&"cycle_tools_1",
		&"cycle_tools_2",
		&"cycle_tools_3",
		&"cycle_tools_4",
	],
	"Select menu":
	[
		&"copy_selection",
		&"paste_selection",
		&"load_selection",
		&"save_selection",
	],
	"Timeline":
	[
		&"add_empty_frame",
		&"copy_layer",
		&"paste_layer",
		&"select_above_no_loop",
		&"select_below_no_loop",
		&"select_above_hidden",
		&"select_below_hidden",
		&"select_layer_from_cursor",
		&"toggle_auto_select_layer",
		&"play_once",
		&"include_frame_in_animation",
	],
	"View menu":
	[
		&"show_layer_directly",
		&"check_lower_layers",
		&"scroll_unit_up",
		&"scroll_unit_down",
		&"scroll_unit_left",
		&"scroll_unit_right",
	],
	"Image menu":
	[
		&"rotate_canvas_right",
		&"rotate_canvas_left",
		&"rotate_canvas_180",
		&"rotate_image_right",
		&"rotate_image_left",
		&"scale_selection",
		&"double_image_size",
		&"halve_image_size",
		&"flip_image_horizontally",
		&"flip_image_vertically",
		&"unify_hue",
		&"adjust_rgb",
		&"levels",
		&"grayscale",
		&"swap_red_blue",
		&"swap_red_green",
		&"swap_green_blue",
		&"replace_color",
		&"replace_colors",
		&"shift_image_up",
		&"shift_image_down",
		&"shift_image_left",
		&"shift_image_right",
		&"cyclic_shift_image_up",
		&"cyclic_shift_image_down",
		&"cyclic_shift_image_left",
		&"cyclic_shift_image_right",
		&"move_image_up",
		&"move_image_down",
		&"move_image_left",
		&"move_image_right",
	],
}


## Adds the actions to the ones that can be changed in the preferences.
static func register() -> void:
	for group in ACTIONS:
		for action: StringName in ACTIONS[group]:
			Keychain.actions[action] = Keychain.InputAction.new("", group, true)
