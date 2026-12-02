extends RefCounted
## One orc faction: its flag(s), orcs, logs, what it can see, and the spending
## rules it follows on its own.

const Building := preload("res://scripts/building.gd")

const ORC_COST := 10
const EXPANSION_COST := 50
const SUPPLY_COST := 30
const BASE_CAP := 10
const SUPPLY_CAP := 5

var id: int
var name: String
var color: Color
var world: Node
var alive := true
var logs := 50
var main_flag: Node
var buildings: Array = []                   # every building, main flag included
var orcs: Array = []
## Tiles inside the radius of any finished flag.
var territory: Dictionary = {}              # Vector2i -> true
## Tiles in the current sight of one of the faction's orcs or flags. The
## faction can only target (attack, harvest, aim expansions at) what is here.
var visible: Dictionary = {}                # Vector2i -> true
## Every tile the faction has ever seen. Used only for showing last-known
## ground on screen; nothing is targeted from it.
var revealed: Dictionary = {}               # Vector2i -> true
## Where the enemy was last seen (a building centre wins over an orc), or
## null. For reports only; decisions use current sight.
var enemy_target = null
var enemy_target_is_building := false


func _init(i: int, n: String, c: Color, w: Node) -> void:
	id = i
	name = n
	color = c
	world = w


func cap() -> int:
	var c := BASE_CAP
	for b in buildings:
		if b.kind == Building.Kind.SUPPLY and b.built:
			c += SUPPLY_CAP
	return c


## Is `t` in the faction's current sight? Targets are picked from these tiles.
func sees(t: Vector2i) -> bool:
	return visible.has(t)


## Has the faction ever seen `t`? (For drawing last-known ground.)
func has_seen(t: Vector2i) -> bool:
	return revealed.has(t)


func has_site() -> bool:
	for b in buildings:
		if not b.built:
			return true
	return false


## Spending, in order: orcs up to the cap; then an expansion flag; then a
## supply hut next to it once it is finished; then back to orcs. Nothing new
## is placed while a site is still being built.
func think() -> void:
	if not alive:
		return
	_remember_enemy()
	if orcs.size() < cap():
		if logs >= ORC_COST and world.spawn_orc(self):
			logs -= ORC_COST
		return
	if has_site():
		return
	for b in buildings:
		if b.kind == Building.Kind.EXPANSION and b.built and b.supply == null and not b.supply_skipped:
			if logs >= SUPPLY_COST:
				var o = world.find_supply_spot(self, b)
				if o == null:
					b.supply_skipped = true
				else:
					logs -= SUPPLY_COST
					b.supply = world.place_building(self, Building.Kind.SUPPLY, o)
			return
	if logs >= EXPANSION_COST:
		var o = world.find_expansion_spot(self)
		if o != null:
			logs -= EXPANSION_COST
			world.place_building(self, Building.Kind.EXPANSION, o)


func _remember_enemy() -> void:
	for f in world.factions:
		if f == self or not f.alive:
			continue
		for b in f.buildings:
			for t in b.tiles():
				if sees(t):
					# The main flag is the best target; otherwise any building.
					if b == f.main_flag or not enemy_target_is_building:
						enemy_target = b.centre()
						enemy_target_is_building = true
					break
		if not enemy_target_is_building:
			for o in f.orcs:
				if sees(o.tile):
					enemy_target = Vector2(o.tile) + Vector2(0.5, 0.5)
					break
