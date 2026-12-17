extends Node2D
## The orbholders' orb. It floats over its tile (nothing is blocked by it),
## stores the momentum orbholders bring home up to ORB_CAPACITY, pays each
## orbholder's upkeep, and turns stored momentum into new orbholders.
## It can be destroyed (take_hit); its orbholders die with it.
## Numbers in terrain_settings.gd (Orbholders).

const S := preload("res://scripts/terrain_settings.gd")
const TEX := preload("res://art/stock/kenney-micro-roguelike-1.2/Tiles/Colored/tile_0115.png")
const ColorKey := preload("res://shaders/color_key.tres")
const Orbholder := preload("res://scripts/orbholder.gd")

var world: Node
var tile: Vector2i
var store: float = S.ORB_START_MOMENTUM
var health: int = S.ORB_HEALTH
var orbholders: Array = []
var dead := false
# For the report.
var delivered := 0.0                        # momentum brought home
var overflow := 0.0                         # brought home while full: lost
var upkeep_paid := 0.0
var upkeep_unpaid := 0.0                    # owed while the store was empty
var spawned := 0
var _t := 0.0
var _sprite := Sprite2D.new()


func setup(w: Node, t: Vector2i) -> void:
	world = w
	tile = t
	position = Vector2(tile * world.TILE)
	_sprite.texture = TEX
	_sprite.material = ColorKey
	_sprite.centered = false
	add_child(_sprite)
	z_index = 2                             # floats above what stands on the ground
	for i in S.ORB_START_ORBHOLDERS:
		_spawn_orbholder()


func centre() -> Vector2:
	return Vector2(tile) + Vector2(0.5, 0.5)


func _process(delta: float) -> void:
	if dead:
		return
	_t += delta
	_sprite.position.y = -3.0 + sin(_t * 2.0) * 1.5     # floating
	var owed: float = S.ORBHOLDER_UPKEEP * orbholders.size() * delta
	var paid := minf(owed, store)
	store -= paid
	upkeep_paid += paid
	upkeep_unpaid += owed - paid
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


func take_hit(damage: int) -> void:
	if dead:
		return
	health -= damage
	if health <= 0:
		dead = true
		for o in orbholders.duplicate():
			o.die()
		world.on_orb_destroyed(self)


## Health (red) and stored momentum (gold) on the rows above the orb.
func _draw() -> void:
	var w := float(world.TILE)
	draw_rect(Rect2(0, -7, w, 1), world.HEALTH_MISSING_COLOR)
	draw_rect(Rect2(0, -7, w * float(health) / S.ORB_HEALTH, 1), world.HEALTH_COLOR)
	draw_rect(Rect2(0, -6, w, 1), Color(0, 0, 0, 0.7))
	draw_rect(Rect2(0, -6, w * store / S.ORB_CAPACITY, 1), Color("ffd84a"))
