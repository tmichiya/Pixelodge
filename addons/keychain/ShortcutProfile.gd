class_name ShortcutProfile
extends Resource

const MODIFIER_KEYS: Array[Key] = [KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META]

@export var name := ""
@export var customizable := true
@export var bindings: Dictionary[StringName, Array] = {}
@export var mouse_movement_options: Dictionary[StringName, Dictionary] = {}
## The file of EDGE3 from which the profile has been imported. See [Edge3KeysFile].
@export var edge3_keys := ""


func _init() -> void:
	bindings = bindings.duplicate(true)
	fill_bindings(false)


func fill_bindings(should_save := true) -> void:
	var unnecessary_actions = bindings.duplicate()  # Checks if the profile has any unused actions
	var used_keys := _get_used_keys()
	for action in InputMap.get_actions():
		if not action in bindings:
			# A new action must not take a key that the user already uses for something else.
			bindings[action] = InputMap.action_get_events(action).filter(
				func(event: InputEvent): return event != null and not event.as_text() in used_keys
			)
		unnecessary_actions.erase(action)
	for action in unnecessary_actions:
		bindings.erase(action)
	if should_save:
		save()


func _get_used_keys() -> PackedStringArray:
	var used_keys := PackedStringArray()
	for action in bindings:
		# The keys of Godot's own actions, such as the arrows, are shared with other actions.
		if action.begins_with("ui_"):
			continue
		for event in bindings[action]:
			if event is InputEventKey and event.keycode not in MODIFIER_KEYS:
				used_keys.append(event.as_text())
	return used_keys


func copy_bindings_from(other_profile: ShortcutProfile) -> void:
	bindings = other_profile.bindings.duplicate(true)
	mouse_movement_options = other_profile.mouse_movement_options.duplicate(true)
	save()


func change_action(action_name: String) -> void:
	if not customizable:
		return
	bindings[action_name] = InputMap.action_get_events(action_name)
	save()


func save() -> bool:
	if !customizable:
		return false
	var err := ResourceSaver.save(self, resource_path)
	if err != OK:
		print("Error saving shortcut profile %s. Error code: %s" % [resource_path, err])
		return false
	return true
