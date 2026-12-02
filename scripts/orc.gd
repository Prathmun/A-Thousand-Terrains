extends Sprite2D
## An orc. Each turn it picks one thing to do, in priority order:
## carry a log to the flag (or pick up a dropped one), else slam the nearest
## tree, else wander. Paths are re-planned every step, one tile at a time.

const STEP_TIME := 0.25                     # seconds to slide one tile
const PAUSE_MIN := 0.4                      # idle time between wander steps, seconds
const PAUSE_MAX := 1.6
const TASK_PAUSE := 0.05                    # gap between steps while working
const SLAM_IN := 0.12                       # lunge toward the tree
const SLAM_OUT := 0.18                      # step back
const SLAM_REST := 0.35                     # wait before the next slam
const SLAM_REACH := 4.0                     # pixels moved toward the tree on a slam
const DROP_PAUSE := 0.3                     # pause after picking up / delivering a log

const MAX_HEALTH := 2
const DAMAGE := 2

const LogTexture := preload("res://art/logs/log-B-cut-end.png")
const ColorKey := preload("res://shaders/color_key.tres")

var world: Node
var tile: Vector2i
var health: int = MAX_HEALTH                # stored for later milestones; nothing hurts orcs yet
var carrying := false
var carried: Sprite2D


func setup(w: Node, start: Vector2i) -> void:
	world = w
	tile = start
	world.claim(tile, self)
	position = Vector2(tile * world.TILE)
	carried = Sprite2D.new()
	carried.texture = LogTexture
	carried.material = ColorKey
	carried.centered = false
	carried.position = Vector2(0, -5)        # held up over the orc's head
	carried.visible = false
	add_child(carried)
	_think()


func _think() -> void:
	while is_inside_tree():
		if carrying:
			await _deliver()
			continue
		if world.ground_logs.has(tile):
			world.take_log(tile)
			_set_carrying(true)
			await _wait(DROP_PAUSE)
			continue
		if not world.ground_logs.is_empty():
			if await _step_toward(world.ground_logs):
				continue
		var tree: Node = world.tree_next_to(tile)
		if tree != null:
			await _slam(tree)
			continue
		if not world.trees.is_empty():
			if await _step_toward(world.tree_side_tiles()):
				continue
		await _wander()


func _deliver() -> void:
	if world.is_next_to_flag(tile):
		_set_carrying(false)
		world.add_logs(1)
		await _wait(DROP_PAUSE)
	elif not await _step_toward(world.flag_side_tiles()):
		await _wander()


## Take one step along the shortest path to any goal tile. Returns false if
## no goal is reachable right now.
func _step_toward(goals: Dictionary) -> bool:
	var next: Vector2i = world.next_step(tile, goals)
	if next == tile:
		return false
	await _move_to(next)
	await _wait(TASK_PAUSE)
	return true


func _slam(tree: Node) -> void:
	var dir := Vector2(tree.tile - tile)
	if dir.x != 0:
		flip_h = dir.x < 0
	var home := Vector2(tile * world.TILE)
	var tw := create_tween()
	tw.tween_property(self, "position", home + dir * SLAM_REACH, SLAM_IN)
	await tw.finished
	if is_instance_valid(tree) and tree.bars > 0:
		tree.hit(DAMAGE)
	tw = create_tween()
	tw.tween_property(self, "position", home, SLAM_OUT)
	await tw.finished
	await _wait(SLAM_REST)


func _wander() -> void:
	await _wait(randf_range(PAUSE_MIN, PAUSE_MAX))
	var options: Array[Vector2i] = []
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if world.can_enter(tile + d):
			options.append(tile + d)
	if not options.is_empty():
		await _move_to(options.pick_random())


func _move_to(next: Vector2i) -> void:
	if next.x != tile.x:
		flip_h = next.x < tile.x
	world.claim(next, self)
	var tw := create_tween()
	tw.tween_property(self, "position", Vector2(next * world.TILE), STEP_TIME)
	await tw.finished
	world.release(tile, self)
	tile = next


func _set_carrying(on: bool) -> void:
	carrying = on
	carried.visible = on


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout
