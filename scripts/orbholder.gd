extends Node2D
## An orbholder. It rests at its orb, then runs: launched outward along a
## spiral around the orb, bent toward things it hates when they are in range.
## Perfectly smooth ground speeds it up without limit; rougher ground slows
## it to a stop. Running into something (anything but orbholders and their
## things) stops it and deals HIT_DAMAGE. On stopping it earns momentum from
## the speed it gained since launch (launching earns nothing), does 1 to 3 tasks (slam something destroyable next to
## it, else spend momentum smoothing the ground around it), then walks home
## and delivers the rest to the orb. If it dies, what it carries is dropped.
## Positions are in tiles (continuous). Numbers in terrain_settings.gd.

const S := preload("res://scripts/terrain_settings.gd")
const TEX := preload("res://art/stock/kenney-micro-roguelike-1.2/Tiles/Colored/tile_0013.png")
const SPARK := preload("res://art/stock/kenney-micro-roguelike-1.2/Tiles/Colored/tile_0116.png")
const ColorKey := preload("res://shaders/color_key.tres")

enum State { REST, RUN, TASK, HOME }
const STATE_NAMES := ["rest", "run", "task", "home"]

var world: Node
var orb: Node
var pos := Vector2.ZERO                     # tile units
var tile: Vector2i:                         # the tile it is over, for orcs that attack it
	get:
		return Vector2i(pos.floor())
var state := State.REST
var alive := true
var health: int = S.ORBHOLDER_HEALTH
var speed := 0.0
var top_speed := 0.0
var carried := 0.0                          # momentum carried
var spin := 1.0                             # which way its spiral turns
var tasks_left := 0
var runs := 0
var _timer := 0.0
var _path: Array = []
var _sprite := Sprite2D.new()
var _spark := Sprite2D.new()


func setup(w: Node, o: Node) -> void:
	world = w
	orb = o
	pos = orb.centre()
	spin = 1.0 if randf() < 0.5 else -1.0
	_sprite.texture = TEX
	_sprite.material = ColorKey
	_sprite.position = Vector2(-4, -4)
	add_child(_sprite)
	_spark.texture = SPARK
	_spark.material = ColorKey
	_spark.position = Vector2(-4, -10)
	_spark.visible = false
	add_child(_spark)
	_timer = randf() * S.REST_SECONDS
	position = pos * world.TILE


func health_fraction() -> float:
	return float(health) / S.ORBHOLDER_HEALTH


func _process(delta: float) -> void:
	if not alive:
		return
	match state:
		State.REST:
			_timer -= delta
			if _timer <= 0.0:
				_launch()
		State.RUN:
			_run(delta)
		State.TASK:
			_timer -= delta
			if _timer <= 0.0:
				_do_task()
		State.HOME:
			_walk_home(delta)
	position = pos * world.TILE
	_spark.visible = carried > 0.0


# --- Running -------------------------------------------------------------

func _launch() -> void:
	state = State.RUN
	runs += 1
	pos = orb.centre() + Vector2.from_angle(randf() * TAU) * 0.5
	speed = S.LAUNCH_SPEED
	top_speed = speed


## Outward along an Archimedean spiral around the orb, SPIRAL_GAP tiles per turn.
func _spiral_heading() -> Vector2:
	var d: Vector2 = pos - orb.centre()
	var r := d.length()
	if r < 0.01:
		return Vector2.RIGHT
	var ur := d / r
	var ut := Vector2(-ur.y, ur.x) * spin
	return (ut * r + ur * S.SPIRAL_GAP / TAU).normalized()


func _run(delta: float) -> void:
	var heading := _spiral_heading()
	var target = world.aggro_target(pos)
	if target != null:
		heading = (heading + ((target as Vector2) - pos).normalized() * S.AGGRO_PULL).normalized()
	var s: float = world.smoothness_at(Vector2i(pos.floor()))
	if s >= 1.0 - 1e-4:
		speed += S.SMOOTH_ACCEL * delta
	else:
		speed -= S.ROUGH_DRAG * (1.0 - s) * delta
	if speed <= 0.0:
		speed = 0.0
		_stop()
		return
	top_speed = maxf(top_speed, speed)
	var left := speed * delta
	while left > 0.0:
		var step := minf(left, 0.25)
		left -= step
		var next := pos + heading * step
		var nt := Vector2i(next.floor())
		if nt != Vector2i(pos.floor()):
			if world.stops_orbholder(nt):           # map edge or water
				_stop()
				return
			var thing = world.thing_at(nt)
			if thing != null:
				world.orbholder_hits(self, thing, S.HIT_DAMAGE)
				_stop()
				return
		pos = next


func _stop() -> void:
	if not alive:
		return
	carried += (top_speed - S.LAUNCH_SPEED) * S.MOMENTUM_PER_SPEED
	world.note_run(top_speed)
	speed = 0.0
	state = State.TASK
	tasks_left = randi_range(S.TASKS_MIN, S.TASKS_MAX)
	_timer = S.TASK_SECONDS


# --- Tasks and home ------------------------------------------------------

func _do_task() -> void:
	var here := Vector2i(pos.floor())
	var thing = world.destroyable_near(here)
	if thing != null:
		world.orbholder_hits(self, thing, S.SLAM_DAMAGE)
	elif carried >= S.SMOOTH_COST:
		carried -= S.SMOOTH_COST
		world.smooth_around(pos, S.SMOOTH_RADIUS, S.SMOOTH_STEP)
	if not alive:
		return
	tasks_left -= 1
	if tasks_left > 0:
		_timer = S.TASK_SECONDS
		return
	state = State.HOME
	_path = world.path_home(here, orb.tile)


func _walk_home(delta: float) -> void:
	var left := S.WALK_SPEED * delta
	while left > 0.0:
		var goal: Vector2 = (Vector2(_path[0]) + Vector2(0.5, 0.5)) if not _path.is_empty() else orb.centre()
		var d := goal - pos
		if d.length() <= left:
			pos = goal
			left -= d.length()
			if _path.is_empty():
				orb.deposit(carried)
				carried = 0.0
				state = State.REST
				_timer = S.REST_SECONDS
				return
			_path.pop_front()
		else:
			pos += d.normalized() * left
			left = 0.0


# --- Damage --------------------------------------------------------------

func take_hit(damage: int) -> void:
	if not alive:
		return
	health -= damage
	modulate = Color(1.8, 1.8, 1.8)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.12)
	queue_redraw()
	if health <= 0:
		die()


func die() -> void:
	if not alive:
		return
	alive = false
	if carried > 0.0:
		world.drop_momentum(pos, carried)
		carried = 0.0
	orb.on_orbholder_died(self)
	world.on_orbholder_died(self)
	queue_free()


func _draw() -> void:
	var w := 6.0
	draw_rect(Rect2(-w / 2.0, 3, w, 1), world.HEALTH_MISSING_COLOR)
	draw_rect(Rect2(-w / 2.0, 3, w * health_fraction(), 1), world.HEALTH_COLOR)
