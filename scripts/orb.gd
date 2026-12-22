extends Node2D
## The orbholders' orb: 4x4 tiles, floating over the ground (nothing is blocked
## by it). It stores the momentum orbholders bring home up to ORB_CAPACITY, pays
## each orbholder's upkeep, and turns stored momentum into new orbholders.
## Upkeep it can't pay adds up as debt; each time that reaches
## ORBHOLDER_DEBT_LIMIT, one orbholder dies.
## It also makes a slow trickle of momentum by itself (ORB_TRICKLE), so an orb
## that has lost every orbholder still sends out a new one now and then.
## It can be destroyed (take_hit); its orbholders die with it.
## Numbers in terrain_settings.gd (Orbholders).
##
## The look is separate parts (core, two rings, a particle on each ring) so they
## can become visuals for upgrades later. Art: tools/make_orb_art.py.

const S := preload("res://scripts/terrain_settings.gd")
const Orbholder := preload("res://scripts/orbholder.gd")
const CORE := preload("res://art/orb/orb-core.png")
const RINGS := [
	{"back": preload("res://art/orb/orb-ring-a-back.png"), "front": preload("res://art/orb/orb-ring-a-front.png"), "tilt": 35.0, "turn": 1.0},
	{"back": preload("res://art/orb/orb-ring-b-back.png"), "front": preload("res://art/orb/orb-ring-b-front.png"), "tilt": -35.0, "turn": -1.0},
]
# The rings' shape, the same numbers as in tools/make_orb_art.py (pixels).
const RING_MID := Vector2(15.5, 16.0)
const RING_RX := 14.5
const RING_RY := 5.0
const PARTICLE_COLOR := Color("e8e6ff")
const PARTICLE_SECONDS := 3.0               # once around a ring
const HOVER := 4.0                          # pixels above the ground
const BOB := 1.5                            # pixels up and down from there
const BOB_SPEED := 2.0

var world: Node
var origin: Vector2i                        # top-left tile of the footprint
var size: Vector2i = S.ORB_SIZE
var tile: Vector2i                          # the tile orbholders walk home to
var store: float = S.ORB_START_MOMENTUM
var debt := 0.0                             # upkeep owed and not yet paid
var health: int = S.ORB_HEALTH
var orbholders: Array = []
var dead := false
# For the report.
var delivered := 0.0                        # momentum brought home
var overflow := 0.0                         # brought home while full: lost
var upkeep_paid := 0.0
var upkeep_unpaid := 0.0                    # added to the debt because the store was empty
var starved := 0                            # orbholders lost to debt
var spawned := 0
var _t := 0.0


func setup(w: Node, o: Vector2i) -> void:
	world = w
	origin = o
	tile = origin + size / 2
	position = Vector2(origin * world.TILE)
	z_index = 2                             # floats above what stands on the ground
	for i in S.ORB_START_ORBHOLDERS:
		_spawn_orbholder()


func centre() -> Vector2:
	return Vector2(origin) + Vector2(size) / 2.0


func tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in size.y:
		for x in size.x:
			out.append(origin + Vector2i(x, y))
	return out


func has_tile(t: Vector2i) -> bool:
	return Rect2i(origin, size).has_point(t)


func _process(delta: float) -> void:
	if dead:
		return
	_t += delta
	store = minf(S.ORB_CAPACITY, store + S.ORB_TRICKLE * delta)
	var repaid := minf(debt, store)
	debt -= repaid
	store -= repaid
	upkeep_paid += repaid
	var owed: float = S.ORBHOLDER_UPKEEP * orbholders.size() * delta
	var paid := minf(owed, store)
	store -= paid
	upkeep_paid += paid
	upkeep_unpaid += owed - paid
	debt += owed - paid
	if debt >= S.ORBHOLDER_DEBT_LIMIT and not orbholders.is_empty():
		debt -= S.ORBHOLDER_DEBT_LIMIT
		starved += 1
		orbholders.pick_random().die()
	while store >= S.ORBHOLDER_COST:
		store -= S.ORBHOLDER_COST
		_spawn_orbholder()
	queue_redraw()


func deposit(m: float) -> void:
	delivered += m
	var room: float = S.ORB_CAPACITY - store
	store += minf(m, room)
	overflow += maxf(0.0, m - room)


func _spawn_orbholder() -> void:
	var o := Node2D.new()
	o.set_script(Orbholder)
	world.orbholder_layer.add_child(o)
	o.setup(world, self)
	orbholders.append(o)
	spawned += 1


func on_orbholder_died(o: Node) -> void:
	orbholders.erase(o)
	if orbholders.is_empty():
		debt = 0.0                          # nobody left to owe upkeep for


func take_hit(damage: int) -> void:
	if dead:
		return
	health -= damage
	if health <= 0:
		dead = true
		for o in orbholders.duplicate():
			o.die()
		world.on_orb_destroyed(self)


# --- Look ------------------------------------------------------------------

func _draw() -> void:
	# Whole pixels only, so the art stays crisp while it bobs.
	var lift := Vector2(0, -roundf(HOVER + sin(_t * BOB_SPEED) * BOB))
	for r in RINGS:
		draw_texture(r.back, lift)
	for r in RINGS:
		_draw_particle(r, lift, false)
	draw_texture(CORE, lift)
	for r in RINGS:
		draw_texture(r.front, lift)
	for r in RINGS:
		_draw_particle(r, lift, true)
	# Health (red) and stored momentum (gold), on the rows above the orb.
	var w := float(size.x * world.TILE)
	draw_rect(Rect2(0, -9, w, 1), world.HEALTH_MISSING_COLOR)
	draw_rect(Rect2(0, -9, w * float(health) / S.ORB_HEALTH, 1), world.HEALTH_COLOR)
	draw_rect(Rect2(0, -8, w, 1), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(0, -8, w * store / S.ORB_CAPACITY, 1), Color("ffd84a"))


## A 4x4 dot with its corners off, circling one ring: behind the core on the far
## half, in front of it on the near half.
func _draw_particle(r: Dictionary, lift: Vector2, front: bool) -> void:
	var a: float = _t / PARTICLE_SECONDS * TAU * r.turn
	if (sin(a) > 0.0) != front:
		return
	var p := (RING_MID + Vector2(RING_RX * cos(a), RING_RY * sin(a)).rotated(deg_to_rad(r.tilt)) + lift).round()
	draw_rect(Rect2(p + Vector2(-1, -2), Vector2(2, 4)), PARTICLE_COLOR)
	draw_rect(Rect2(p + Vector2(-2, -1), Vector2(4, 2)), PARTICLE_COLOR)
