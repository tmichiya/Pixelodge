class_name AnimationTag
extends RefCounted
## A class for frame tag properties
##
## A tag indicates an animation of your sprite. Using several tags you can organize different
## animations of your sprite.[br]
## Here is an example of how a new tag may be created ([b]without[/b] any undo-redo functionality)
##[codeblock]
##func create_tag(tag_name: StringName, color: Color, from: int, to: int):
##    var tags_list = Global.current_project.animation_tags.duplicate()
##    var new_tag = AnimationTag.new(tag_name, color, from, to)
##    tags_list.append(new_tag)
##    # now make it the new animation_tags (so that the setter is called to update UI)
##    Global.current_project.animation_tags = tags_list
## [/codeblock]
## Here is an example of how a new tag may be created ([b]with[/b] undo-redo functionality)
## [codeblock]
##func create_tag(tag_name: StringName, color: Color, from: int, to: int):
##    var new_animation_tags: Array[AnimationTag] = []
##    # Loop through the tags to create new classes for them, so that they won't be the same
##    # as Global.current_project.animation_tags's classes. Needed for undo/redo to work properly.
##    for tag in Global.current_project.animation_tags:
##        new_animation_tags.append(tag.duplicate())
##
##    new_animation_tags.append(AnimationTag.new(tag_name, color, from, to))
##
##    # Handle Undo/Redo
##    Global.current_project.undo_redo.create_action("Adding a Tag")
##    Global.current_project.undo_redo.add_do_method(Global.general_redo)
##    Global.current_project.undo_redo.add_undo_method(Global.general_undo)
##    Global.current_project.undo_redo.add_do_property(
##        Global.current_project, "animation_tags", new_animation_tags
##    )
##    Global.current_project.undo_redo.add_undo_property(
##        Global.current_project, "animation_tags", Global.current_project.animation_tags
##    )
##    Global.current_project.undo_redo.commit_action()
## [/codeblock]

const CEL_SEPARATION := 0

var name: String  ## Name of tag
var color: Color  ## Color of tag
var from: int  ## First frame number in the tag (first frame in timeline is numbered 1)
var to: int  ## First frame number in the tag (first frame in timeline is numbered 1)
var play_order := Motion.PlayOrder.FORWARD
## How often the frames are played. Going back in a ping-pong animation counts as another time.
## If it is 0, the tag is repeated until the animation is stopped,
## but only when it starts playing from inside of the tag.
var repeat := 1
var user_data := ""  ## User defined data, set in the tag properties.


## Class Constructor (used as [code]AnimationTag.new(name, color, from, to)[/code])
func _init(_name: String, _color: Color, _from: int, _to: int) -> void:
	name = _name
	color = _color
	from = _from
	to = _to


func serialize() -> Dictionary:
	var dict := {"name": name, "color": color.to_html(), "from": from, "to": to}
	if not user_data.is_empty():
		dict["user_data"] = user_data
	if changes_playback():
		dict["play_order"] = play_order
		dict["repeat"] = repeat
	return dict


## Sets the properties that are not part of the constructor.
func deserialize(dict: Dictionary) -> void:
	user_data = dict.get("user_data", "")
	play_order = (
		clampi(dict.get("play_order", 0), 0, Motion.PlayOrder.size() - 1) as Motion.PlayOrder
	)
	repeat = maxi(dict.get("repeat", 1), 0)


func duplicate() -> AnimationTag:
	var new_tag := AnimationTag.new(name, color, from, to)
	new_tag.play_order = play_order
	new_tag.repeat = repeat
	new_tag.user_data = user_data
	return new_tag


## Returns a tag with the same properties for other frames.
func duplicate_to(new_from: int, new_to: int) -> AnimationTag:
	var new_tag := duplicate()
	new_tag.from = new_from
	new_tag.to = new_to
	return new_tag


## Returns [code]false[/code] if the frames are played once from the first to the last one,
## as if there was no tag.
func changes_playback() -> bool:
	return play_order != Motion.PlayOrder.FORWARD or repeat != 1


func get_size() -> int:
	return to - from + 1


func has_frame(index: int) -> bool:
	return from <= (index + 1) and (index + 1) <= to


func frames_array() -> Array:
	return range(from - 1, to)


func get_position() -> Vector2:
	var tag_base_size: int = Global.animation_timeline.cel_size + CEL_SEPARATION
	var first_frame := Global.current_project.get_motion_range().x
	return Vector2((from - 1 - first_frame) * tag_base_size + 1, 1)


func get_minimum_size() -> int:
	var tag_base_size: int = Global.animation_timeline.cel_size + CEL_SEPARATION
	return get_size() * tag_base_size - 8
