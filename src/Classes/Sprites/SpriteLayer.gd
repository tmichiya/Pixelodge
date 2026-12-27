class_name SpriteLayer
extends RefCounted
## A row of a [SpriteClip], that has up to one [SpritePart] per frame, or a group of such rows.

var id := 0  ## Unique in the clip.
var name := ""
var visible := true
var label_color := Color.TRANSPARENT
var parent_id := 0  ## The [member id] of the group that contains this layer, or 0.
var is_group := false
var expanded := true  ## Only for groups.
## If [code]true[/code], empty cells show the last part of the frames before them.
var inherits_parts := false


func duplicate() -> SpriteLayer:
	var layer := SpriteLayer.new()
	layer.id = id
	layer.name = name
	layer.visible = visible
	layer.label_color = label_color
	layer.parent_id = parent_id
	layer.is_group = is_group
	layer.expanded = expanded
	layer.inherits_parts = inherits_parts
	return layer


func serialize() -> Dictionary:
	return {
		"id": id,
		"name": name,
		"visible": visible,
		"label_color": label_color.to_html(),
		"parent": parent_id,
		"is_group": is_group,
		"expanded": expanded,
		"inherits_parts": inherits_parts,
	}


static func deserialize(dict: Dictionary) -> SpriteLayer:
	var layer := SpriteLayer.new()
	layer.id = dict.get("id", 0)
	layer.name = dict.get("name", "")
	layer.visible = dict.get("visible", true)
	layer.label_color = Color(dict.get("label_color", "00000000"))
	layer.parent_id = dict.get("parent", 0)
	layer.is_group = dict.get("is_group", false)
	layer.expanded = dict.get("expanded", true)
	layer.inherits_parts = dict.get("inherits_parts", false)
	return layer
