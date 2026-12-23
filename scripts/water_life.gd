extends Node2D
## Seaweed, fish and fish corpses (milestone 8). Seaweed grows on any water, more
## often in the shallows. Fish spawn on a timer wherever a 2x2 block of water is
## open, with no cap: only starving kills them for now. A dead fish lies where it
## died and decays through CORPSE_STAGES before it is gone.
## Milestone 9: enough corpses in one body of water call crab people (crab.gd), who
## build reefs (reef.gd) of coral (coral.gd). A reef makes extra seaweed and fish.
## Numbers in terrain_settings.gd (Water life, Crab people).

const S := preload("res://scripts/terrain_settings.gd")
const FishScript := preload("res://scripts/fish.gd")
const CrabScript := preload("res://scripts/crab.gd")
const ReefScript := preload("res://scripts/reef.gd")
const CoralScript := preload("res://scripts/coral.gd")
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
var starved_deep := 0                       # of those, how many died in deep water
var spawned := 0
var eaten := 0
var _shallow: Array[Vector2i] = []
var _deep: Array[Vector2i] = []
var _open_water: Array[Vector2i] = []       # top-left tiles of 2x2 blocks of water
var _to_deep: Dictionary = {}               # water tile -> tiles of swimming to the nearest deep water
var coral: Node2D                           # coral.gd
var reefs: Array = []
var crabs: Array = []
var arrivals := 0                           # times corpses have called crabs
var reef_fish := 0                          # fish born at reefs
var culled := 0                             # fish crabs ate at their reef
var strays_caught := 0                      # fish crabs ate out in deep water
var _bodies := PackedInt32Array()           # per tile: which connected body of water, or -1
var _swim := AStarGrid2D.new()
var _corpse_list: Array = []                # corpse sprites; meta: tile, claimed, decay
var _weed_layer := Node2D.new()
var _corpse_layer := Node2D.new()
var _fish_layer := Node2D.new()
var _crab_layer := Node2D.new()


func setup(w: Node) -> void:
	world = w
	var size: Vector2i = world.map_size
	coral = Node2D.new()
	coral.set_script(CoralScript)
	for layer in [coral, _weed_layer, _corpse_layer, _fish_layer, _crab_layer]:
		add_child(layer)
	coral.setup(size)
	_find_bodies()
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
	_measure_to_deep()
	world._add_timer(S.SEAWEED_SPAWN_SECONDS, _grow_seaweed)
	world._add_timer(S.FISH_SPAWN_SECONDS, _spawn_fish)
	world._add_timer(1.0, _reefs_bloom)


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
		if seaweed.has(t) or coral.has(t):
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
	if not _open_water.is_empty():
		_add_fish(_open_water.pick_random() + Vector2i(randi() % 2, randi() % 2))


func _add_fish(t: Vector2i) -> Node:
	var f := Sprite2D.new()
	f.set_script(FishScript)
	_fish_layer.add_child(f)
	f.setup(self, t)
	fish.append(f)
	spawned += 1
	return f


## Water a fish will swim into; only a bold one crosses coral.
func can_swim(t: Vector2i, bold: bool) -> bool:
	return world.is_water(t) and (bold or not coral.has(t))


func is_crowded(who: Node) -> bool:
	var n := 0
	for f in fish:
		if f != who and absi(f.tile.x - who.tile.x) <= S.FISH_CROWD_TILES and absi(f.tile.y - who.tile.y) <= S.FISH_CROWD_TILES:
			n += 1
			if n >= S.FISH_CROWD:
				return true
	return false


## The next tile on a shortest swim from `from` to the nearest seaweed within
## `reach` tiles of swimming; `from` itself if there is none.
func step_to_seaweed(from: Vector2i, reach: int, bold: bool) -> Vector2i:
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
			if came.has(n) or not can_swim(n, bold):
				continue
			came[n] = cur
			steps[n] = steps[cur] + 1
			if seaweed.has(n):
				while came[n] != from:
					n = came[n]
				return n
			queue.append(n)
	return from


## How far every water tile is from deep water, swimming. Water with no deep part
## connected to it is left out.
func _measure_to_deep() -> void:
	_to_deep.clear()
	var queue: Array[Vector2i] = _deep.duplicate()
	for t in queue:
		_to_deep[t] = 0
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		for d in DIRS:
			var n := cur + d
			if world.is_water(n) and not _to_deep.has(n):
				_to_deep[n] = _to_deep[cur] + 1
				queue.append(n)


## The neighbouring tile that is closer to deep water; `from` itself if it is
## already deep, or can't get closer.
func step_to_deep(from: Vector2i, bold: bool) -> Vector2i:
	if _to_deep.get(from, 0) == 0:
		return from
	var closer: Array[Vector2i] = []
	for d in DIRS:
		if _to_deep.get(from + d, _to_deep[from]) < _to_deep[from] and can_swim(from + d, bold):
			closer.append(from + d)
	return from if closer.is_empty() else closer.pick_random()


func on_fish_starved(f: Node) -> void:
	starved += 1
	if _to_deep.get(f.tile, -1) == 0:
		starved_deep += 1
	fish.erase(f)
	_leave_corpse(f.position, f.flip_h, f.tile)
	f.queue_free()
	_call_crabs(f.tile)


# --- Corpses ---------------------------------------------------------------

func _leave_corpse(p: Vector2, flipped: bool, t: Vector2i) -> void:
	var c := Sprite2D.new()
	c.centered = false
	c.position = p.round()
	c.flip_h = flipped
	c.texture = CORPSE_STAGES[0]
	_corpse_layer.add_child(c)
	c.set_meta("tile", t)
	c.set_meta("claimed", false)
	_corpse_list.append(c)
	corpses += 1
	var tw := c.create_tween()
	for k in range(1, CORPSE_STAGES.size()):
		tw.tween_interval(S.CORPSE_STAGE_SECONDS)
		tw.tween_callback(c.set_texture.bind(CORPSE_STAGES[k]))
	tw.tween_interval(S.CORPSE_STAGE_SECONDS)
	tw.tween_callback(take_corpse.bind(c))


func take_corpse(c: Node) -> void:
	corpses -= 1
	_corpse_list.erase(c)
	c.queue_free()                          # its decay stops with it


# --- Crab people -----------------------------------------------------------

func body_of(t: Vector2i) -> int:
	return _bodies[t.y * world.map_size.x + t.x] if world.in_map(t) else -1


func swim_path(from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	return _swim.get_id_path(from, to)


func _find_bodies() -> void:
	var size: Vector2i = world.map_size
	_bodies.resize(size.x * size.y)
	_bodies.fill(-1)
	_swim.region = Rect2i(Vector2i.ZERO, size)
	_swim.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	_swim.update()
	var count := 0
	for y in size.y:
		for x in size.x:
			var t := Vector2i(x, y)
			if not world.is_water(t):
				_swim.set_point_solid(t)
				continue
			if body_of(t) >= 0:
				continue
			_bodies[y * size.x + x] = count
			var queue: Array[Vector2i] = [t]
			while not queue.is_empty():
				var cur: Vector2i = queue.pop_back()
				for d in DIRS:
					var n := cur + d
					if world.is_water(n) and body_of(n) < 0:
						_bodies[n.y * size.x + n.x] = count
						queue.append(n)
			count += 1


## Enough unclaimed corpses in the body of water around `t` call crabs, who rise
## where the corpses lay and use them up.
func _call_crabs(t: Vector2i) -> void:
	var body := body_of(t)
	var here := _corpse_list.filter(func(c): return not c.get_meta("claimed") and body_of(c.get_meta("tile")) == body)
	if here.size() < S.CRAB_CALL_CORPSES:
		return
	here.resize(S.CRAB_CALL_CORPSES)        # the oldest ones
	arrivals += 1
	var home := _landing(here[0].get_meta("tile"))
	var reef = null
	for r in reefs:
		if body_of(r.home) == body and absi(r.home.x - home.x) + absi(r.home.y - home.y) <= S.REEF_JOIN_TILES:
			reef = r
			break
	if reef == null:
		reef = ReefScript.new(self, home)
		reefs.append(reef)
	print("CRABS at %.1fs, %s reef at %s" % [world.game_time, "a new" if reef.crabs.is_empty() else "joining the", str(reef.home)])
	for k in S.CRAB_ARRIVALS:
		var c := Sprite2D.new()
		c.set_script(CrabScript)
		_crab_layer.add_child(c)
		c.setup(self, reef, here[k % here.size()].get_meta("tile"))
		reef.crabs.append(c)
		crabs.append(c)
	for c in here:
		take_corpse(c)


## The nearest shore beside deep water, swimming; in water with no deep part, the
## nearest shore.
func _landing(from: Vector2i) -> Vector2i:
	var seen := {from: true}
	var queue: Array[Vector2i] = [from]
	var any_shore := from
	var found_shore := false
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		var shore := false
		var deep := false
		for y in range(-1, 2):
			for x in range(-1, 2):
				var n := cur + Vector2i(x, y)
				if not world.in_map(n):
					continue
				if not world.is_water(n):
					shore = true
				elif not world.map.shallow[n.y * world.map_size.x + n.x]:
					deep = true
		if shore and deep:
			return cur
		if shore and not found_shore:
			found_shore = true
			any_shore = cur
		for d in DIRS:
			if world.is_water(cur + d) and not seen.has(cur + d):
				seen[cur + d] = true
				queue.append(cur + d)
	return any_shore


## The nearest corpse to `home` within `reach`, now spoken for; null if none.
func claim_corpse_near(home: Vector2i, reach: int) -> Node:
	var best: Node = null
	var best_d := reach + 1
	for c in _corpse_list:
		var t: Vector2i = c.get_meta("tile")
		var d := absi(t.x - home.x) + absi(t.y - home.y)
		if d < best_d and not c.get_meta("claimed") and body_of(t) == body_of(home):
			best = c
			best_d = d
	if best != null:
		best.set_meta("claimed", true)
	return best


## The nearest fish this crab may eat (see look_for_prey in reef.gd), or null.
func prey_for(crab: Node) -> Node:
	var best: Node = null
	var best_d := 1 << 30
	for f in crab.reef.prey:
		if not is_instance_valid(f) or f.is_queued_for_deletion() or f.hunted:
			continue
		var d := absi(f.tile.x - crab.tile.x) + absi(f.tile.y - crab.tile.y)
		if d < best_d:
			best = f
			best_d = d
	return best


func is_stray(f: Node, reef) -> bool:
	return f.reef == reef and not reef.near.has(f.tile) and _to_deep.get(f.tile, -1) == 0


func on_fish_caught(f: Node, reef) -> void:
	if reef.near.has(f.tile):
		culled += 1
	else:
		strays_caught += 1
	fish.erase(f)
	f.queue_free()


## New coral takes over its tile and makes the deep water around it shallow.
func add_coral(t: Vector2i) -> void:
	coral.add(t)
	if seaweed.has(t):
		seaweed[t].queue_free()
		seaweed.erase(t)
	var changed := false
	for y in range(-1, 2):
		for x in range(-1, 2):
			var n := t + Vector2i(x, y)
			if world.is_water(n) and not world.map.shallow[n.y * world.map_size.x + n.x]:
				world.map.shallow[n.y * world.map_size.x + n.x] = 1
				_deep.erase(n)
				_shallow.append(n)
				changed = true
	if changed:
		_measure_to_deep()
		world.smooth_changed = true         # redraw the ground


## Once a second, every reef makes a little extra seaweed and fish, and its crabs
## look over the fish.
func _reefs_bloom() -> void:
	for r in reefs:
		r.seaweed_owed += r.coral.size() * S.REEF_SEAWEED_PER_SECOND
		r.fish_owed += r.coral.size() * S.REEF_FISH_PER_SECOND
		while r.seaweed_owed >= 1.0:
			r.seaweed_owed -= 1.0
			var t: Vector2i = r.random_near()
			if t.x >= 0 and not seaweed.has(t):
				seaweed[t] = _put(_weed_layer, SEAWEED, t)
		while r.fish_owed >= 1.0:
			r.fish_owed -= 1.0
			var t: Vector2i = r.random_near()
			if t.x >= 0:
				_add_fish(t).reef = r
				reef_fish += 1
		r.look_for_prey()


func _put(layer: Node2D, tex: Texture2D, t: Vector2i) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = tex
	s.centered = false
	s.position = Vector2(t * world.TILE)
	layer.add_child(s)
	return s
