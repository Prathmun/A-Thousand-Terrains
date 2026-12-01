extends Sprite2D
## An orc that wanders one tile at a time, staying on the world's walkable tiles.

const STEP_TIME := 0.25                     # seconds to slide one tile
const PAUSE_MIN := 0.4                      # idle time between steps, seconds
const PAUSE_MAX := 1.6

var world: Node
var tile: Vector2i


func setup(w: Node, start: Vector2i) -> void:
	world = w
	tile = start
	world.claim(tile, self)
	position = Vector2(tile * world.TILE)
	_wander()


func _wander() -> void:
	while is_inside_tree():
		await get_tree().create_timer(randf_range(PAUSE_MIN, PAUSE_MAX)).timeout
		var options: Array[Vector2i] = []
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if world.can_enter(tile + d):
				options.append(tile + d)
		if options.is_empty():
			continue
		var next: Vector2i = options.pick_random()
		if next.x != tile.x:
			flip_h = next.x < tile.x
		world.claim(next, self)
		var tw := create_tween()
		tw.tween_property(self, "position", Vector2(next * world.TILE), STEP_TIME)
		await tw.finished
		world.release(tile, self)
		tile = next
