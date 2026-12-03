extends Sprite2D
## An orc. Each turn it does the first thing on this list that it can:
##   1. fight an enemy orc or building next to it
##   2. build: work on (or walk to) one of its faction's construction sites
##   3. gather: carry its log to the main flag, pick up a log, slam a tree
##   4. seek a fight inside its territory, enemy buildings first
##   5. wander
## It only targets what is in its faction's current sight, never leaves its own territory,
## and re-plans its path every step.

const STEP_TIME := 0.25                     # seconds to slide one tile
const PAUSE_MIN := 0.4                      # idle time between wander steps, seconds
const PAUSE_MAX := 1.6
const TASK_PAUSE := 0.05                    # gap between steps while working
const SLAM_IN := 0.12                       # lunge toward the target
const SLAM_OUT := 0.18                      # step back
const SLAM_REST := 0.35                     # wait before the next slam
const SLAM_REACH := 4.0                     # pixels moved toward the target on a slam
const DROP_PAUSE := 0.3                     # pause after picking up / delivering a log
const WORK_TICK := 0.5                      # seconds per build tick; each tick adds that much work

const MAX_HEALTH := 2
const DAMAGE := 2
const RESISTANCE := 0

const LogTexture := preload("res://art/logs/log-B-cut-end.png")
const ColorKey := preload("res://shaders/color_key.tres")

var world: Node
var faction: RefCounted
var tile: Vector2i
var health: int = MAX_HEALTH
var alive := true
var carrying := false
var carried: Sprite2D
var _moving_to = null
var health_bar: Node2D


func health_fraction() -> float:
	return float(health) / MAX_HEALTH


func setup(w: Node, f: RefCounted, start: Vector2i) -> void:
	world = w
	faction = f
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
	# Faction mark: a 2x2 dot of the faction colour on the orc's shoulder.
	var mark := ColorRect.new()
	mark.color = f.color
	mark.size = Vector2(2, 2)
	mark.position = Vector2(6, 0)
	add_child(mark)
	health_bar = Node2D.new()
	health_bar.set_script(preload("res://scripts/health_bar.gd"))
	health_bar.owner_node = self
	add_child(health_bar)
	_think()


func _think() -> void:
	while alive:
		await _turn()
	queue_free()


func _turn() -> void:
	var f = faction
	# Land can shrink when an expansion flag falls: walk back inside first.
	if not f.territory.has(tile):
		if not await _step_toward(f.territory, true):
			await _wait(0.3)
		return
	# 1. Fight whatever enemy is next to us.
	var foe = world.adjacent_enemy_orc(self)
	if foe != null:
		await _slam(foe.tile, foe)
		return
	var enemy_b = world.adjacent_building(self, false, false)
	if enemy_b != null:
		await _slam(_neighbour_in(enemy_b), enemy_b)
		return
	# 2. Build.
	var site = world.adjacent_building(self, true, true)
	if site != null:
		await _work(site)
		return
	if f.has_site() and await _step_toward(world.side_tiles(f, world.site_tiles(f))):
		return
	# 3. Gather.
	if carrying:
		if world.is_next_to_main(f, tile):
			_set_carrying(false)
			world.deliver_log(f)
			await _wait(DROP_PAUSE)
			return
		if await _step_toward(world.side_tiles(f, f.main_flag.tiles())):
			return
	else:
		if world.ground_logs.has(tile):
			world.take_log(tile)
			_set_carrying(true)
			await _wait(DROP_PAUSE)
			return
		if await _step_toward(world.known_logs(f)):
			return
		var tree = world.harvestable_tree_next_to(self)
		if tree != null:
			await _slam(tree.tile, tree)
			return
		if await _step_toward(world.side_tiles(f, world.harvest_trees(f))):
			return
	# 4. Seek a fight inside our land: buildings first, then orcs.
	if await _step_toward(world.side_tiles(f, world.enemy_building_tiles(f))):
		return
	if await _step_toward(world.side_tiles(f, world.enemy_orc_tiles(f))):
		return
	# 5. Wander.
	await _wander()


## One step along the shortest path to any goal tile. False if none is
## reachable right now. `anywhere` lets the path cross land outside the territory.
func _step_toward(goals: Dictionary, anywhere := false) -> bool:
	if goals.is_empty():
		return false
	var next: Vector2i = world.next_step(null if anywhere else faction, tile, goals)
	if next == tile:
		return false
	await _move_to(next)
	await _wait(TASK_PAUSE)
	return true


func _neighbour_in(b: Node) -> Vector2i:
	for d in world.DIRS:
		if b.has_tile(tile + d):
			return tile + d
	return tile


## Lunge at a target on the next tile and hit it (tree, orc or building).
func _slam(target_tile: Vector2i, target: Object) -> void:
	var dir := Vector2(target_tile - tile)
	if dir.x != 0:
		flip_h = dir.x < 0
	var home := Vector2(tile * world.TILE)
	var tw := create_tween()
	tw.tween_property(self, "position", home + dir * SLAM_REACH, SLAM_IN)
	await tw.finished
	if not alive:
		return
	if is_instance_valid(target):
		if target.has_method("take_hit"):
			target.take_hit(DAMAGE)
		elif target.bars > 0:
			target.hit(DAMAGE)
	tw = create_tween()
	tw.tween_property(self, "position", home, SLAM_OUT)
	await tw.finished
	await _wait(SLAM_REST)


func _work(site: Node) -> void:
	await _wait(WORK_TICK)
	if alive and is_instance_valid(site) and not site.dead:
		site.work(WORK_TICK)


func take_hit(damage: int) -> void:
	if not alive:
		return
	health -= maxi(0, damage - RESISTANCE)
	health_bar.queue_redraw()
	if health <= 0:
		die()


## Dies at once: frees its tiles, drops any log it carried, leaves a corpse.
## The node itself is freed when its current action finishes.
func die() -> void:
	if not alive:
		return
	alive = false
	visible = false
	world.release(tile, self)
	if _moving_to != null:
		world.release(_moving_to, self)
	if carrying:
		_set_carrying(false)
		world.drop_log_near(tile, true)
	world.on_orc_died(self)


func _wander() -> void:
	await _wait(randf_range(PAUSE_MIN, PAUSE_MAX))
	if not alive:
		return
	var options: Array[Vector2i] = []
	for d in world.DIRS:
		if world.can_enter(faction, tile + d):
			options.append(tile + d)
	if not options.is_empty():
		await _move_to(options.pick_random())


func _move_to(next: Vector2i) -> void:
	if not alive:
		return
	if next.x != tile.x:
		flip_h = next.x < tile.x
	world.claim(next, self)
	_moving_to = next
	var tw := create_tween()
	tw.tween_property(self, "position", Vector2(next * world.TILE), STEP_TIME)
	await tw.finished
	_moving_to = null
	if not alive:
		return
	world.release(tile, self)
	tile = next


func _set_carrying(on: bool) -> void:
	carrying = on
	carried.visible = on


func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout
