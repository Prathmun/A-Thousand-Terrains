extends RefCounted
## Builds a terrain map one update at a time, so it can be watched on screen
## or run to the end in one go. Both paths call the same update(), so the same
## seed always gives the same map.
##
## Phases: placement (desert wedge, a few rows per update) -> cleanup (desert
## kept as one body) -> collapse (water by wave function collapse, a few tiles
## per update) -> moisture -> smoothness -> roots (one growth round per update,
## until nothing changes).
##
## If the collapse reaches a dead end (a tile with no piece left that fits its
## neighbours), generation stops in the STALLED phase and says where. Nothing
## retries or patches it over.

const S := preload("res://scripts/terrain_settings.gd")
const TerrainMap := preload("res://scripts/terrain_map.gd")
const Pieces := preload("res://scripts/terrain_pieces.gd")
const Region = TerrainMap.Region

enum Phase { PLACEMENT, CLEANUP, COLLAPSE, MOISTURE, SMOOTHNESS, ROOTS, DONE, STALLED }
const PHASE_NAMES := ["placement", "cleanup", "collapse", "moisture", "smoothness", "roots", "done", "STALLED"]
const NEIGHBOURS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

var map
var seed_value: int
var phase := Phase.PLACEMENT
var updates := 0                    # total updates so far
var compute_usec := 0               # time spent inside update(), summed

var desert_start := 0.0             # degrees; wedge = [start, start + width)

# Report numbers, filled in as generation runs.
var desert_tiles_removed := 0       # desert specks cut off from the main body
var collapse_choices := 0           # tiles given a piece by a weighted choice
var water_tiles := 0                # decided water tiles so far
var piece_tiles := {}               # piece name -> tiles it covers
var stall_tile := Vector2i(-1, -1)  # where the collapse hit a dead end
var stall_reason := ""
var roots_rounds := 0
var unreached_open_tiles := 0       # open land roots never reached

var _noises: Array = []
var _row := 0
var _settled := PackedByteArray()
var _rng := RandomNumberGenerator.new()

# Wave function collapse state: per tile, a bit mask of the piece cells still
# possible there (see terrain_pieces.gd), how many, and which bucket it sits in.
var _pieces
var _domain := PackedInt64Array()
var _options := PackedByteArray()
var _buckets: Array = []            # _buckets[k]: undecided tiles with k options left
var _bucket_pos := PackedInt32Array()
var _allowed_cache: Array = [{}, {}, {}, {}]
var _bit_index := {}                # 1 << c -> c
var _collapse_started := false


func _init(p_seed: int, map_size: Vector2i) -> void:
	seed_value = p_seed
	map = TerrainMap.new(map_size)
	_rng.seed = p_seed
	# Same two draws as milestone 4, so each seed's desert sits where it did
	# then (90 degrees was the old water wedge, which the desert used to follow).
	var old_water_start := _rng.randf() * 360.0
	var slack: float = 360.0 - 90.0 - S.DESERT_WEDGE_DEGREES
	desert_start = fposmod(old_water_start + 90.0 + _rng.randf() * slack, 360.0)
	for i in S.NOISE_SCALES.size():
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
		n.seed = p_seed * 3 + i
		n.frequency = 1.0 / S.NOISE_SCALES[i]
		_noises.append(n)
	_settled.resize(map.count())
	_pieces = Pieces.new()
	for c in _pieces.count:
		_bit_index[1 << c] = c
	for name in S.PIECE_WEIGHTS:
		piece_tiles[name] = 0


func is_done() -> bool:
	return phase == Phase.DONE or phase == Phase.STALLED


func is_stalled() -> bool:
	return phase == Phase.STALLED


func phase_name() -> String:
	return PHASE_NAMES[phase]


func update() -> void:
	if is_done():
		return
	var t0 := Time.get_ticks_usec()
	match phase:
		Phase.PLACEMENT: _place_rows()
		Phase.CLEANUP: _cleanup()
		Phase.COLLAPSE: _collapse_some()
		Phase.MOISTURE: _compute_moisture()
		Phase.SMOOTHNESS: _set_smoothness()
		Phase.ROOTS: _grow_roots()
	updates += 1
	compute_usec += Time.get_ticks_usec() - t0


func run_to_end() -> void:
	while not is_done():
		update()


func fraction(r: int) -> float:
	var c := 0
	for v in map.region:
		if v == r:
			c += 1
	return float(c) / map.count()


func water_fraction() -> float:
	return float(water_tiles) / map.count()


# --- Placement: the desert wedge ----------------------------------------------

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
			var in_desert := _in_wedge(angle, desert_start, S.DESERT_WEDGE_DEGREES)
			map.desert[i] = 1 if in_desert else 0
			map.region[i] = Region.DESERT if in_desert else Region.OPEN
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
	# The desert is one body: keep its largest patch, the rest becomes open land.
	# (Runs before the collapse, so rivers crossing the desert don't split it.)
	var deserts := _patches(Region.DESERT)
	var biggest := -1
	for k in deserts.size():
		if biggest < 0 or deserts[k].size() > deserts[biggest].size():
			biggest = k
	for k in deserts.size():
		if k != biggest:
			for i in deserts[k]:
				map.region[i] = Region.OPEN
				map.desert[i] = 0
			desert_tiles_removed += deserts[k].size()
	phase = Phase.COLLAPSE


# --- Collapse: water by wave function collapse -------------------------------

const _DX := [0, 1, 0, -1]          # N E S W, matching terrain_pieces.gd
const _DY := [-1, 0, 1, 0]


func _start_collapse() -> void:
	_collapse_started = true
	var n: int = map.count()
	var w: int = map.size.x
	var h: int = map.size.y
	_domain.resize(n)
	_options.resize(n)
	_bucket_pos.resize(n)
	_buckets.clear()
	for k in _pieces.count + 1:
		_buckets.append([])
	# Pieces that need a partner tile beyond the map edge can't sit on that edge.
	var edge_cut: Array[int] = []
	for d in 4:
		edge_cut.append(_pieces.joined_mask(d))
	var stack: Array[int] = []
	for y in h:
		for x in w:
			var i: int = map.index(x, y)
			var m: int = _pieces.full_mask
			var on_edge := false
			for d in 4:
				var nx: int = x + _DX[d]
				var ny: int = y + _DY[d]
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					m &= ~edge_cut[d]
					on_edge = true
			_bucket_pos[i] = -1
			_domain[i] = 0
			if m == 0:
				_stall(Vector2i(x, y), "no piece fits on the map edge here")
				return
			_set_domain(i, m)
			if on_edge:
				stack.append(i)
	_propagate(stack)


func _collapse_some() -> void:
	if not _collapse_started:
		_start_collapse()
		return
	for k in S.COLLAPSE_STEPS_PER_UPDATE:
		if phase != Phase.COLLAPSE:
			return
		# The most constrained undecided tile: fewest pieces left, ties by seed.
		var s := 2
		while s < _buckets.size() and (_buckets[s] as Array).is_empty():
			s += 1
		if s >= _buckets.size():
			phase = Phase.MOISTURE
			return
		var bucket: Array = _buckets[s]
		var i: int = bucket[_rng.randi_range(0, bucket.size() - 1)]
		var c := _pick_weighted(_domain[i])
		collapse_choices += 1
		_set_domain(i, 1 << c)
		_propagate([i])


func _pick_weighted(m: int) -> int:
	var total := 0.0
	for c in _pieces.count:
		if m & (1 << c):
			total += _pieces.weights[c]
	var r := _rng.randf() * total
	var last := -1
	for c in _pieces.count:
		if m & (1 << c):
			last = c
			r -= _pieces.weights[c]
			if r < 0.0:
				return c
	return last


## Pieces that may sit in direction d of a tile whose options are m.
func _allowed(m: int, d: int) -> int:
	var cache: Dictionary = _allowed_cache[d]
	if cache.has(m):
		return cache[m]
	var a := 0
	var row: PackedInt64Array = _pieces.compat[d]
	for c in _pieces.count:
		if m & (1 << c):
			a |= row[c]
	cache[m] = a
	return a


## Narrow neighbours until nothing changes; stops the collapse on a dead end.
func _propagate(stack: Array) -> void:
	var w: int = map.size.x
	var h: int = map.size.y
	while not stack.is_empty():
		var i: int = stack.pop_back()
		var x := i % w
		var y := i / w
		for d in 4:
			var nx: int = x + _DX[d]
			var ny: int = y + _DY[d]
			if nx < 0 or ny < 0 or nx >= w or ny >= h:
				continue
			var j := ny * w + nx
			var old: int = _domain[j]
			var m: int = old & _allowed(_domain[i], d)
			if m == old:
				continue
			if m == 0:
				_stall(Vector2i(nx, ny), "no piece fits between its neighbours")
				return
			_set_domain(j, m)
			stack.append(j)


func _set_domain(i: int, m: int) -> void:
	if _bucket_pos[i] >= 0:
		_bucket_remove(i)
	_domain[i] = m
	var n := 0
	var t := m
	while t != 0:
		t &= t - 1
		n += 1
	_options[i] = n
	if n >= 2:
		var b: Array = _buckets[n]
		_bucket_pos[i] = b.size()
		b.append(i)
	elif n == 1:
		_decide(i, _bit_index[m])


func _bucket_remove(i: int) -> void:
	var b: Array = _buckets[_options[i]]
	var p := _bucket_pos[i]
	var last: int = b[b.size() - 1]
	b[p] = last
	_bucket_pos[last] = p
	b.pop_back()
	_bucket_pos[i] = -1


func _decide(i: int, c: int) -> void:
	map.decided[i] = 1
	piece_tiles[_pieces.names[c]] += 1
	if _pieces.is_water[c]:
		map.water[i] = 1.0
		map.region[i] = Region.WATER
		water_tiles += 1
	else:
		map.water[i] = 0.0
		map.region[i] = Region.DESERT if map.desert[i] else Region.OPEN


func _stall(tile: Vector2i, reason: String) -> void:
	stall_tile = tile
	stall_reason = reason
	phase = Phase.STALLED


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
