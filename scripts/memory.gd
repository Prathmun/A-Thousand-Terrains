extends Node2D
## Draws the last-known state (trees, logs, enemy buildings) of ground the
## faction on screen has seen before but cannot see right now. Sits below
## the fog, which shades it.


func _draw() -> void:
	get_parent().draw_memory(self)
