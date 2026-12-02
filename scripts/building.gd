extends Node2D
## A building: the main flag, an expansion flag or a supply hut. It covers a
## block of tiles, has health and resistance, and (except the main flag)
## starts as a construction site that orcs finish by working on it.

enum Kind { MAIN, EXPANSION, SUPPLY }

const BUILD_WORK := 100.0                   # orc-seconds of work to finish a site
const RESISTANCE := 1
const HIT_SHOW_TIME := 0.6                  # seconds the under-attack sprite stays up after a hit
const SITE_ALPHA := 0.4                     # how see-through an unfinished site is

const STATS := {
	Kind.MAIN: {"size": Vector2i(2, 3), "health": 500, "radius": 6.0, "sight": 4.5},
	Kind.EXPANSION: {"size": Vector2i(2, 2), "health": 200, "radius": 4.0, "sight": 3.0},
	Kind.SUPPLY: {"size": Vector2i(2, 2), "health": 150, "radius": 0.0, "sight": 0.0},
}

var world: Node
var faction: RefCounted
var kind: int
var origin: Vector2i
var size: Vector2i
var max_health: int
var health: int
var radius: float
var sight: float
var built := false
var progress := 0.0
var supply: Node = null                     # for an expansion flag: the supply hut placed next to it
var supply_skipped := false                 # no room for a hut next to this flag
var dead := false
var last_work_time := 0.0                   # game time of the last work (or placement), for abandoning stalled sites

var sprite := Sprite2D.new()
var tex_normal: Texture2D
var tex_hit: Texture2D
var _hit_left := 0.0


func setup(w: Node, f: RefCounted, k: int, o: Vector2i, normal: Texture2D, hit: Texture2D) -> void:
	world = w
	faction = f
	kind = k
	origin = o
	var s: Dictionary = STATS[k]
	size = s.size
	max_health = s.health
	health = max_health
	radius = s.radius
	sight = s.sight
	tex_normal = normal
	tex_hit = hit if hit != null else normal
	position = Vector2(origin * world.TILE)
	sprite.texture = tex_normal
	sprite.centered = false
	add_child(sprite)
	last_work_time = world.game_time
	_refresh_look()


func tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			out.append(origin + Vector2i(x, y))
	return out


func has_tile(t: Vector2i) -> bool:
	return t.x >= origin.x and t.x < origin.x + size.x and t.y >= origin.y and t.y < origin.y + size.y


func is_flag() -> bool:
	return kind != Kind.SUPPLY


func centre() -> Vector2:
	return Vector2(origin) + Vector2(size) / 2.0


## Distance from a tile's centre to the nearest point of this footprint, in tiles.
func edge_distance(t: Vector2i) -> float:
	var c := Vector2(t) + Vector2(0.5, 0.5)
	var lo := Vector2(origin)
	var hi := Vector2(origin + size)
	return c.distance_to(Vector2(clampf(c.x, lo.x, hi.x), clampf(c.y, lo.y, hi.y)))


func work(amount: float) -> void:
	if built or dead:
		return
	progress += amount
	last_work_time = world.game_time
	if progress >= BUILD_WORK:
		progress = BUILD_WORK
		built = true
		world.on_building_finished(self)
	_refresh_look()


func take_hit(damage: int) -> void:
	if dead:
		return
	health -= maxi(0, damage - RESISTANCE)
	_hit_left = HIT_SHOW_TIME
	_refresh_look()
	if health <= 0:
		world.destroy_building(self)


func _process(delta: float) -> void:
	if _hit_left > 0.0:
		_hit_left -= delta
		if _hit_left <= 0.0:
			_refresh_look()


func _refresh_look() -> void:
	sprite.texture = tex_hit if _hit_left > 0.0 else tex_normal
	sprite.modulate.a = 1.0 if built else SITE_ALPHA
	queue_redraw()


## Bars sit on the row of pixels just above the footprint: health (red/green)
## once damaged, and build progress (yellow) while a site is unfinished.
func _draw() -> void:
	var w := float(size.x * world.TILE)
	if not built:
		draw_rect(Rect2(0, -2, w, 1), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(0, -2, w * progress / BUILD_WORK, 1), Color("ffe03a"))
	if health < max_health:
		draw_rect(Rect2(0, -4, w, 1), Color("7a1f1f"))
		draw_rect(Rect2(0, -4, w * float(health) / max_health, 1), Color("5dde87"))
