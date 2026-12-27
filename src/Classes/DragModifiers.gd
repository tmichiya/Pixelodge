class_name DragModifiers
## The keys that change what happens when frames, cels or layers are dropped in the timeline.


## The dragged items stay where they are, and their copies are inserted.
static func is_duplicating() -> bool:
	return Input.is_action_pressed(&"drag_duplicate")


## The copies share the images of the original cels. Only has an effect while duplicating.
static func is_sharing() -> bool:
	return is_duplicating() and Input.is_action_pressed(&"drag_duplicate_linked")


## The dragged items and those they are dropped on change places.
static func is_swapping() -> bool:
	return Input.is_action_pressed(&"drag_swap") and not is_duplicating()
