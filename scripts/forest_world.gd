extends "res://scripts/world.gd"
## Milestone 6: play on the generated map. Trees grow on forest floor, orc
## bases spawn out of forests by Prathmun's rules (terrain_settings.gd, Play),
## and every base is its own faction. None are allied.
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

var map                                     # the finished TerrainMap
var map_size: Vector2i
var forests                                 # Forests
var forest_trees := PackedInt32Array()      # trees standing in each forest
var water := PackedByteArray()              # 1 on water tiles
var floor_tiles: Array[Vector2i] = []       # every forest floor tile
var base_events: Array = []                 # {time, faction, forest, trees, second}
var orc_deaths := 0
var _next_faction := 0
var _tex_cache := {}                        # [key, faction id] -> texture


## Call before adding to the tree.
func setup(p_map, p_seed: int) -> void:
	map = p_map
	map_size = map.size
	seed(p_seed)
	forests = Forests.new(map)
	forest_trees.resize(forests.count())
	water.resize(map.count())
	for i in map.count():
		water[i] = 1 if map.region[i] == TerrainMap.Region.WATER else 0
	for f in forests.tiles:
		for t in f:
			floor_tiles.append(t)


func _ready() -> void:
	reveal = true                           # no player yet: everything is shown, no fog
	$HUD.visible = false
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
	return trees.has(t) or building_at.has(t) or is_water(t)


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
		out.append(t)
	return out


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
			if forests.at(t) != k or is_blocked(t) or occupied.has(t):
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
