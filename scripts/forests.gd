extends RefCounted
## Forests: a forest is a connected patch (4 neighbours) of forest floor tiles
## on the finished map. Found once when play starts; the map doesn't change.

const S := preload("res://scripts/terrain_settings.gd")

var size: Vector2i
var forest_of := PackedInt32Array()     # per tile: forest index, or -1 if not forest floor
var tiles: Array = []                   # per forest: Array of Vector2i
var label_tile: Array[Vector2i] = []    # per forest: its tile nearest the forest's middle


func _init(map) -> void:
	size = map.size
	var n: int = map.count()
	forest_of.resize(n)
	forest_of.fill(-1)
	var is_floor := PackedByteArray()
	is_floor.resize(n)
	for i in n:
		if map.decided[i] and S.type_of(map.water[i], map.roots[i]) == S.Type.FOREST_FLOOR:
			is_floor[i] = 1
	for start in n:
		if not is_floor[start] or forest_of[start] >= 0:
			continue
		var k := tiles.size()
		var patch: Array = []
		var queue: Array[int] = [start]
		forest_of[start] = k
		var head := 0
		var sum := Vector2.ZERO
		while head < queue.size():
			var i: int = queue[head]
			head += 1
			var t := Vector2i(i % size.x, i / size.x)
			patch.append(t)
			sum += Vector2(t)
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var q: Vector2i = t + d
				if q.x < 0 or q.y < 0 or q.x >= size.x or q.y >= size.y:
					continue
				var j: int = q.y * size.x + q.x
				if is_floor[j] and forest_of[j] < 0:
					forest_of[j] = k
					queue.append(j)
		tiles.append(patch)
		var mid := sum / patch.size()
		var best: Vector2i = patch[0]
		for t in patch:
			if Vector2(t).distance_squared_to(mid) < Vector2(best).distance_squared_to(mid):
				best = t
		label_tile.append(best)


func count() -> int:
	return tiles.size()


## Forest index at tile t, or -1.
func at(t: Vector2i) -> int:
	if t.x < 0 or t.y < 0 or t.x >= size.x or t.y >= size.y:
		return -1
	return forest_of[t.y * size.x + t.x]
