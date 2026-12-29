extends RefCounted
## The size that a part of the layout keeps, because the user has locked the size of its panels.

const SizeLock := preload("size_lock.gd")
const NONE := 0
## The part contains the main panel, so it has another size if no other part can change.
const WEAK := 1
const STRONG := 2

## Only used for the axes that have a [member strength].
var length := Vector2.ZERO
var strength := Vector2i.ZERO
var has_main_panel := false
## The axes on which the part only consists of toolbars that are not locked. They have
## a [member length] too, which they only keep if the other part cannot use the space.
var is_bar: Array[bool] = [false, false]
## The smallest size with which all locked panels keep their size.
var minimum_size := Vector2.ZERO


## Locks one axis of a panel.
func lock(axis: int, new_length: float) -> void:
	length[axis] = maxf(new_length, minimum_size[axis])
	minimum_size[axis] = length[axis]
	strength[axis] = STRONG


## Marks an axis of a toolbar that is not locked.
func set_bar(axis: int) -> void:
	length[axis] = minimum_size[axis]
	is_bar[axis] = true


## Returns the strength beside [param other]. Toolbars should not get the space that is left
## because of the locks of other panels.
func get_strength(axis: int, other: SizeLock) -> int:
	if is_bar[axis] and not other.is_bar[axis] and other.strength[axis] != NONE:
		return STRONG
	return strength[axis]


## Adds the space of the control below a column of panels.
func add_bottom(control_size: Vector2, separation: float) -> void:
	length.y += control_size.y + separation
	minimum_size.y += control_size.y + separation
	minimum_size.x = maxf(minimum_size.x, control_size.x)


## Returns the panel with the locked size, if there is enough space.
func fit(rect: Rect2) -> Rect2:
	for axis in 2:
		if strength[axis] != NONE:
			rect.size[axis] = minf(rect.size[axis], length[axis])
	return rect


## Returns what is locked in a split of the layout.
static func combine(first: SizeLock, second: SizeLock, axis: int, separation: float) -> SizeLock:
	var result := SizeLock.new()
	var other := 1 - axis
	result.has_main_panel = first.has_main_panel or second.has_main_panel
	result.minimum_size[axis] = first.minimum_size[axis] + separation + second.minimum_size[axis]
	result.minimum_size[other] = maxf(first.minimum_size[other], second.minimum_size[other])
	result.length[axis] = first.length[axis] + separation + second.length[axis]
	# If one of both can change, it gets all of the space that is left.
	result.strength[axis] = mini(first.get_strength(axis, second), second.get_strength(axis, first))
	result.is_bar[axis] = first.is_bar[axis] and second.is_bar[axis]
	for part: SizeLock in [first, second]:
		if part.strength[other] != NONE:
			result.length[other] = maxf(result.length[other], part.length[other])
			result.strength[other] = WEAK if result.has_main_panel else STRONG
	return result
