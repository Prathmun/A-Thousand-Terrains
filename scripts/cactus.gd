extends Sprite2D
## A cactus on one tile of unsmoothed desert. Health bars like a tree's, but it
## drops nothing, and its thorns hurt whatever hits it. Numbers in
## terrain_settings.gd (Cacti).

const S := preload("res://scripts/terrain_settings.gd")
const TEX := preload("res://art/stock/kenney-micro-roguelike-1.2/Tiles/Colored/tile_0022.png")
const ColorKey := preload("res://shaders/color_key.tres")

var world: Node
var tile: Vector2i
var bars: int = S.CACTUS_BARS
var max_bars: int = S.CACTUS_BARS
var bar_health: int = S.CACTUS_HEALTH_PER_BAR
var health_bar := Node2D.new()


func setup(w: Node, t: Vector2i) -> void:
	world = w
	tile = t
	texture = TEX
	material = ColorKey
	centered = false
	position = Vector2(tile * world.TILE)
	health_bar.set_script(preload("res://scripts/health_bar.gd"))
	health_bar.owner_node = self
	add_child(health_bar)


func health_fraction() -> float:
	var total := max_bars * S.CACTUS_HEALTH_PER_BAR
	return float((bars - 1) * S.CACTUS_HEALTH_PER_BAR + bar_health) / total if bars > 0 else 0.0


## Take a hit from `attacker` (anything with take_hit), which the thorns hurt back.
func hit(damage: int, attacker: Object = null) -> void:
	if bars <= 0:
		return
	bar_health -= maxi(0, damage - S.CACTUS_RESISTANCE)
	if attacker != null and is_instance_valid(attacker) and attacker.has_method("take_hit"):
		attacker.take_hit(S.CACTUS_THORNS)
	modulate = Color(1.8, 1.8, 1.8)
	create_tween().tween_property(self, "modulate", Color.WHITE, 0.12)
	if bar_health <= 0:
		bars -= 1
		bar_health = S.CACTUS_HEALTH_PER_BAR
		if bars <= 0:
			world.remove_cactus(self)
			return
	health_bar.queue_redraw()
