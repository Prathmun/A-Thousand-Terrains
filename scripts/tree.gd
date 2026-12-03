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
var max_bars: int
var health_bar := Node2D.new()


func setup(w: Node, t: Vector2i) -> void:
	world = w
	tile = t
	position = Vector2(tile * world.TILE)
	var i := randi() % SPRITES.size()
	texture = SPRITES[i]
	bars = YOUNG_BARS if i == YOUNG_INDEX else BARS
	max_bars = bars
	health_bar.set_script(preload("res://scripts/health_bar.gd"))
	health_bar.owner_node = self
	add_child(health_bar)


## Remaining health over full health, across all bars.
func health_fraction() -> float:
	var total := max_bars * HEALTH_PER_BAR
	return float((bars - 1) * HEALTH_PER_BAR + bar_health) / total if bars > 0 else 0.0


## Take a hit. Damage minus resistance comes off the current bar.
func hit(damage: int) -> void:
	if bars <= 0:
		return
	bar_health -= maxi(0, damage - RESISTANCE)
	_flash()
	health_bar.queue_redraw()
	if bar_health <= 0:
		bars -= 1
		bar_health = HEALTH_PER_BAR
		health_bar.queue_redraw()
		world.drop_log_near(tile)
		if bars <= 0:
			world.remove_tree(self)


func _flash() -> void:
	modulate = Color(1.8, 1.8, 1.8)
	var tw := create_tween()
	tw.tween_property(self, "modulate", Color.WHITE, 0.12)
