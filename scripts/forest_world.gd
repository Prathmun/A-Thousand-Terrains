extends "res://scripts/world.gd"
## Milestones 6 and 7: play on the generated map. Trees grow on forest
## floor, orc bases spawn out of forests by Prathmun's rules
## (terrain_settings.gd, Play), and every base is its own faction. None are
## allied. Milestone 7 adds cacti on unsmoothed desert and, at play start, an
## orb with its orbholders (orb.gd, orbholder.gd), whose smoothing changes
## the map's smoothness live. Milestone 7b: smoothing also dries the ground,
## and orcs fight orbholders and the orb.
##
## Milestone 3's world.gd still does all the orc, log, building, territory,
## sight and spending work, unchanged. This script swaps in the generated map
## and forests, grows the trees, spawns the bases, gives each base its own
## colour, and shows every faction with no fog (there is no player yet).
## Water blocks orcs, logs, trees and buildings.
## The scene (scenes/forest_world.tscn) keeps milestone 3's node names,
## including its hidden HUD labels, because world.gd looks them up.

const S := preload("res://scripts/terrain_settings.gd")
const Forests := preload("res://scripts/forests.gd")
const Generator := preload("res://scripts/terrain_generator.gd")
const TerrainMap := preload("res://scripts/terrain_map.gd")
const ART_CYAN := Color8(0, 229, 255)       # faction-coloured pixels in the cyan art
const CactusScript := preload("res://scripts/cactus.gd")
const WaterLifeScript := preload("res://scripts/water_life.gd")
const OrbScript := preload("res://scripts/orb.gd")
const SPARK := preload("res://art/stock/kenney-micro-roguelike-1.2/Tiles/Colored/tile_0116.png")

var map                                     # the finished TerrainMap
var map_size: Vector2i
var forests                                 # Forests
var forest_trees := PackedInt32Array()      # trees standing in each forest
var water := PackedByteArray()              # 1 on water tiles
var floor_tiles: Array[Vector2i] = []       # every forest floor tile
var base_events: Array = []                 # {time, faction, forest, trees, second}
var orc_deaths := 0
var _next_faction := 0
# Milestone 7.
var cacti: Dictionary = {}                  # Vector2i -> cactus; a cactus blocks its tile
var desert_land: Array[Vector2i] = []       # desert tiles that aren't water
var orb = null                              # the orb, if one spawned
var orb_patch_tiles := 0                    # size of the biggest empty-sand patch at play start
var orbholder_layer: Node2D
var water_life: Node2D                      # seaweed, fish and corpses (milestone 8)
var smooth_changed := false                 # smoothness changed since the view last redrew
var tiles_smoothed := 0                     # smoothing touches, for the report
var orbholder_deaths := 0
var momentum_dropped := 0.0
var drops := 0                              # momentum drops on the ground right now
var runs_total := 0
var best_top_speed := 0.0
var peak_orbholders := 0
var _tex_cache := {}                        # [key, faction id] -> texture


## Call before adding to the tree.
func setup(p_map, p_seed: int) -> void:
	map = p_map
	map_size = map.size
	seed(p_seed)
	map.mark_shallows(S.SHALLOW_TILES)
	forests = Forests.new(map)
	forest_trees.resize(forests.count())
	water.resize(map.count())
	for i in map.count():
		water[i] = 1 if map.region[i] == TerrainMap.Region.WATER else 0
	for f in forests.tiles:
		for t in f:
			floor_tiles.append(t)
	for i in map.count():
		if map.region[i] == TerrainMap.Region.DESERT:
			desert_land.append(Vector2i(i % map_size.x, i / map_size.x))


func _ready() -> void:
	reveal = true                           # no player yet: everything is shown, no fog
	$HUD.visible = false
	water_life = Node2D.new()
	water_life.set_script(WaterLifeScript)
	add_child(water_life)
	water_life.setup(self)
	orbholder_layer = Node2D.new()
	add_child(orbholder_layer)
	_spawn_orb()                            # orbholders spawn first, before anything grows
	_add_timer(S.CACTUS_SPAWN_SECONDS, _on_cactus_timer)
	for i in S.TREE_START:
		_spawn_tree_in(_free_tree_tiles())
	_add_timer(S.TREE_SPAWN_SECONDS, _on_spawn_timer)
	_add_timer(VISION_SECONDS, _update_vision)
	_add_timer(THINK_SECONDS, _on_think)
	_count_forest_trees()
	_check_bases()


func alive_factions() -> Array:
	return factions.filter(func(f): return f.alive)


func orc_count() -> int:
	var n := 0
	for f in factions:
		if f.alive:
			n += f.orcs.size()
	return n


# --- The map -------------------------------------------------------------

func in_map(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < map_size.x and t.y < map_size.y


func is_water(t: Vector2i) -> bool:
	return in_map(t) and water[t.y * map_size.x + t.x] == 1


func is_blocked(t: Vector2i) -> bool:
	return trees.has(t) or cacti.has(t) or building_at.has(t) or is_water(t)


# --- Trees and forests ---------------------------------------------------

## Free tiles for a new tree: forest floor only (milestone 3's other rules:
## not on a tree, building, orc or log, nor next to a main flag).
func _free_tree_tiles(area = null) -> Array:
	var out := []
	for t in floor_tiles:
		if area != null and not area.has(t):
			continue
		if is_blocked(t) or occupied.has(t) or ground_logs.has(t) or _is_next_to_any_main(t):
			continue
		if not _is_forest_floor(t):         # smoothing dried it out
			continue
		out.append(t)
	return out


func _is_forest_floor(t: Vector2i) -> bool:
	var i := t.y * map_size.x + t.x
	return S.type_of(map.water[i], map.roots[i]) == S.Type.FOREST_FLOOR


func _on_spawn_timer() -> void:
	_spawn_tree_in(_free_tree_tiles())
	_count_forest_trees()
	_check_bases()


func _count_forest_trees() -> void:
	forest_trees.fill(0)
	for t in trees:
		var k: int = forests.at(t)
		if k >= 0:
			forest_trees[k] += 1


# --- Base spawning -------------------------------------------------------

## Each forest with BASE_FIRST_TREES trees and no base of its own gets one;
## each forest with BASE_MORE_TREES trees gets another while there is room
## BASE_GAP_TILES or more from any orc territory. At most one new base per
## forest per tree tick.
func _check_bases() -> void:
	var counts := {}
	for f in factions:
		if f.alive and f.main_flag != null:
			var k: int = forests.at(f.main_flag.origin)
			counts[k] = counts.get(k, 0) + 1
	var in_radius = null
	var gap = null
	for k in forests.count():
		var n: int = forest_trees[k]
		if n < S.BASE_FIRST_TREES:
			continue
		var second: bool = counts.get(k, 0) > 0
		if second and n < S.BASE_MORE_TREES:
			continue
		if in_radius == null:
			in_radius = _trees_in_radius_by_origin()
		if second and gap == null:
			gap = _distance_to_territory()
		var spots := _base_spots(k, in_radius, gap if second else null)
		if spots.is_empty():
			continue
		_spawn_base(spots.pick_random(), k, second)
		counts[k] = counts.get(k, 0) + 1
		gap = null                          # territory changed


## For every possible main flag origin, how many trees lie within the flag's
## radius (the same measure as its territory: footprint edge distance).
func _trees_in_radius_by_origin() -> Dictionary:
	var stats: Dictionary = BuildingScript.STATS[BuildingScript.Kind.MAIN]
	var fsize: Vector2i = stats.size
	var r: float = stats.radius
	var ri := int(ceil(r))
	var out := {}
	for t in trees:
		var c := Vector2(t) + Vector2(0.5, 0.5)
		for oy in range(t.y - fsize.y - ri + 1, t.y + ri + 1):
			for ox in range(t.x - fsize.x - ri + 1, t.x + ri + 1):
				var lo := Vector2(ox, oy)
				var hi := lo + Vector2(fsize)
				var near := Vector2(clampf(c.x, lo.x, hi.x), clampf(c.y, lo.y, hi.y))
				if c.distance_to(near) <= r:
					var o := Vector2i(ox, oy)
					out[o] = out.get(o, 0) + 1
	return out


## Per tile, the distance (tile centres) to the nearest tile any alive
## faction holds as territory; very large where there is none.
func _distance_to_territory() -> PackedFloat32Array:
	var w := map_size.x
	var h := map_size.y
	var far := 1e20
	var sq := PackedFloat32Array()
	sq.resize(w * h)
	var col := PackedFloat32Array()
	col.resize(h)
	for x in w:
		for y in h:
			var held := false
			for f in factions:
				if f.alive and f.territory.has(Vector2i(x, y)):
					held = true
					break
			col[y] = 0.0 if held else far
		var out := Generator._edt_1d(col)
		for y in h:
			sq[y * w + x] = out[y]
	var row := PackedFloat32Array()
	row.resize(w)
	var dist := PackedFloat32Array()
	dist.resize(w * h)
	for y in h:
		for x in w:
			row[x] = sq[y * w + x]
		var out := Generator._edt_1d(row)
		for x in w:
			dist[y * w + x] = sqrt(out[x])
	return dist


## Origins in forest k where a main flag fits (every footprint tile is free
## forest floor of that forest) with BASE_TREES_IN_RADIUS trees in radius,
## and, if `gap` is given, every footprint tile BASE_GAP_TILES or more from
## any orc territory.
func _base_spots(k: int, in_radius: Dictionary, gap) -> Array:
	var fsize: Vector2i = BuildingScript.STATS[BuildingScript.Kind.MAIN].size
	var out := []
	for o in forests.tiles[k]:
		if in_radius.get(o, 0) < S.BASE_TREES_IN_RADIUS:
			continue
		var ok := true
		for t in _footprint(o, fsize):
			if forests.at(t) != k or not _is_forest_floor(t) or is_blocked(t) or occupied.has(t):
				ok = false
				break
			if gap != null and gap[t.y * map_size.x + t.x] < S.BASE_GAP_TILES:
				ok = false
				break
		if ok:
			out.append(o)
	return out


func _spawn_base(o: Vector2i, k: int, second: bool) -> void:
	var id := _next_faction
	_next_faction += 1
	var color := Color.from_hsv(fposmod(0.52 + id * 0.381966, 1.0), 0.7, 1.0)
	var f = FactionScript.new(id, "orc %d" % (id + 1), color, self)
	factions.append(f)
	f.main_flag = place_building(f, BuildingScript.Kind.MAIN, o)
	f.main_flag.built = true
	f.main_flag.progress = BuildingScript.BUILD_WORK
	f.main_flag._refresh_look()
	_recompute_territory(f)
	for i in START_ORCS:
		spawn_orc(f)
	base_events.append({"time": game_time, "faction": f.name, "forest": k,
		"trees": forest_trees[k], "second": second})
	print("BASE %s at %.1fs in forest %d (%d tiles, %d trees)%s" % [
		f.name, game_time, k, forests.tiles[k].size(), forest_trees[k], " (further base)" if second else ""])
	_update_vision()


# --- Milestone 3 methods that assumed its fixed map or two factions --------

## Same as milestone 3, but any number of factions, each in its own colour.
func place_building(f, kind: int, origin: Vector2i) -> Node:
	var b := Node2D.new()
	b.set_script(BuildingScript)
	building_layer.add_child(b)
	var key: String = ["main", "expansion", "supply"][kind]
	var hit_key := key + "_hit"
	b.setup(self, f, kind, origin, _faction_tex(key, f), _faction_tex(hit_key, f) if TEX.has(hit_key) else null)
	for t in b.tiles():
		building_at[t] = b
		take_log(t)
	f.buildings.append(b)
	return b


## The cyan art with its cyan pixels repainted in the faction's colour.
func _faction_tex(key: String, f) -> Texture2D:
	var ck := [key, f.id]
	if _tex_cache.has(ck):
		return _tex_cache[ck]
	var img: Image = (TEX[key][0] as Texture2D).get_image()
	img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and absf(c.r - ART_CYAN.r) < 0.02 and absf(c.g - ART_CYAN.g) < 0.02 and absf(c.b - ART_CYAN.b) < 0.02:
				img.set_pixel(x, y, f.color)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[ck] = tex
	return tex


## Same as milestone 3; only the scan is limited to the flags' surroundings.
func _recompute_territory(f) -> void:
	f.territory.clear()
	for b in f.buildings:
		if not b.is_flag() or not b.built or b.dead:
			continue
		var r := int(ceil(b.radius))
		for y in range(b.origin.y - r, b.origin.y + b.size.y + r):
			for x in range(b.origin.x - r, b.origin.x + b.size.x + r):
				var t := Vector2i(x, y)
				if in_map(t) and not b.has_tile(t) and b.edge_distance(t) <= b.radius:
					f.territory[t] = true
	queue_redraw()


## Same as milestone 3, with water blocking like buildings do.
func _reach_from_main(f, extra: Dictionary) -> int:
	var start := []
	for t in f.main_flag.tiles():
		for d in DIRS:
			var n: Vector2i = t + d
			if f.territory.has(n) and not building_at.has(n) and not is_water(n) and not extra.has(n):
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
			if seen.has(n) or not f.territory.has(n) or building_at.has(n) or is_water(n) or extra.has(n):
				continue
			seen[n] = true
			start.append(n)
	return seen.size()


## Same as milestone 3; "the map's middle" is this map's middle.
func find_expansion_spot(f):
	var home: Vector2 = f.main_flag.centre()
	var target = _enemy_in_sight(f, home)
	if target == null:
		target = Vector2(map_size) / 2.0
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


## Same as milestone 3 (orcs die, buildings go), but nobody "wins": more
## bases can still spawn.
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
	print("FALLEN %s at %.1fs" % [f.name, game_time])
	queue_redraw()


## Same sight as milestone 3; with no player there is no fog or memory to update.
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
			for t in b.tiles():
				f.visible[t] = true
	queue_redraw()


## Same as milestone 3, counted for the summary.
func on_orc_died(o: Node) -> void:
	orc_deaths += 1
	super.on_orc_died(o)


func _update_hud() -> void:
	pass                                    # the terrain readout shows bases, orcs and trees


## Territory: a faint wash of each faction's colour and a 1px border.
func _draw() -> void:
	for f in factions:
		if not f.alive:
			continue
		var wash := Color(f.color, 0.18)
		for t in f.territory:
			var p := Vector2(t * TILE)
			draw_rect(Rect2(p, Vector2(TILE, TILE)), wash)
			if not f.territory.has(t + Vector2i.UP):
				draw_rect(Rect2(p, Vector2(TILE, 1)), f.color)
			if not f.territory.has(t + Vector2i.DOWN):
				draw_rect(Rect2(p + Vector2(0, TILE - 1), Vector2(TILE, 1)), f.color)
			if not f.territory.has(t + Vector2i.LEFT):
				draw_rect(Rect2(p, Vector2(1, TILE)), f.color)
			if not f.territory.has(t + Vector2i.RIGHT):
				draw_rect(Rect2(p + Vector2(TILE - 1, 0), Vector2(1, TILE)), f.color)


# --- Cacti (milestone 7) ---------------------------------------------------

## Free unsmoothed desert: desert land still at its starting smoothness, with
## nothing standing on it, no orc and no log.
func _free_cactus_tiles() -> Array:
	var out := []
	for t in desert_land:
		if map.smoothness[t.y * map_size.x + t.x] > S.SMOOTHNESS_DESERT + 1e-4:
			continue
		if is_blocked(t) or occupied.has(t) or ground_logs.has(t):
			continue
		out.append(t)
	return out


func _on_cactus_timer() -> void:
	var options := _free_cactus_tiles()
	if options.is_empty():
		return
	var t: Vector2i = options.pick_random()
	var c := Sprite2D.new()
	c.set_script(CactusScript)
	tree_layer.add_child(c)
	c.setup(self, t)
	cacti[t] = c


func remove_cactus(c: Node) -> void:
	cacti.erase(c.tile)
	c.queue_free()


# --- The orb (milestone 7) -------------------------------------------------

## At play start: the biggest connected patch of empty sand (no roots, nothing
## standing, not water nor touching it) that touches the desert gets an orb at
## its deepest point if it has ORB_PATCH_TILES tiles. One desert, so one orb.
func _spawn_orb() -> void:
	var n: int = map.count()
	var seen := PackedByteArray()
	seen.resize(n)
	var best: Array = []
	for start in n:
		if seen[start] or not _empty_sand(start):
			continue
		var patch: Array = []
		var queue: Array[int] = [start]
		seen[start] = 1
		var head := 0
		var touches_desert := false
		while head < queue.size():
			var i: int = queue[head]
			head += 1
			var t := Vector2i(i % map_size.x, i / map_size.x)
			patch.append(t)
			if map.region[i] == TerrainMap.Region.DESERT:
				touches_desert = true
			for d in DIRS:
				var q: Vector2i = t + d
				if not in_map(q):
					continue
				var j: int = q.y * map_size.x + q.x
				if not seen[j] and _empty_sand(j):
					seen[j] = 1
					queue.append(j)
		if touches_desert and patch.size() > best.size():
			best = patch
	orb_patch_tiles = best.size()
	if best.size() < S.ORB_PATCH_TILES:
		print("NO ORB: biggest empty-sand patch is %d tiles (needs %d)" % [best.size(), S.ORB_PATCH_TILES])
		return
	var origin = _deepest_spot(best)
	if origin == null:
		print("NO ORB: no room for its footprint on the %d-tile patch" % best.size())
		return
	orb = Node2D.new()
	orb.set_script(OrbScript)
	add_child(orb)
	orb.setup(self, origin)
	_smooth_disc(orb.centre(), S.ORB_SMOOTH_RADIUS)
	print("ORB at %s on a %d-tile empty-sand patch" % [origin, best.size()])


## Where the orb's footprint sits farthest from the patch's edge (steps to the
## nearest tile outside it), nearest the patch's middle among equals. Returns
## the footprint's top-left tile, or null if it fits nowhere.
func _deepest_spot(patch: Array):
	var depth := {}
	for t in patch:
		depth[t] = 0
	var ring: Array = []
	var mid := Vector2.ZERO
	for t in patch:
		mid += Vector2(t) / patch.size()
		for y in range(-1, 2):
			for x in range(-1, 2):
				if depth[t] == 0 and not depth.has(t + Vector2i(x, y)):
					depth[t] = 1
					ring.append(t)
	var head := 0
	while head < ring.size():
		var t: Vector2i = ring[head]
		head += 1
		for y in range(-1, 2):
			for x in range(-1, 2):
				var q := t + Vector2i(x, y)
				if depth.get(q, -1) == 0:
					depth[q] = depth[t] + 1
					ring.append(q)
	var best = null
	var best_depth := 0
	var best_d := INF
	for o in patch:
		var least := 1 << 30
		for t in _footprint(o, S.ORB_SIZE):
			least = mini(least, depth.get(t, 0))
		var d := (Vector2(o) + Vector2(S.ORB_SIZE) / 2.0).distance_squared_to(mid)
		if least > best_depth or (least == best_depth and least > 0 and d < best_d):
			best = o
			best_depth = least
			best_d = d
	return best


## Perfectly smooth ground under and around a newly arrived orb.
func _smooth_disc(c: Vector2, r: float) -> void:
	for y in range(int(floor(c.y - r)), int(ceil(c.y + r)) + 1):
		for x in range(int(floor(c.x - r)), int(ceil(c.x + r)) + 1):
			var t := Vector2i(x, y)
			if in_map(t) and not is_water(t) and (Vector2(t) + Vector2(0.5, 0.5)).distance_to(c) <= r:
				map.smoothness[y * map_size.x + x] = 1.0
	smooth_changed = true


func _empty_sand(i: int) -> bool:
	var t := Vector2i(i % map_size.x, i / map_size.x)
	if map.region[i] == TerrainMap.Region.WATER or map.roots[i] != 0.0 or is_blocked(t):
		return false
	for y in range(-1, 2):
		for x in range(-1, 2):
			if is_water(t + Vector2i(x, y)):
				return false
	return true


func on_orb_destroyed(o: Node) -> void:
	print("ORB destroyed at %.1fs" % game_time)
	o.queue_free()
	orb = null


func orbholder_count() -> int:
	return orb.orbholders.size() if orb != null else 0


# --- Orcs against orbholders (milestone 7b) ---------------------------------
# Orcs treat the orb like an enemy building and orbholders like enemy orcs, by
# milestone 3's rules: only what is in sight, only from their own territory.
# Orbholders and the orb float, so an orc can also be right under one.

var _by_tile := {}                          # Vector2i -> orbholder, rebuilt at most once a frame
var _by_tile_frame := -1


func _orbholder_at(t: Vector2i) -> Node:
	var now := Engine.get_process_frames()
	if now != _by_tile_frame:
		_by_tile_frame = now
		_by_tile.clear()
		if orb != null:
			for h in orb.orbholders:
				_by_tile[h.tile] = h
	var h = _by_tile.get(t)
	return h if h != null and is_instance_valid(h) and h.alive else null


func adjacent_enemy_orc(o: Node) -> Node:
	var foe = super.adjacent_enemy_orc(o)
	if foe != null or orb == null:
		return foe
	var here := _orbholder_at(o.tile)
	if here != null:
		return here
	for d in DIRS:
		var h := _orbholder_at(o.tile + d)
		if h != null:
			return h
	return null


func adjacent_building(o: Node, own: bool, sites_only: bool) -> Node:
	var b = super.adjacent_building(o, own, sites_only)
	if b != null or own or orb == null:
		return b
	if orb.has_tile(o.tile):
		return orb
	for d in DIRS:
		if orb.has_tile(o.tile + d):
			return orb
	return null


func enemy_building_tiles(f) -> Array:
	var out := super.enemy_building_tiles(f)
	if orb != null:
		for t in orb.tiles():
			if f.sees(t):
				out.append(t)
	return out


func enemy_orc_tiles(f) -> Array:
	var out := super.enemy_orc_tiles(f)
	if orb != null:
		for h in orb.orbholders:
			if f.sees(h.tile) and f.territory.has(h.tile):
				out.append(h.tile)
	return out


## Expansion aims at the orb too when it is in sight and nearer than any orc
## target, and at the nearest orbholder in sight when there is nothing else.
func _enemy_in_sight(f, home: Vector2):
	var best = super._enemy_in_sight(f, home)
	if orb == null:
		return best
	if orb.tiles().any(func(t): return f.sees(t)):
		if best == null or orb.centre().distance_squared_to(home) < best.distance_squared_to(home):
			return orb.centre()
	if best == null:
		for h in orb.orbholders:
			if f.sees(h.tile) and (best == null or h.pos.distance_squared_to(home) < best.distance_squared_to(home)):
				best = h.pos
	return best


# --- What orbholders ask of the world (milestone 7) ------------------------

func smoothness_at(t: Vector2i) -> float:
	return map.smoothness[t.y * map_size.x + t.x] if in_map(t) else 0.0


## The map edge and water stop a running orbholder without a hit.
func stops_orbholder(t: Vector2i) -> bool:
	return not in_map(t) or is_water(t)


## What a running orbholder would hit on tile t: a tree, cactus, building or
## orc. Orbholders, the orb and momentum drops are never in the way.
func thing_at(t: Vector2i):
	if cacti.has(t):
		return cacti[t]
	if trees.has(t):
		return trees[t]
	if building_at.has(t):
		return building_at[t]
	var o = occupied.get(t)
	if o != null and o.alive:
		return o
	return null


func orbholder_hits(o: Node, thing: Object, damage: int) -> void:
	if not is_instance_valid(thing):
		return
	if thing.get_script() == CactusScript:
		thing.hit(damage, o)                # thorns hurt back
	elif thing.get_script() == TreeScript:
		thing.hit(damage)
	elif thing.has_method("take_hit"):
		thing.take_hit(damage)


## Something to slam on t or the 8 tiles around it: hated things (cacti,
## orcs, orc buildings) first, then trees.
func destroyable_near(t: Vector2i):
	var fallback = null
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var q := t + Vector2i(dx, dy)
			var thing = thing_at(q)
			if thing == null:
				continue
			if thing.get_script() == TreeScript:
				if fallback == null:
					fallback = thing
				continue
			return thing
	return fallback


## Where aggro pulls a running orbholder at p: the nearest cactus, orc or orc
## building within AGGRO_RANGE_HATED, or tree within AGGRO_RANGE_OTHER.
func aggro_target(p: Vector2):
	var c := Vector2i(p.floor())
	var r := int(ceil(S.AGGRO_RANGE_HATED))
	var hated2: float = S.AGGRO_RANGE_HATED * S.AGGRO_RANGE_HATED
	var other2: float = S.AGGRO_RANGE_OTHER * S.AGGRO_RANGE_OTHER
	var best = null
	var best_d := INF
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var t := c + Vector2i(dx, dy)
			var centre := Vector2(t) + Vector2(0.5, 0.5)
			var d2 := centre.distance_squared_to(p)
			if d2 > hated2 or d2 >= best_d:
				continue
			var thing = thing_at(t)
			if thing == null:
				continue
			if thing.get_script() == TreeScript and d2 > other2:
				continue
			best = centre
			best_d = d2
	return best


## Raise the smoothness of every land tile within r of p by step, up to 1, and
## dry it by SMOOTH_DRYING. Roots can't stay above the moisture that feeds them,
## so forest floor thins to grass and then sand. Nothing wets it again.
func smooth_around(p: Vector2, r: float, step: float) -> void:
	var c := Vector2i(p.floor())
	var ri := int(ceil(r))
	for dy in range(-ri, ri + 1):
		for dx in range(-ri, ri + 1):
			var t := c + Vector2i(dx, dy)
			if not in_map(t) or is_water(t):
				continue
			if (Vector2(t) + Vector2(0.5, 0.5)).distance_to(p) > r:
				continue
			var i := t.y * map_size.x + t.x
			if map.smoothness[i] < 1.0:
				map.smoothness[i] = minf(1.0, map.smoothness[i] + step)
				tiles_smoothed += 1
			map.moisture[i] = maxf(0.0, map.moisture[i] - S.SMOOTH_DRYING)
			map.roots[i] = minf(map.roots[i], map.moisture[i])
	smooth_changed = true


## Tiles from `from` to `goal` (excluding `from`) around water and anything
## standing; empty if there is no such path (then it walks straight home).
func path_home(from: Vector2i, goal: Vector2i) -> Array:
	if from == goal:
		return []
	var w := map_size.x
	var came := PackedInt32Array()
	came.resize(map.count())
	came.fill(-1)
	var start := from.y * w + from.x
	var target := goal.y * w + goal.x
	came[start] = start
	var queue: Array[int] = [start]
	var head := 0
	while head < queue.size():
		var i: int = queue[head]
		head += 1
		if i == target:
			var out: Array = []
			while i != start:
				out.push_front(Vector2i(i % w, i / w))
				i = came[i]
			return out
		var t := Vector2i(i % w, i / w)
		for d in DIRS:
			var q: Vector2i = t + d
			if not in_map(q):
				continue
			var j := q.y * w + q.x
			if came[j] >= 0:
				continue
			if j != target and is_blocked(q):
				continue
			came[j] = i
			queue.append(j)
	return []


func drop_momentum(p: Vector2, amount: float) -> void:
	momentum_dropped += amount
	drops += 1
	var s := Sprite2D.new()
	s.texture = SPARK
	s.material = ColorKey
	s.position = p * TILE
	s.modulate = Color(1, 1, 1, 0.8)
	orbholder_layer.add_child(s)
	var tw := s.create_tween()
	tw.tween_interval(S.DROP_SECONDS)
	tw.tween_callback(func():
		drops -= 1
		s.queue_free())


func on_orbholder_died(_o: Node) -> void:
	orbholder_deaths += 1


## Every finished run, for the report.
func note_run(top: float) -> void:
	runs_total += 1
	best_top_speed = maxf(best_top_speed, top)
	if orb != null:
		peak_orbholders = maxi(peak_orbholders, orb.orbholders.size())
