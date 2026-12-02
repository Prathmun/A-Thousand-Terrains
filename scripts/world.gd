extends Node2D
## Milestone 1: a tile map with the orc flag in the middle and three orcs
## wandering inside the faction's radius.

const TILE := 8
const MAP_SIZE := Vector2i(40, 22)          # 320 x 176 px; fits the 320x180 viewport
const FLAG_SIZE := Vector2i(2, 3)           # flag covers 2x3 tiles (16x24 px banner)
const RADIUS_TILES := 6                     # faction radius, measured out from the flag's edge
const ORC_COUNT := 3

const GROUND_COLOR := Color("151616")       # outside the radius, darker
const RADIUS_COLOR := Color("222323")       # inside the radius; matches the stock tiles' own background
const EDGE_COLOR := Color("4a5252")         # 1px line along the radius border

const OrcScene := preload("res://scenes/orc.tscn")

## Top-left tile of the flag. Computed so the 2x3 flag sits at the map's centre
## (the map is 22 tiles tall, so it sits half a tile above true centre).
var flag_origin: Vector2i = (MAP_SIZE - FLAG_SIZE) / 2
## Tiles an orc may stand on: inside the radius, not under the flag.
var walkable: Dictionary = {}               # Vector2i -> true
## Tiles currently claimed by an orc (its position or the tile it is moving to).
var occupied: Dictionary = {}               # Vector2i -> Node

@onready var flag: Sprite2D = $Flag
@onready var orcs: Node2D = $Orcs


func _ready() -> void:
	randomize()
	_build_walkable()
	flag.position = Vector2(flag_origin * TILE)
	_spawn_orcs()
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
	return walkable.has(t) and not occupied.has(t)


func claim(t: Vector2i, who: Node) -> void:
	occupied[t] = who


func release(t: Vector2i, who: Node) -> void:
	if occupied.get(t) == who:
		occupied.erase(t)


func _spawn_orcs() -> void:
	var free_tiles := walkable.keys()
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
## waits a few seconds, saves the viewport at 4x, and quits.
func _maybe_take_screenshot() -> void:
	var path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--screenshot="):
			path = arg.trim_prefix("--screenshot=")
	if path == "":
		return
	await get_tree().create_timer(3.0).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.resize(img.get_width() * 4, img.get_height() * 4, Image.INTERPOLATE_NEAREST)
	var err := img.save_png(ProjectSettings.globalize_path(path))
	print("screenshot saved: ", path, " err=", err)
	get_tree().quit()
