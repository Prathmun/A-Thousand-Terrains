extends RefCounted
## Builds a terrain map one update at a time, so it can be watched on screen
## or run to the end in one go. Both paths call the same update(), so the same
## seed always gives the same map.
##
## Phases: placement (a few rows per update) -> cleanup -> moisture ->
## smoothness -> roots (one growth round per update, until nothing changes).

const S := preload("res://scripts/terrain_settings.gd")
const TerrainMap := preload("res://scripts/terrain_map.gd")
const Region = TerrainMap.Region

enum Phase { PLACEMENT, CLEANUP, MOISTURE, SMOOTHNESS, ROOTS, DONE }
const PHASE_NAMES := ["placement", "cleanup", "moisture", "smoothness", "roots", "done"]
const NEIGHBOURS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var map
var seed_value: int
var phase := Phase.PLACEMENT
var updates := 0                    # total updates so far
var compute_usec := 0               # time spent inside update(), summed

var water_start := 0.0              # degrees; wedge = [start, start + width)
var desert_start := 0.0

# Report numbers, filled in as generation runs.
var water_tiles_removed := 0        # from water patches under MIN_WATER_PATCH
var desert_tiles_removed := 0       # desert specks cut off from the main body
var roots_rounds := 0
var unreached_open_tiles := 0       # open land roots never reached

var _noises: Array = []
var _row := 0
var _settled := PackedByteArray()


func _init(p_seed: int, map_size: Vector2i) -> void:
	seed_value = p_seed
	map = TerrainMap.new(map_size)
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	water_start = rng.randf() * 360.0
	# The desert goes somewhere in the 270 degrees the water leaves free.
	var slack: float = 360.0 - S.WATER_WEDGE_DEGREES - S.DESERT_WEDGE_DEGREES
	desert_start = fposmod(water_start + S.WATER_WEDGE_DEGREES + rng.randf() * slack, 360.0)
	for i in S.NOISE_SCALES.size():
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
		n.seed = p_seed * 3 + i
		n.frequency = 1.0 / S.NOISE_SCALES[i]
		_noises.append(n)
	_settled.resize(map.count())


func is_done() -> bool:
	return phase == Phase.DONE


func phase_name() -> String:
	return PHASE_NAMES[phase]


func update() -> void:
	if phase == Phase.DONE:
		return
	var t0 := Time.get_ticks_usec()
	match phase:
		Phase.PLACEMENT: _place_rows()
		Phase.CLEANUP: _cleanup()
		Phase.MOISTURE: _compute_moisture()
		Phase.SMOOTHNESS: _set_smoothness()
		Phase.ROOTS: _grow_roots()
	updates += 1
	compute_usec += Time.get_ticks_usec() - t0


func run_to_end() -> void:
	while phase != Phase.DONE:
		update()


func fraction(r: int) -> float:
	var c := 0
	for v in map.region:
		if v == r:
			c += 1
	return float(c) / map.count()


# --- Placement ---------------------------------------------------------------

func _wobble(x: int, y: int) -> float:
	var sum := 0.0
	for i in _noises.size():
		sum += _noises[i].get_noise_2d(x, y) * S.NOISE_WEIGHTS[i]
	return clampf(sum, -1.0, 1.0) * S.ANGLE_WOBBLE_DEGREES


static func _in_wedge(angle: float, start: float, width: float) -> bool:
	return fposmod(angle - start, 360.0) < width


func _place_rows() -> void:
	var w: int = map.size.x
	var h: int = map.size.y
	var cx := (w - 1) * 0.5
	var cy := (h - 1) * 0.5
	var end := mini(_row + S.PLACEMENT_ROWS_PER_UPDATE, h)
	for y in range(_row, end):
		for x in w:
			var i: int = map.index(x, y)
			var angle := rad_to_deg(atan2(y - cy, x - cx)) + _wobble(x, y)
			if _in_wedge(angle, water_start, S.WATER_WEDGE_DEGREES):
				map.region[i] = Region.WATER
				map.water[i] = 1.0
			elif _in_wedge(angle, desert_start, S.DESERT_WEDGE_DEGREES):
				map.region[i] = Region.DESERT
				map.water[i] = 0.0
			else:
				map.region[i] = Region.OPEN
				map.water[i] = 0.0
	_row = end
	if _row >= h:
		phase = Phase.CLEANUP


# --- Cleanup -----------------------------------------------------------------

## 4-connected patches of one region, as arrays of tile indices.
func _patches(r: int) -> Array:
	var seen := PackedByteArray()
	seen.resize(map.count())
	var out: Array = []
	for start in map.count():
		if seen[start] or map.region[start] != r:
			continue
		var patch: Array[int] = [start]
		seen[start] = 1
		var k := 0
		while k < patch.size():
			var i: int = patch[k]
			k += 1
			var p := Vector2i(i % map.size.x, i / map.size.x)
			for d in NEIGHBOURS:
				var q := p + d
				if q.x < 0 or q.y < 0 or q.x >= map.size.x or q.y >= map.size.y:
					continue
				var j: int = map.index(q.x, q.y)
				if not seen[j] and map.region[j] == r:
					seen[j] = 1
					patch.append(j)
		out.append(patch)
	return out


func _cleanup() -> void:
	# Water patches smaller than MIN_WATER_PATCH become open land.
	for patch in _patches(Region.WATER):
		if patch.size() < S.MIN_WATER_PATCH:
			for i in patch:
				map.region[i] = Region.OPEN
				map.water[i] = 0.0
			water_tiles_removed += patch.size()
	# The desert is one body: keep its largest patch, the rest becomes open land.
	var deserts := _patches(Region.DESERT)
	var biggest := -1
	for k in deserts.size():
		if biggest < 0 or deserts[k].size() > deserts[biggest].size():
			biggest = k
	for k in deserts.size():
		if k != biggest:
			for i in deserts[k]:
				map.region[i] = Region.OPEN
			desert_tiles_removed += deserts[k].size()
	phase = Phase.MOISTURE


# --- Moisture ----------------------------------------------------------------

const _FAR := 1e20


## Exact squared distance transform along one line (Felzenszwalb & Huttenlocher).
static func _edt_1d(f: PackedFloat32Array) -> PackedFloat32Array:
	var n := f.size()
	var d := PackedFloat32Array()
	d.resize(n)
	var v := PackedInt32Array()
	v.resize(n)
	var z := PackedFloat32Array()
	z.resize(n + 1)
	var k := 0
	v[0] = 0
	z[0] = -_FAR
	z[1] = _FAR
	for q in range(1, n):
		var s := ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2.0 * q - 2.0 * v[k])
		while s <= z[k]:
			k -= 1
			s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2.0 * q - 2.0 * v[k])
		k += 1
		v[k] = q
		z[k] = s
		z[k + 1] = _FAR
	k = 0
	for q in n:
		while z[k + 1] < q:
			k += 1
		d[q] = (q - v[k]) * (q - v[k]) + f[v[k]]
	return d


func _compute_moisture() -> void:
	var w: int = map.size.x
	var h: int = map.size.y
	var sq := PackedFloat32Array()
	sq.resize(map.count())
	var col := PackedFloat32Array()
	col.resize(h)
	for x in w:
		for y in h:
			col[y] = 0.0 if map.region[map.index(x, y)] == Region.WATER else _FAR
		var out := _edt_1d(col)
		for y in h:
			sq[map.index(x, y)] = out[y]
	var row := PackedFloat32Array()
	row.resize(w)
	for y in h:
		for x in w:
			row[x] = sq[map.index(x, y)]
		var out := _edt_1d(row)
		for x in w:
			var i: int = map.index(x, y)
			var dd := sqrt(out[x]) / S.MOISTURE_FALLOFF
			var m := 1.0 / (1.0 + dd * dd)
			if map.region[i] == Region.DESERT:
				m *= S.DESERT_MOISTURE_FACTOR
			map.moisture[i] = m
	phase = Phase.SMOOTHNESS


# --- Smoothness --------------------------------------------------------------

func _set_smoothness() -> void:
	for i in map.count():
		map.smoothness[i] = S.SMOOTHNESS_DESERT if map.region[i] == Region.DESERT else S.SMOOTHNESS_OTHER
	phase = Phase.ROOTS


# --- Roots -------------------------------------------------------------------

func _reached(i: int) -> bool:
	var p := Vector2i(i % map.size.x, i / map.size.x)
	for d in NEIGHBOURS:
		var q := p + d
		if q.x < 0 or q.y < 0 or q.x >= map.size.x or q.y >= map.size.y:
			continue
		var j: int = map.index(q.x, q.y)
		var r: int = map.region[j]
		if r == Region.WATER:
			return true
		if r == Region.OPEN and map.roots[j] > 0.0 and map.roots[j] >= S.ROOTS_SPREAD_FRACTION * map.moisture[j]:
			return true
	return false


func _grow_roots() -> void:
	# Every tile reads last round's roots, so the order tiles are visited in
	# never changes the result.
	var next: PackedFloat32Array = map.roots.duplicate()
	var changed := false
	for i in map.count():
		if _settled[i] or map.region[i] != Region.OPEN or not _reached(i):
			continue
		var target: float = map.moisture[i]
		var r: float = map.roots[i]
		r += S.ROOTS_GROWTH_RATE * (target - r)
		if absf(target - r) < S.ROOTS_SETTLE:
			r = target
			_settled[i] = 1
		next[i] = r
		changed = true
	map.roots = next
	if changed:
		roots_rounds += 1
		return
	for i in map.count():
		if map.region[i] == Region.OPEN and not _settled[i]:
			unreached_open_tiles += 1
	phase = Phase.DONE
