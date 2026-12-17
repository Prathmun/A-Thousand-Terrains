extends RefCounted
## The pieces wave function collapse lays down. A piece covers one tile, or a
## block of tiles for the two-tile-wide rivers, and declares which of its outer
## edges are water. Touching edges must agree (water meets water, land meets
## land), so rivers connect up and run into open water.
##
## Collapse decides one tile at a time, so each rotation of each piece is split
## into one "cell" per tile it covers. The edges between a piece's own tiles get
## a join label that only the matching tile of that piece has, which keeps the
## piece whole. Weights come from PIECE_WEIGHTS in terrain_settings.gd.

const S := preload("res://scripts/terrain_settings.gd")

const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]  # N E S W
enum { N, E, SOUTH, W }
const LAND := 0
const WATER := 1                    # edge labels from 2 up are joins inside one piece

## Each shape: tiles it covers, and its water edges as [tile, direction].
## Every other outer edge is land. Drawn in one rotation; the other three
## rotations are made below.
const SHAPES := [
	{"name": "land", "water": false, "tiles": [Vector2i(0, 0)], "open": []},
	{"name": "open water", "water": true, "tiles": [Vector2i(0, 0)],
		"open": [[Vector2i(0, 0), N], [Vector2i(0, 0), E], [Vector2i(0, 0), SOUTH], [Vector2i(0, 0), W]]},
	{"name": "river 1 straight", "water": true, "tiles": [Vector2i(0, 0)],
		"open": [[Vector2i(0, 0), N], [Vector2i(0, 0), SOUTH]]},
	{"name": "river 1 bend", "water": true, "tiles": [Vector2i(0, 0)],
		"open": [[Vector2i(0, 0), N], [Vector2i(0, 0), E]]},
	{"name": "river 1 fork", "water": true, "tiles": [Vector2i(0, 0)],
		"open": [[Vector2i(0, 0), N], [Vector2i(0, 0), E], [Vector2i(0, 0), SOUTH]]},
	{"name": "river 1 end", "water": true, "tiles": [Vector2i(0, 0)],
		"open": [[Vector2i(0, 0), N]]},
	# Two tiles wide: a 2x1 strip, or a 2x2 block where the river turns or splits.
	{"name": "river 2 straight", "water": true, "tiles": [Vector2i(0, 0), Vector2i(1, 0)],
		"open": [[Vector2i(0, 0), N], [Vector2i(1, 0), N], [Vector2i(0, 0), SOUTH], [Vector2i(1, 0), SOUTH]]},
	{"name": "river 2 bend", "water": true,
		"tiles": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
		"open": [[Vector2i(0, 0), N], [Vector2i(1, 0), N], [Vector2i(1, 0), E], [Vector2i(1, 1), E]]},
	{"name": "river 2 fork", "water": true,
		"tiles": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)],
		"open": [[Vector2i(0, 0), N], [Vector2i(1, 0), N], [Vector2i(1, 0), E], [Vector2i(1, 1), E],
			[Vector2i(0, 0), W], [Vector2i(0, 1), W]]},
	{"name": "river 2 end", "water": true, "tiles": [Vector2i(0, 0), Vector2i(1, 0)],
		"open": [[Vector2i(0, 0), N], [Vector2i(1, 0), N]]},
]

# One entry per cell (one tile of one rotation of one piece).
var names: Array[String] = []           # piece name
var is_water: Array[bool] = []
var weights := PackedFloat64Array()     # piece weight shared among its tiles
var edges: Array[PackedInt32Array] = [] # label per direction N E S W
var count := 0
var full_mask := 0                      # every cell whose piece weight is above 0
## compat[d][c]: mask of cells that may sit in direction d of cell c.
var compat: Array[PackedInt64Array] = []


func _init() -> void:
	var seen := {}
	var next_join := 2
	for shape in SHAPES:
		var tiles: Array = shape.tiles
		var open: Array = shape.open
		for r in 4:
			var rt := _normalize(tiles.map(func(t): return _rot(t, r)))
			var ro: Array = []
			var shift := _shift(tiles.map(func(t): return _rot(t, r)))
			for o in open:
				ro.append([_rot(o[0], r) - shift, (o[1] + r) % 4])
			var key := _key(rt, ro)
			if seen.has(key):
				continue
			seen[key] = true
			var joins := {}
			for t in rt:
				var e := PackedInt32Array([LAND, LAND, LAND, LAND])
				for d in 4:
					var nb: Vector2i = t + DIRS[d]
					if nb in rt:
						var jk := "%s|%s" % ([t, nb] if t < nb else [nb, t])
						if not joins.has(jk):
							joins[jk] = next_join
							next_join += 1
						e[d] = joins[jk]
					elif _has_opening(ro, t, d):
						e[d] = WATER
				names.append(shape.name)
				is_water.append(shape.water)
				weights.append(float(S.PIECE_WEIGHTS[shape.name]) / rt.size())
				edges.append(e)
	count = names.size()
	assert(count <= 62, "too many piece cells for a 64-bit mask")
	for c in count:
		if weights[c] > 0.0:
			full_mask |= 1 << c
	for d in 4:
		var row := PackedInt64Array()
		row.resize(count)
		for c in count:
			var m := 0
			for q in count:
				if edges[c][d] == edges[q][(d + 2) % 4]:
					m |= 1 << q
			row[c] = m
		compat.append(row)


## Cells with a join on side d: they need a partner tile there, so they can't
## sit on the map edge facing that way.
func joined_mask(d: int) -> int:
	var m := 0
	for c in count:
		if edges[c][d] >= 2:
			m |= 1 << c
	return m


static func _rot(t: Vector2i, r: int) -> Vector2i:
	for k in r:
		t = Vector2i(-t.y, t.x)     # 90 degrees clockwise (y points down)
	return t


static func _shift(ts: Array) -> Vector2i:
	var m := Vector2i(1 << 20, 1 << 20)
	for t in ts:
		m = Vector2i(mini(m.x, t.x), mini(m.y, t.y))
	return m


static func _normalize(ts: Array) -> Array:
	var s := _shift(ts)
	return ts.map(func(t): return t - s)


static func _key(ts: Array, os: Array) -> String:
	var a: Array = ts.map(func(t): return str(t))
	a.sort()
	var b: Array = os.map(func(o): return "%s/%d" % [o[0], o[1]])
	b.sort()
	return ",".join(a) + ";" + ",".join(b)


static func _has_opening(os: Array, t: Vector2i, d: int) -> bool:
	for o in os:
		if o[0] == t and o[1] == d:
			return true
	return false
