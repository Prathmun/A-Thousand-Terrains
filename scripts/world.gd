extends Node2D
## Two orc factions on a wide map. Each has a main flag, a radius around it,
## orcs that gather, build and fight on their own, and line of sight: a
## faction can only target what is in the current sight of one of its orcs or
## flags. The screen shows the cyan (player) faction's view; ground it has
## seen before shows its last-known state until it is seen again.

const TILE := 8
const MAP_SIZE := Vector2i(44, 24)          # 352 x 192 px; the viewport size
const START_ORCS := 3

const ORC_SIGHT := 2.0                      # tiles, from the orc's tile centre
# Trees spawn on any free tile of the map, with no cap: the wilderness can
# become a forest. The start count is milestone 2's density scaled to the
# whole map (there: 4 on 172 tiles).
const TREE_START := 25                      # 1056 tiles / 43
const TREE_START_PER_LAND := 5              # extra trees in each faction's starting land
const TREE_SPAWN_SECONDS := 1.25            # one new tree every 1.25 s
const VISION_SECONDS := 0.25                # how often sight is recomputed
const THINK_SECONDS := 0.5                  # how often each faction decides what to buy

const GROUND_COLOR := Color("151616")
const LAND_COLORS := [Color("1c2a2d"), Color("2b1d27")]   # territory ground, per faction
const BOTH_LAND_COLOR := Color("272631")                  # ground claimed by both
const EDGE_COLORS := [Color("00879a"), Color("9a4078")]   # 1px territory border, per faction
const FOG_COLOR := Color(0, 0, 0, 0.6)          # never revealed
const OUT_OF_SIGHT_COLOR := Color(0, 0, 0, 0.25)  # revealed, but not in sight right now
const FACTION_COLORS := [Color("00e5ff"), Color("ff6ec7")]
const HEALTH_COLOR := Color("d83a3a")               # health bars: current health
const HEALTH_MISSING_COLOR := Color("3a0d0d")       # health bars: missing health
const FACTION_NAMES := ["cyan", "pink"]
const MAIN_ORIGINS := [Vector2i(8, 10), Vector2i(34, 10)]   # 12 tiles of open ground between the starting radii

const OrcScene := preload("res://scenes/orc.tscn")
const TreeScript := preload("res://scripts/tree.gd")
const BuildingScript := preload("res://scripts/building.gd")
const FactionScript := preload("res://scripts/faction.gd")
const LogTexture := preload("res://art/logs/log-B-cut-end.png")
const ColorKey := preload("res://shaders/color_key.tres")
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

const TEX := {
	"main": [preload("res://art/flags/orc-flag-tier1-base.png"), preload("res://art/flags/orc-flag-tier1-base-pink.png")],
	"main_hit": [preload("res://art/flags/orc-flag-under-attack.png"), preload("res://art/flags/orc-flag-under-attack-pink.png")],
	"expansion": [preload("res://art/flags/expansion-flag-cyan.png"), preload("res://art/flags/expansion-flag-pink.png")],
	"expansion_hit": [preload("res://art/flags/expansion-flag-cyan-under-attack.png"), preload("res://art/flags/expansion-flag-pink-under-attack.png")],
	"supply": [preload("res://art/buildings/supply-hut-cyan.png"), preload("res://art/buildings/supply-hut-pink.png")],
}

var factions: Array = []
var trees: Dictionary = {}                  # Vector2i -> tree node; a tree blocks its tile
var building_at: Dictionary = {}            # Vector2i -> building node; buildings block their tiles
var ground_logs: Dictionary = {}            # Vector2i -> Sprite2D; orcs can walk over logs
var occupied: Dictionary = {}               # Vector2i -> orc (its tile, or the tile it is moving to)
var game_time := 0.0
var winner = null
var reveal := false                         # dev flag --reveal: draw everything, no fog

## What cyan last saw on ground it can no longer see (drawn by the Memory layer).
var mem_trees: Dictionary = {}              # Vector2i -> tree texture
var mem_logs: Dictionary = {}               # Vector2i -> true
var mem_buildings: Dictionary = {}          # instance id -> {tiles, origin, tex, built}

@onready var building_layer: Node2D = $Buildings
@onready var tree_layer: Node2D = $Trees
@onready var log_layer: Node2D = $Logs
@onready var corpse_layer: Node2D = $Corpses
@onready var orc_layer: Node2D = $Orcs
@onready var hud_labels: Array = [$HUD/CyanInfo, $HUD/PinkInfo]
@onready var winner_label: Label = $HUD/Winner


func _ready() -> void:
	randomize()
	reveal = "--reveal" in OS.get_cmdline_user_args()
	for i in 2:
		var f = FactionScript.new(i, FACTION_NAMES[i], FACTION_COLORS[i], self)
		factions.append(f)
		f.main_flag = place_building(f, BuildingScript.Kind.MAIN, MAIN_ORIGINS[i])
		f.main_flag.built = true
		f.main_flag.progress = BuildingScript.BUILD_WORK
		f.main_flag._refresh_look()
		_recompute_territory(f)
	$Memory.material = ColorKey
	for f in factions:
		for i in TREE_START_PER_LAND:
			_spawn_tree_in(_free_tree_tiles(f.territory))
	for i in TREE_START:
		_spawn_tree_in(_free_tree_tiles())
	for f in factions:
		for i in START_ORCS:
			spawn_orc(f)
	_add_timer(TREE_SPAWN_SECONDS, _on_spawn_timer)
	_add_timer(VISION_SECONDS, _update_vision)
	_add_timer(THINK_SECONDS, _on_think)
	_update_vision()
	_update_hud()
	_maybe_take_screenshot()


func _process(delta: float) -> void:
	if winner == null:
		game_time += delta


func _add_timer(seconds: float, cb: Callable) -> void:
	var t := Timer.new()
	t.wait_time = seconds
	t.timeout.connect(cb)
	add_child(t)
	t.start()


func in_map(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < MAP_SIZE.x and t.y < MAP_SIZE.y


func is_blocked(t: Vector2i) -> bool:
	return trees.has(t) or building_at.has(t)


## Can an orc of faction `f` step onto `t`? Pass f = null to ignore territory
## (used only to walk an orc back home after its land shrank).
func can_enter(f, t: Vector2i) -> bool:
	if not in_map(t) or is_blocked(t) or occupied.has(t):
		return false
	return f == null or f.territory.has(t)


func claim(t: Vector2i, who: Node) -> void:
	occupied[t] = who


func release(t: Vector2i, who: Node) -> void:
	if occupied.get(t) == who:
		occupied.erase(t)


## First step on a shortest path from `from` to any tile in `goals`, through
## tiles faction `f` may enter. Returns `from` if there is no path.
func next_step(f, from: Vector2i, goals: Dictionary) -> Vector2i:
	if goals.has(from) or goals.is_empty():
		return from
	var came: Dictionary = {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for d in DIRS:
			var n: Vector2i = cur + d
			if came.has(n) or not can_enter(f, n):
				continue
			came[n] = cur
			if goals.has(n):
				while came[n] != from:
					n = came[n]
				return n
			queue.append(n)
	return from


## Open tiles inside f's territory next to any of `targets` (tiles).
func side_tiles(f, targets) -> Dictionary:
	var out := {}
	for t in targets:
		for d in DIRS:
			var n: Vector2i = t + d
			if f.territory.has(n) and not is_blocked(n):
				out[n] = true
	return out


func is_next_to_main(f, t: Vector2i) -> bool:
	for d in DIRS:
		if f.main_flag.has_tile(t + d):
			return true
	return false


func _is_next_to_any_main(t: Vector2i) -> bool:
	for f in factions:
		if f.main_flag != null and not f.main_flag.dead and is_next_to_main(f, t):
			return true
	return false


# --- Orc queries ---------------------------------------------------------

func adjacent_enemy_orc(o: Node) -> Node:
	for d in DIRS:
		var other = occupied.get(o.tile + d)
		if other != null and other.alive and other.faction != o.faction and other.tile == o.tile + d:
			return other
	return null


func adjacent_building(o: Node, own: bool, sites_only: bool) -> Node:
	for d in DIRS:
		var b = building_at.get(o.tile + d)
		if b == null or b.dead:
			continue
		if own != (b.faction == o.faction):
			continue
		if sites_only and b.built:
			continue
		return b
	return null


## Trees a faction may harvest: inside its territory and in its current sight.
func harvest_trees(f) -> Array:
	var out := []
	for t in trees:
		if f.territory.has(t) and f.sees(t):
			out.append(t)
	return out


func harvestable_tree_next_to(o: Node) -> Node:
	for d in DIRS:
		var t: Vector2i = o.tile + d
		if trees.has(t) and o.faction.territory.has(t):
			return trees[t]
	return null


func known_logs(f) -> Dictionary:
	var out := {}
	for t in ground_logs:
		if f.territory.has(t) and f.sees(t):
			out[t] = true
	return out


func site_tiles(f) -> Array:
	var out := []
	for b in f.buildings:
		if not b.built and not b.dead:
			out.append_array(b.tiles())
	return out


func enemy_building_tiles(f) -> Array:
	var out := []
	for e in factions:
		if e == f or not e.alive:
			continue
		for b in e.buildings:
			for t in b.tiles():
				if f.sees(t):
					out.append(t)
	return out


func enemy_orc_tiles(f) -> Array:
	var out := []
	for e in factions:
		if e == f or not e.alive:
			continue
		for o in e.orcs:
			if f.sees(o.tile) and f.territory.has(o.tile):
				out.append(o.tile)
	return out


# --- Logs ----------------------------------------------------------------

## Drop a log on the nearest free tile next to `t`. If `t` lies in some
## faction's land, the log stays inside that land so its orcs can reach it.
func drop_log_near(t: Vector2i, include_self := false) -> void:
	if include_self and not is_blocked(t) and not ground_logs.has(t):
		_put_log(t)
		return
	var lands := []
	for f in factions:
		if f.territory.has(t):
			lands.append(f.territory)
	var fallback = null
	var seen := {t: true}
	var queue: Array[Vector2i] = [t]
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for d in DIRS:
			var n: Vector2i = cur + d
			if seen.has(n) or not in_map(n):
				continue
			seen[n] = true
			if not is_blocked(n) and not ground_logs.has(n):
				var inside := lands.is_empty()
				for land in lands:
					if land.has(n):
						inside = true
				if inside:
					_put_log(n)
					return
				if fallback == null:
					fallback = n
			queue.append(n)
	if fallback != null:
		_put_log(fallback)


func _put_log(t: Vector2i) -> void:
	var s := Sprite2D.new()
	s.texture = LogTexture
	s.material = ColorKey
	s.centered = false
	s.position = Vector2(t * TILE)
	s.visible = reveal or factions[0].sees(t)
	log_layer.add_child(s)
	ground_logs[t] = s


func take_log(t: Vector2i) -> void:
	if ground_logs.has(t):
		ground_logs[t].queue_free()
		ground_logs.erase(t)


func deliver_log(f) -> void:
	f.logs += 1
	_update_hud()


# --- Trees ---------------------------------------------------------------

func remove_tree(tree: Node) -> void:
	trees.erase(tree.tile)
	tree.queue_free()


## Free tiles for a new tree: anywhere on the map, or only inside `area`.
func _free_tree_tiles(area = null) -> Array:
	var out := []
	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			var t := Vector2i(x, y)
			if area != null and not area.has(t):
				continue
			if is_blocked(t) or occupied.has(t) or ground_logs.has(t) or _is_next_to_any_main(t):
				continue
			out.append(t)
	return out


func _spawn_tree_in(options: Array) -> void:
	if options.is_empty():
		return
	var t: Vector2i = options.pick_random()
	var tree := Sprite2D.new()
	tree.centered = false
	tree.material = ColorKey
	tree.set_script(TreeScript)
	tree_layer.add_child(tree)
	tree.setup(self, t)
	tree.visible = reveal or factions[0].sees(t)
	trees[t] = tree


func _on_spawn_timer() -> void:
	_spawn_tree_in(_free_tree_tiles())


# --- Orcs ----------------------------------------------------------------

## A new orc appears on a free tile next to the main flag.
func spawn_orc(f) -> bool:
	var options := []
	for t in f.main_flag.tiles():
		for d in DIRS:
			var n: Vector2i = t + d
			if can_enter(f, n) and not options.has(n):
				options.append(n)
	if options.is_empty():
		return false
	var orc := OrcScene.instantiate()
	orc_layer.add_child(orc)
	orc.setup(self, f, options.pick_random())
	f.orcs.append(orc)
	_update_hud()
	return true


func on_orc_died(o: Node) -> void:
	o.faction.orcs.erase(o)
	var c := Sprite2D.new()
	c.texture = o.texture
	c.centered = false
	c.position = Vector2(o.tile * TILE)
	c.flip_v = true
	c.modulate = Color(0.6, 0.6, 0.6, 0.9)
	corpse_layer.add_child(c)
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 0.0, 6.0)
	tw.tween_callback(c.queue_free)
	_update_hud()


# --- Buildings -----------------------------------------------------------

func place_building(f, kind: int, origin: Vector2i) -> Node:
	var b := Node2D.new()
	b.set_script(BuildingScript)
	building_layer.add_child(b)
	var key: String = ["main", "expansion", "supply"][kind]
	var hit_key := key + "_hit"
	b.setup(self, f, kind, origin, TEX[key][f.id], TEX[hit_key][f.id] if TEX.has(hit_key) else null)
	for t in b.tiles():
		building_at[t] = b
		take_log(t)
	f.buildings.append(b)
	return b


func on_building_finished(b: Node) -> void:
	if b.is_flag():
		_recompute_territory(b.faction)
	_update_hud()


func destroy_building(b: Node) -> void:
	if b.dead:
		return
	b.dead = true
	var f = b.faction
	for t in b.tiles():
		building_at.erase(t)
	f.buildings.erase(b)
	for other in f.buildings:
		if other.supply == b:
			other.supply = null
	b.queue_free()
	if b == f.main_flag:
		_end_faction(f)
	elif b.is_flag():
		_recompute_territory(f)
	_update_hud()


## The main flag fell: the faction's orcs die and its other buildings go.
func _end_faction(f) -> void:
	f.alive = false
	for o in f.orcs.duplicate():
		o.die()
	for b in f.buildings.duplicate():
		b.dead = true
		for t in b.tiles():
			building_at.erase(t)
		b.queue_free()
	f.buildings.clear()
	f.territory.clear()
	f.visible.clear()
	f.revealed.clear()
	var alive_factions := factions.filter(func(x): return x.alive)
	if alive_factions.size() == 1:
		winner = alive_factions[0]
		winner_label.text = "%s wins  (%s)" % [winner.name.to_upper(), _clock(game_time)]
		winner_label.add_theme_color_override("font_color", winner.color)
		print("WINNER ", winner.name, " at game time ", snappedf(game_time, 0.1), "s")
	queue_redraw()


func _recompute_territory(f) -> void:
	f.territory.clear()
	for b in f.buildings:
		if not b.is_flag() or not b.built or b.dead:
			continue
		for y in MAP_SIZE.y:
			for x in MAP_SIZE.x:
				var t := Vector2i(x, y)
				if not b.has_tile(t) and b.edge_distance(t) <= b.radius:
					f.territory[t] = true
	queue_redraw()


## Can f put a building with these tiles here? All tiles inside its territory,
## none on a tree, building, log, orc or a main flag's delivery tiles, and the
## building must not cut any faction's land (its own, or an enemy's where the
## lands overlap) off from that faction's main flag.
func footprint_ok(f, tiles: Array) -> bool:
	for t in tiles:
		if not f.territory.has(t) or is_blocked(t) or occupied.has(t) or ground_logs.has(t):
			return false
		if _is_next_to_any_main(t):
			return false
	var block := {}
	for t in tiles:
		block[t] = true
	for g in factions:
		if not g.alive:
			continue
		var inside := 0
		for t in tiles:
			if g.territory.has(t):
				inside += 1
		if inside == 0:
			continue
		var before := _reach_from_main(g, {})
		var after := _reach_from_main(g, block)
		if after != before - inside:
			return false
	return true


## How many territory tiles orcs could reach from the main flag if trees
## were cleared (trees come and go; buildings stay), with `extra` blocked too.
func _reach_from_main(f, extra: Dictionary) -> int:
	var start := []
	for t in f.main_flag.tiles():
		for d in DIRS:
			var n: Vector2i = t + d
			if f.territory.has(n) and not building_at.has(n) and not extra.has(n):
				start.append(n)
	var seen := {}
	for s in start:
		seen[s] = true
	var head := 0
	while head < start.size():
		var cur: Vector2i = start[head]
		head += 1
		for d in DIRS:
			var n: Vector2i = cur + d
			if seen.has(n) or not f.territory.has(n) or building_at.has(n) or extra.has(n):
				continue
			seen[n] = true
			start.append(n)
	return seen.size()


func _footprint(origin: Vector2i, size: Vector2i) -> Array:
	var out := []
	for y in size.y:
		for x in size.x:
			out.append(origin + Vector2i(x, y))
	return out


## Expansion flags aim only at what is in sight right now: toward an enemy
## in sight (its main flag, else the nearest enemy building, else the nearest
## enemy orc); with none, toward trees in sight outside the territory (the one
## farthest from the main flag, so the land pushes outward in one direction
## instead of ringing home); with nothing in sight, toward the map's middle.
func find_expansion_spot(f):
	var home: Vector2 = f.main_flag.centre()
	var target = _enemy_in_sight(f, home)
	if target == null:
		target = Vector2(MAP_SIZE) / 2.0
		var best := -1.0
		for t in trees:
			if f.sees(t) and not f.territory.has(t):
				var p := Vector2(t) + Vector2(0.5, 0.5)
				if p.distance_squared_to(home) > best:
					best = p.distance_squared_to(home)
					target = p
	var size: Vector2i = BuildingScript.STATS[BuildingScript.Kind.EXPANSION].size
	var options := []
	for t in f.territory:
		options.append(t)
	options.sort_custom(func(a, b): return (Vector2(a) + Vector2(size) / 2.0).distance_squared_to(target) \
			< (Vector2(b) + Vector2(size) / 2.0).distance_squared_to(target))
	for o in options:
		if footprint_ok(f, _footprint(o, size)):
			return o
	return null


## Where to aim at an enemy in f's current sight, or null if none is in sight.
func _enemy_in_sight(f, home: Vector2):
	var best_building = null
	var best_orc = null
	for e in factions:
		if e == f or not e.alive:
			continue
		for b in e.buildings:
			if b.tiles().any(func(t): return f.sees(t)):
				if b == e.main_flag:
					return b.centre()
				if best_building == null or b.centre().distance_squared_to(home) < best_building.distance_squared_to(home):
					best_building = b.centre()
		for o in e.orcs:
			if f.sees(o.tile):
				var p := Vector2(o.tile) + Vector2(0.5, 0.5)
				if best_orc == null or p.distance_squared_to(home) < best_orc.distance_squared_to(home):
					best_orc = p
	return best_building if best_building != null else best_orc


## A supply hut goes right next to its expansion flag, on the side nearest home.
func find_supply_spot(f, flag: Node):
	var size: Vector2i = BuildingScript.STATS[BuildingScript.Kind.SUPPLY].size
	var home: Vector2 = f.main_flag.centre()
	var options := []
	for y in range(flag.origin.y - size.y, flag.origin.y + flag.size.y + 1):
		for x in range(flag.origin.x - size.x, flag.origin.x + flag.size.x + 1):
			var o := Vector2i(x, y)
			var r1 := Rect2i(o, size)
			var r2 := Rect2i(flag.origin, flag.size)
			if r1.intersects(r2):
				continue
			# must share an edge with the flag, not just a corner
			var touch_x: bool = o.x + size.x == flag.origin.x or o.x == flag.origin.x + flag.size.x
			var touch_y: bool = o.y + size.y == flag.origin.y or o.y == flag.origin.y + flag.size.y
			var overlap_y: bool = o.y < flag.origin.y + flag.size.y and o.y + size.y > flag.origin.y
			var overlap_x: bool = o.x < flag.origin.x + flag.size.x and o.x + size.x > flag.origin.x
			if (touch_x and overlap_y) or (touch_y and overlap_x):
				options.append(o)
	options.sort_custom(func(a, b): return Vector2(a).distance_squared_to(home) < Vector2(b).distance_squared_to(home))
	for o in options:
		if footprint_ok(f, _footprint(o, size)):
			return o
	return null


# --- Sight, spending, drawing -------------------------------------------

func _update_vision() -> void:
	for f in factions:
		f.visible.clear()
		if not f.alive:
			continue
		for o in f.orcs:
			_mark_circle(f.visible, o.tile, ORC_SIGHT)
		for b in f.buildings:
			if b.is_flag() and b.built and b.sight > 0.0:
				var r := int(ceil(b.sight))
				for y in range(b.origin.y - r, b.origin.y + b.size.y + r):
					for x in range(b.origin.x - r, b.origin.x + b.size.x + r):
						var t := Vector2i(x, y)
						if in_map(t) and b.edge_distance(t) <= b.sight:
							f.visible[t] = true
			# A faction always sees its own buildings.
			for t in b.tiles():
				f.visible[t] = true
		f.revealed.merge(f.visible)
	_update_memory()
	_apply_fog_to_sprites()
	queue_redraw()
	$Fog.queue_redraw()


func _mark_circle(into: Dictionary, c: Vector2i, r: float) -> void:
	var ri := int(ceil(r))
	for dy in range(-ri, ri + 1):
		for dx in range(-ri, ri + 1):
			var t := c + Vector2i(dx, dy)
			if in_map(t) and dx * dx + dy * dy <= r * r:
				into[t] = true


## Record what cyan sees now, so ground it later loses sight of keeps showing
## this last-known state: trees, logs and pink buildings (orcs move, so they
## are not remembered).
func _update_memory() -> void:
	var me = factions[0]
	for t in me.visible:
		if trees.has(t):
			mem_trees[t] = trees[t].texture
		else:
			mem_trees.erase(t)
		if ground_logs.has(t):
			mem_logs[t] = true
		else:
			mem_logs.erase(t)
	for id in mem_buildings.keys():
		var m: Dictionary = mem_buildings[id]
		if m.tiles.any(func(t): return me.sees(t)):
			var b = instance_from_id(id)
			if b == null or not is_instance_valid(b) or b.dead:
				mem_buildings.erase(id)
	for f in factions:
		if f == me:
			continue
		for b in f.buildings:
			if b.tiles().any(func(t): return me.sees(t)):
				mem_buildings[b.get_instance_id()] = {"tiles": b.tiles(), "origin": b.origin, "tex": b.tex_normal, "built": b.built}


## Real pink orcs and buildings, trees and logs are drawn only where cyan can
## see right now; elsewhere the Memory layer draws the last-known state.
func _apply_fog_to_sprites() -> void:
	var me = factions[0]
	for f in factions:
		if f == me:
			continue
		for o in f.orcs:
			o.visible = reveal or me.sees(o.tile)
		for b in f.buildings:
			b.visible = reveal or b.tiles().any(func(t): return me.sees(t))
	for t in trees:
		trees[t].visible = reveal or me.sees(t)
	for t in ground_logs:
		ground_logs[t].visible = reveal or me.sees(t)
	$Memory.queue_redraw()


func draw_memory(canvas: CanvasItem) -> void:
	if reveal:
		return
	var me = factions[0]
	for t in mem_trees:
		if not me.sees(t):
			canvas.draw_texture(mem_trees[t], Vector2(t * TILE))
	for t in mem_logs:
		if not me.sees(t):
			canvas.draw_texture(LogTexture, Vector2(t * TILE))
	for id in mem_buildings:
		var m: Dictionary = mem_buildings[id]
		if not m.tiles.any(func(t): return me.sees(t)):
			canvas.draw_texture(m.tex, Vector2(m.origin * TILE), Color(1, 1, 1, 1.0 if m.built else BuildingScript.SITE_ALPHA))


func _on_think() -> void:
	for f in factions:
		f.think()
	_update_hud()


func _update_hud() -> void:
	for i in factions.size():
		var f = factions[i]
		hud_labels[i].text = "%s  logs %d  orcs %d/%d" % [f.name, f.logs, f.orcs.size(), f.cap()] if f.alive else "%s  defeated" % f.name
		hud_labels[i].add_theme_color_override("font_color", f.color)


func _clock(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


func _draw() -> void:
	var me = factions[0]
	draw_rect(Rect2(Vector2.ZERO, Vector2(MAP_SIZE * TILE)), GROUND_COLOR)
	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			var t := Vector2i(x, y)
			var shown: bool = reveal or me.has_seen(t)
			var a: bool = factions[0].territory.has(t)
			var b: bool = factions[1].territory.has(t) and shown
			if a or b:
				var c: Color = BOTH_LAND_COLOR if a and b else LAND_COLORS[0] if a else LAND_COLORS[1]
				draw_rect(Rect2(Vector2(t * TILE), Vector2(TILE, TILE)), c)
	for f in factions:
		for t in f.territory:
			if f != me and not (reveal or me.has_seen(t)):
				continue
			var p := Vector2(t * TILE)
			var c: Color = EDGE_COLORS[f.id]
			if not f.territory.has(t + Vector2i.UP):
				draw_rect(Rect2(p, Vector2(TILE, 1)), c)
			if not f.territory.has(t + Vector2i.DOWN):
				draw_rect(Rect2(p + Vector2(0, TILE - 1), Vector2(TILE, 1)), c)
			if not f.territory.has(t + Vector2i.LEFT):
				draw_rect(Rect2(p, Vector2(1, TILE)), c)
			if not f.territory.has(t + Vector2i.RIGHT):
				draw_rect(Rect2(p + Vector2(TILE - 1, 0), Vector2(1, TILE)), c)


## Fog is drawn above the map, trees and buildings but below orcs and the HUD.
func draw_fog(canvas: CanvasItem) -> void:
	if reveal:
		return
	var me = factions[0]
	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			var t := Vector2i(x, y)
			if not me.has_seen(t):
				canvas.draw_rect(Rect2(Vector2(t * TILE), Vector2(TILE, TILE)), FOG_COLOR)
			elif not me.visible.has(t):
				canvas.draw_rect(Rect2(Vector2(t * TILE), Vector2(TILE, TILE)), OUT_OF_SIGHT_COLOR)


## Dev helper: `godot --path . -- --screenshot=res://docs/screenshots/x.png`
## waits a few seconds (`--screenshot-delay=N`, default 3), saves the viewport
## at 4x, and quits. Add `--time-scale=N` to fast-forward, and
## `--screenshot-when-fighting` to wait for the first orc death instead.
func _maybe_take_screenshot() -> void:
	var path := ""
	var delay := 3.0
	var on_fight := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			path = arg.trim_prefix("--screenshot=")
		elif arg.begins_with("--screenshot-delay="):
			delay = arg.trim_prefix("--screenshot-delay=").to_float()
		elif arg.begins_with("--time-scale="):
			Engine.time_scale = arg.trim_prefix("--time-scale=").to_float()
		elif arg == "--screenshot-when-fighting":
			on_fight = true
	if path == "":
		return
	if on_fight:
		while corpse_layer.get_child_count() < 3:
			await get_tree().create_timer(0.5).timeout
		Engine.time_scale = 1.0
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
	var err := img.save_png(ProjectSettings.globalize_path(path))
	print("screenshot saved: ", path, " err=", err, " game time ", snappedf(game_time, 0.1))
	get_tree().quit()
