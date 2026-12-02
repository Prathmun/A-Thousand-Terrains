extends Node2D
## Draws the fog of war for the faction on screen. Sits above trees and
## buildings and below orcs; the world tells it when to redraw.


func _draw() -> void:
	get_parent().draw_fog(self)
