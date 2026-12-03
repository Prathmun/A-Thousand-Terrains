extends Node2D
## A 1px health bar along the bottom row of a one-tile thing (orc or tree):
## current health in red, missing health in dark red. Always shown. The
## owner calls queue_redraw() when its health changes.

const WIDTH := 6.0
const ROW := 7.0                            # bottom pixel row of the 8px tile

var owner_node: Node


func _draw() -> void:
	var frac: float = owner_node.health_fraction()
	var left: float = (owner_node.world.TILE - WIDTH) / 2.0
	draw_rect(Rect2(left, ROW, WIDTH, 1), owner_node.world.HEALTH_MISSING_COLOR)
	draw_rect(Rect2(left, ROW, WIDTH * frac, 1), owner_node.world.HEALTH_COLOR)
