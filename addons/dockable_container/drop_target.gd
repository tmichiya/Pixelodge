extends RefCounted
## The place where a dragged panel would be dropped.

enum Kind { HOME, TAB, SPLIT, WINDOW }

## A panel can be placed beside another one near the edges, in this part of its size.
const EDGE_RATIO := 0.25
const MAX_EDGE_SIZE := 64.0

var kind: Kind
var rect: Rect2
var leaf: DockableLayoutPanel
var margin := -1


func _init(new_kind: Kind, new_rect: Rect2, new_leaf: DockableLayoutPanel = null) -> void:
	kind = new_kind
	rect = new_rect
	leaf = new_leaf


## Returns the side of [param area] that is near [param point], as a value of
## the margins of [method DockableLayout.split_leaf_with_node], or -1.
static func find_edge(area: Rect2, point: Vector2) -> int:
	var edge_size := (area.size * EDGE_RATIO).minf(MAX_EDGE_SIZE)
	var distances: Array[float] = [
		(point.x - area.position.x) / edge_size.x,
		(area.end.x - point.x) / edge_size.x,
		(point.y - area.position.y) / edge_size.y,
		(area.end.y - point.y) / edge_size.y,
	]
	var nearest: float = distances.min()
	return distances.find(nearest) if nearest < 1.0 else -1


## Returns the half of [param area] on the side given by [method find_edge].
static func get_half(area: Rect2, edge: int) -> Rect2:
	var is_horizontal := edge < 2
	var half := area.size * (Vector2(0.5, 1) if is_horizontal else Vector2(1, 0.5))
	var offset := area.size - half if edge % 2 == 1 else Vector2.ZERO
	return Rect2(area.position + offset, half)
