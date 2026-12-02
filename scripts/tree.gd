extends Sprite2D
## A pine tree on one tile. It has health bars; each broken bar drops a log,
## and the tree is gone when its last bar breaks.

const SPRITES := [
	preload("res://art/trees/pine-1-classic.png"),
	preload("res://art/trees/pine-2-tall.png"),
	preload("res://art/trees/pine-3-tiered.png"),
	preload("res://art/trees/pine-4-wide.png"),
	preload("res://art/trees/pine-5-young.png"),
	preload("res://art/trees/pine-6-snowcap.png"),
]
const YOUNG_INDEX := 4                      # pine-5-young has a single bar
const BARS := 3
const YOUNG_BARS := 1
const HEALTH_PER_BAR := 3
const RESISTANCE := 1                       # subtracted from every hit

var world: Node
var tile: Vector2i
var bars: int
var bar_health: int = HEALTH_PER_BAR


func setup(w: Node, t: Vector2i) -> void:
	world = w
	tile = t
	position = Vector2(tile * world.TILE)
	var i := randi() % SPRITES.size()
	texture = SPRITES[i]
	bars = YOUNG_BARS if i == YOUNG_INDEX else BARS


## Take a hit. Damage minus resistance comes off the current bar.
func hit(damage: int) -> void:
	if bars <= 0:
		return
	bar_health -= maxi(0, damage - RESISTANCE)
	_flash()
	if bar_health <= 0:
		bars -= 1
		bar_health = HEALTH_PER_BAR
		world.drop_log_near(tile)
		if bars <= 0:
			world.remove_tree(self)


func _flash() -> void:
	modulate = Color(1.8, 1.8, 1.8)
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color.WHITE, 0.12)
