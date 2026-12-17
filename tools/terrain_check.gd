extends SceneTree
## Headless check: `godot --headless --path . --script res://tools/terrain_check.gd -- --seed=N`
## Generates the map watched (one update at a time) and instantly, confirms both
## give the same map, and prints what came out: water share, collapse dead ends,
## tiles per piece, and the water bodies.

const S := preload("res://scripts/terrain_settings.gd")
const Generator := preload("res://scripts/terrain_generator.gd")


func _init() -> void:
	var seeds: Array[int] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			seeds.append(arg.trim_prefix("--seed=").to_int())
	if seeds.is_empty():
		seeds = [S.SEED]
	for s in seeds:
		var a = Generator.new(s, S.MAP_SIZE)
		a.run_to_end()
		var b = Generator.new(s, S.MAP_SIZE)
		while not b.is_done():
			b.update()
		var c = Generator.new(s, S.MAP_SIZE)
		c.run_to_end()
		print("seed %d: same map %s, repeat %s | %d updates (%d collapse choices, %d roots rounds), %d ms compute" % [
			s, a.map.fingerprint() == b.map.fingerprint(), a.map.fingerprint() == c.map.fingerprint(),
			a.updates, a.collapse_choices, a.roots_rounds, a.compute_usec / 1000])
		if a.is_stalled():
			print("  STALLED: collapse dead end at (%d, %d): %s" % [a.stall_tile.x, a.stall_tile.y, a.stall_reason])
		print("  water %.1f%%  desert land %.1f%%  open %.1f%%  | desert specks %d, unreached open %d" % [
			a.fraction(1) * 100, a.fraction(2) * 100, a.fraction(0) * 100,
			a.desert_tiles_removed, a.unreached_open_tiles])
		var in_desert := 0
		for i in a.map.count():
			if a.map.desert[i] and a.map.region[i] == 1:
				in_desert += 1
		var bodies: Array = a._patches(1)
		var sizes: Array = bodies.map(func(p): return p.size())
		sizes.sort()
		sizes.reverse()
		var small := sizes.filter(func(n): return n < 12).size()
		print("  water bodies %d, largest %s, under 12 tiles %d | water tiles in the desert %d" % [
			sizes.size(), str(sizes.slice(0, 5)), small, in_desert])
		var parts: Array = []
		for name in a.piece_tiles:
			parts.append("%s %d" % [name, a.piece_tiles[name]])
		print("  tiles per piece: " + ", ".join(parts))
		var types := [0, 0, 0, 0]
		for i in a.map.count():
			types[S.type_of(a.map.water[i], a.map.roots[i])] += 1
		var n: float = a.map.count()
		print("  types: water %.1f%%  sand %.1f%%  grass %.1f%%  forest floor %.1f%%" % [
			types[0] / n * 100, types[1] / n * 100, types[2] / n * 100, types[3] / n * 100])
	quit()
