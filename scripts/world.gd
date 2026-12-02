extends Node2D
## The orc flag in the middle of a tile map, the faction's radius around it,
## pine trees that grow inside the radius, and orcs that harvest them for logs.

const TILE := 8
const MAP_SIZE := Vector2i(40, 22)          # 320 x 176 px; fits the 320x180 viewport
const FLAG_SIZE := Vector2i(2, 3)           # flag covers 2x3 tiles (16x24 px banner)
const RADIUS_TILES := 6                     # faction radius, measured out from the flag's edge
const ORC_COUNT := 3

const TREE_START := 4                       # trees on the map at the start
const TREE_MAX := 10                        # no new trees past this many
const TREE_SPAWN_SECONDS := 5.0             # one new tree every this many seconds (while under max)

const GROUND_COLOR := Color("151616")       # outside the radius, darker
const RADIUS_COLOR := Color("222323")       # inside the radius; matches the stock tiles' own background
const EDGE_COLOR := Color("4a5252")         # 1px line along the radius border

const OrcScene := preload("res://scenes/orc.tscn")
const TreeScript := preload("res://scripts/tree.gd")
const LogTexture := preload("res://art/logs/log-B-cut-end.png")
const ColorKey := preload("res://shaders/color_key.tres")
const DIRS: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]

## Top-left tile of the flag. Computed so the 2x3 flag sits at the map's centre
## (the map is 22 tiles tall, so it sits half a tile above true centre).
var flag_origin: Vector2i = (MAP_SIZE - FLAG_SIZE) / 2
## Tiles an orc may stand on: inside the radius, not under the flag.
var walkable: Dictionary = {}               # Vector2i -> true
## Tiles currently claimed by an orc (its position or the tile it is moving to).
var occupied: Dictionary = {}               # Vector2i -> Node
## Trees by tile. A tree blocks its tile.
var trees: Dictionary = {}                  # Vector2i -> tree node
## Logs lying on the ground, by tile. Orcs can walk over them.
var ground_logs: Dictionary = {}            # Vector2i -> Sprite2D
## Logs delivered to the flag.
var log_count := 0

@onready var flag: Sprite2D = $Flag
@onready var orcs: Node2D = $Orcs
@onready var tree_layer: Node2D = $Trees
@onready var log_layer: Node2D = $Logs
@onready var log_label: Label = $HUD/LogCount


func _ready() -> void:
	randomize()
	_build_walkable()
	flag.position = Vector2(flag_origin * TILE)
	for i in TREE_START:
		_spawn_tree()
	_spawn_orcs()
	var timer := Timer.new()
	timer.wait_time = TREE_SPAWN_SECONDS
	timer.timeout.connect(_on_spawn_timer)
	add_child(timer)
	timer.start()
	_update_label()
	queue_redraw()
	_maybe_take_screenshot()


func is_flag_tile(t: Vector2i) -> bool:
	return t.x >= flag_origin.x and t.x < flag_origin.x + FLAG_SIZE.x \
		and t.y >= flag_origin.y and t.y < flag_origin.y + FLAG_SIZE.y


## A tile is inside the radius when its centre lies within RADIUS_TILES of the
## flag's edge, i.e. a rounded square around the flag.
func in_radius(t: Vector2i) -> bool:
	var c := Vector2(t) + Vector2(0.5, 0.5)
	var lo := Vector2(flag_origin)
	var hi := Vector2(flag_origin + FLAG_SIZE)
	var nearest := Vector2(clampf(c.x, lo.x, hi.x), clampf(c.y, lo.y, hi.y))
	return c.distance_to(nearest) <= RADIUS_TILES


func _build_walkable() -> void:
	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			var t := Vector2i(x, y)
			if in_radius(t) and not is_flag_tile(t):
				walkable[t] = true


func can_enter(t: Vector2i) -> bool:
	return walkable.has(t) and not trees.has(t) and not occupied.has(t)


func is_next_to_flag(t: Vector2i) -> bool:
	for d in DIRS:
		if is_flag_tile(t + d):
			return true
	return false


## Walkable tiles touching the flag: where orcs hand in logs.
func flag_side_tiles() -> Dictionary:
	var out := {}
	for t in walkable:
		if is_next_to_flag(t):
			out[t] = true
	return out


## Open tiles next to any tree: where an orc can stand to slam it.
func tree_side_tiles() -> Dictionary:
	var out := {}
	for t in trees:
		for d in DIRS:
			if walkable.has(t + d) and not trees.has(t + d):
				out[t + d] = true
	return out


func tree_next_to(t: Vector2i) -> Node:
	for d in DIRS:
		if trees.has(t + d):
			return trees[t + d]
	return null


## First step on a shortest path from `from` to any tile in `goals`, moving
## only through tiles an orc can enter. Returns `from` if there is no path.
func next_step(from: Vector2i, goals: Dictionary) -> Vector2i:
	if goals.has(from):
		return from
	var came: Dictionary = {from: from}
	var queue: Array[Vector2i] = [from]
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for d in DIRS:
			var n: Vector2i = cur + d
			if came.has(n) or not can_enter(n):
				continue
			came[n] = cur
			if goals.has(n):
				while came[n] != from:
					n = came[n]
				return n
			queue.append(n)
	return from


## Drop a log on the nearest free tile next to `t` (spreading outward if the
## neighbours are full).
func drop_log_near(t: Vector2i) -> void:
	var seen := {t: true}
	var queue: Array[Vector2i] = [t]
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		for d in DIRS:
			var n: Vector2i = cur + d
			if seen.has(n) or not walkable.has(n):
				continue
			seen[n] = true
			if not trees.has(n) and not ground_logs.has(n):
				var s := Sprite2D.new()
				s.texture = LogTexture
				s.material = ColorKey
				s.centered = false
				s.position = Vector2(n * TILE)
				log_layer.add_child(s)
				ground_logs[n] = s
				return
			queue.append(n)


func take_log(t: Vector2i) -> void:
	if ground_logs.has(t):
		ground_logs[t].queue_free()
		ground_logs.erase(t)


func add_logs(n: int) -> void:
	log_count += n
	_update_label()


func remove_tree(tree: Node) -> void:
	trees.erase(tree.tile)
	tree.queue_free()


func _update_label() -> void:
	log_label.text = str(log_count)


func _on_spawn_timer() -> void:
	if trees.size() < TREE_MAX:
		_spawn_tree()


## Trees grow on free tiles inside the radius, but never right next to the
## flag, so orcs can always reach it to hand in logs.
func _spawn_tree() -> void:
	var options: Array[Vector2i] = []
	for t in walkable:
		if not trees.has(t) and not occupied.has(t) and not ground_logs.has(t) \
				and not is_next_to_flag(t):
			options.append(t)
	if options.is_empty():
		return
	var t: Vector2i = options.pick_random()
	var tree := Sprite2D.new()
	tree.centered = false
	tree.material = ColorKey
	tree.set_script(TreeScript)
	tree_layer.add_child(tree)
	tree.setup(self, t)
	trees[t] = tree


func claim(t: Vector2i, who: Node) -> void:
	occupied[t] = who


func release(t: Vector2i, who: Node) -> void:
	if occupied.get(t) == who:
		occupied.erase(t)


func _spawn_orcs() -> void:
	var free_tiles := walkable.keys().filter(func(t): return not trees.has(t))
	free_tiles.shuffle()
	for i in ORC_COUNT:
		var orc := OrcScene.instantiate()
		orcs.add_child(orc)
		orc.setup(self, free_tiles[i])


func _draw() -> void:
	# Ground
	draw_rect(Rect2(Vector2.ZERO, Vector2(MAP_SIZE * TILE)), GROUND_COLOR)
	# Radius: lighter ground, then a 1px line on every edge between inside and outside.
	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			var t := Vector2i(x, y)
			if in_radius(t):
				draw_rect(Rect2(Vector2(t * TILE), Vector2(TILE, TILE)), RADIUS_COLOR)
	for y in MAP_SIZE.y:
		for x in MAP_SIZE.x:
			var t := Vector2i(x, y)
			if not in_radius(t):
				continue
			var p := Vector2(t * TILE)
			if not in_radius(t + Vector2i.UP):
				draw_rect(Rect2(p, Vector2(TILE, 1)), EDGE_COLOR)
			if not in_radius(t + Vector2i.DOWN):
				draw_rect(Rect2(p + Vector2(0, TILE - 1), Vector2(TILE, 1)), EDGE_COLOR)
			if not in_radius(t + Vector2i.LEFT):
				draw_rect(Rect2(p, Vector2(1, TILE)), EDGE_COLOR)
			if not in_radius(t + Vector2i.RIGHT):
				draw_rect(Rect2(p + Vector2(TILE - 1, 0), Vector2(1, TILE)), EDGE_COLOR)


## Dev helper: `godot --path . -- --screenshot=res://docs/screenshots/x.png`
## waits a few seconds (`--screenshot-delay=N`, default 3), saves the viewport
## at 4x, and quits.
func _maybe_take_screenshot() -> void:
	var path := ""
	var delay := 3.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			path = arg.trim_prefix("--screenshot=")
		elif arg.begins_with("--screenshot-delay="):
			delay = arg.trim_prefix("--screenshot-delay=").to_float()
	if path == "":
		return
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
	var err := img.save_png(ProjectSettings.globalize_path(path))
	print("screenshot saved: ", path, " err=", err)
	get_tree().quit()
