extends Node2D
## Seaweed, fish and fish corpses (milestone 8). Seaweed grows on any water, more
## often in the shallows. Fish spawn on a timer wherever a 2x2 block of water is
## open, with no cap: only starving kills them for now. A dead fish lies where it
## died and decays through CORPSE_STAGES before it is gone.
## Numbers in terrain_settings.gd (Water life).

const S := preload("res://scripts/terrain_settings.gd")
const FishScript := preload("res://scripts/fish.gd")
const SEAWEED := preload("res://art/water/seaweed.png")
const CORPSE_STAGES := [
	preload("res://art/water/fish-dead-1.png"),
	preload("res://art/water/fish-dead-2.png"),
	preload("res://art/water/fish-dead-3.png"),
]
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var world: Node
var seaweed: Dictionary = {}                # Vector2i -> Sprite2D, one per tile
var fish: Array = []
var corpses := 0
var starved := 0                            # fish that have starved, all told
var spawned := 0
var eaten := 0
var _shallow: Array[Vector2i] = []
var _deep: Array[Vector2i] = []
var _open_water: Array[Vector2i] = []       # top-left tiles of 2x2 blocks of water
var _weed_layer := Node2D.new()
var _corpse_layer := Node2D.new()
var _fish_layer := Node2D.new()


func setup(w: Node) -> void:
	world = w
	for layer in [_weed_layer, _corpse_layer, _fish_layer]:
		add_child(layer)
	var size: Vector2i = world.map_size
	for y in size.y:
		for x in size.x:
			var t := Vector2i(x, y)
			if not world.is_water(t):
				continue
			if world.map.shallow[y * size.x + x]:
				_shallow.append(t)
			else:
				_deep.append(t)
			if world.is_water(t + Vector2i(1, 0)) and world.is_water(t + Vector2i(0, 1)) and world.is_water(t + Vector2i(1, 1)):
				_open_water.append(t)
	world._add_timer(S.SEAWEED_SPAWN_SECONDS, _grow_seaweed)
	world._add_timer(S.FISH_SPAWN_SECONDS, _spawn_fish)


# --- Seaweed ---------------------------------------------------------------

## One new seaweed on a free tile; a shallow tile is SEAWEED_SHALLOW_WEIGHT times
## as likely to get it as a deep one.
func _grow_seaweed() -> void:
	var shallow_share: float = _shallow.size() * S.SEAWEED_SHALLOW_WEIGHT
	var total := shallow_share + _deep.size()
	if total <= 0.0:
		return
	for attempt in 20:                      # a full patch just means trying elsewhere
		var t: Vector2i = (_shallow if randf() * total < shallow_share else _deep).pick_random()
		if seaweed.has(t):
			continue
		seaweed[t] = _put(_weed_layer, SEAWEED, t)
		return


func eat_seaweed(t: Vector2i) -> bool:
	if not seaweed.has(t):
		return false
	seaweed[t].queue_free()
	seaweed.erase(t)
	eaten += 1
	return true


# --- Fish ------------------------------------------------------------------

func _spawn_fish() -> void:
	if _open_water.is_empty():
		return
	var f := Sprite2D.new()
	f.set_script(FishScript)
	_fish_layer.add_child(f)
	f.setup(self, _open_water.pick_random() + Vector2i(randi() % 2, randi() % 2))
	fish.append(f)
	spawned += 1


## The next tile on a shortest swim from `from` to the nearest seaweed within
## `reach` tiles of swimming; `from` itself if there is none.
func step_to_seaweed(from: Vector2i, reach: int) -> Vector2i:
	if seaweed.has(from):
		return from
	var came := {from: from}
	var steps := {from: 0}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		if steps[cur] >= reach:
			break
		for d in DIRS:
			var n := cur + d
			if came.has(n) or not world.is_water(n):
				continue
			came[n] = cur
			steps[n] = steps[cur] + 1
			if seaweed.has(n):
				while came[n] != from:
					n = came[n]
				return n
			queue.append(n)
	return from


func on_fish_starved(f: Node) -> void:
	starved += 1
	fish.erase(f)
	_leave_corpse(f.position, f.flip_h)
	f.queue_free()


# --- Corpses ---------------------------------------------------------------

func _leave_corpse(p: Vector2, flipped: bool) -> void:
	var c := Sprite2D.new()
	c.centered = false
	c.position = p.round()
	c.flip_h = flipped
	c.texture = CORPSE_STAGES[0]
	_corpse_layer.add_child(c)
	corpses += 1
	var tw := c.create_tween()
	for k in range(1, CORPSE_STAGES.size()):
		tw.tween_interval(S.CORPSE_STAGE_SECONDS)
		tw.tween_callback(c.set_texture.bind(CORPSE_STAGES[k]))
	tw.tween_interval(S.CORPSE_STAGE_SECONDS)
	tw.tween_callback(func():
		corpses -= 1
		c.queue_free())


func _put(layer: Node2D, tex: Texture2D, t: Vector2i) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = Vector2(t * world.TILE)
	layer.add_child(s)
	return s
