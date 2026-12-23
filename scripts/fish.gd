extends Sprite2D
## A fish. It swims about at random; once FISH_HUNGRY_SECONDS have passed since
## its last meal it heads for the nearest seaweed it can sense and eats it. Sensing
## none, it wanders and tends toward deep water. After
## FISH_STARVE_SECONDS without a meal it dies. It pales as it starves. It keeps
## off coral unless it is crowded or very hungry.
## Numbers in terrain_settings.gd (Water life).

const S := preload("res://scripts/terrain_settings.gd")
const TEX := preload("res://art/water/fish.png")

var life: Node                              # water_life.gd
var tile: Vector2i
var reef = null                             # the reef it was born at, if any
var hunted := false                         # a crab is after it
var hunger := 0.0                           # seconds since its last meal
var _from: Vector2i
var _progress := 1.0                        # 0 to 1 along the swim from _from to tile
var _pause := 0.0


func setup(l: Node, t: Vector2i) -> void:
	life = l
	tile = t
	_from = t
	texture = TEX
	centered = false
	flip_h = randf() < 0.5
	position = Vector2(tile * life.world.TILE)


func is_hungry() -> bool:
	return hunger >= S.FISH_HUNGRY_SECONDS


## Bold enough to cross coral.
func is_bold() -> bool:
	return hunger >= S.FISH_BOLD_SECONDS or life.coral.has(tile) or life.is_crowded(self)


func _process(delta: float) -> void:
	hunger += delta
	if hunger >= S.FISH_STARVE_SECONDS:
		set_process(false)
		life.on_fish_starved(self)
		return
	var paling := inverse_lerp(S.FISH_HUNGRY_SECONDS, S.FISH_STARVE_SECONDS, hunger)
	modulate = Color.WHITE.lerp(S.FISH_STARVING_TINT, clampf(paling, 0.0, 1.0))
	if _progress < 1.0:
		_progress = minf(1.0, _progress + delta * S.FISH_SPEED)
		position = (Vector2(_from).lerp(Vector2(tile), _progress) * life.world.TILE).round()
		return
	if is_hungry() and life.eat_seaweed(tile):
		hunger = 0.0
	_pause -= delta
	if _pause > 0.0 and not is_hungry():
		return
	_choose_swim()


func _choose_swim() -> void:
	var next := tile
	var bold := is_bold()
	if is_hungry():
		next = life.step_to_seaweed(tile, S.FISH_SENSE, bold)
		if next == tile and randf() < S.FISH_DEEP_DRIFT:
			next = life.step_to_deep(tile, bold)
	if next == tile:
		var options: Array[Vector2i] = []
		for d in life.DIRS:
			if life.can_swim(tile + d, bold) and tile + d != _from:
				options.append(tile + d)
		next = options.pick_random() if not options.is_empty() else (_from if life.can_swim(_from, bold) else tile)
	_pause = randf_range(0.0, S.FISH_PAUSE_MAX)
	if next == tile:
		return
	if next.x != tile.x:
		flip_h = next.x > tile.x            # the art faces left
	_from = tile
	tile = next
	_progress = 0.0
