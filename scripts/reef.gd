extends RefCounted
## One colony of crab people and the coral it has built (milestone 9).
## Numbers in terrain_settings.gd (Crab people).

const S := preload("res://scripts/terrain_settings.gd")

var life: Node                              # water_life.gd
var home: Vector2i                          # the shore it settled on
var crabs: Array = []
var coral: Array[Vector2i] = []
var near: Dictionary = {}                   # water tiles within REEF_REACH of the coral, coral included
var seaweed_owed := 0.0                     # fractions of extra seaweed and fish
var fish_owed := 0.0
var _open_near: Array[Vector2i] = []        # near tiles, for picking at random (may hold coral)
var prey: Array = []                        # fish its crabs may eat, refreshed once a second
var _claimed: Dictionary = {}               # sites a crab is on its way to build
var _tips: Dictionary = {}                  # free tiles where this reef's own coral can carry on
var _full := false                          # nowhere left to build


func _init(p_life: Node, p_home: Vector2i) -> void:
	life = p_life
	home = p_home


## Fish at the reef right now.
func fish_near() -> int:
	var n := 0
	for f in life.fish:
		if near.has(f.tile):
			n += 1
	return n


## Fish the reef can keep. Any more are surplus, and the crabs may eat them.
func fish_kept() -> int:
	return maxi(S.REEF_MIN_FISH, coral.size() / S.CORAL_PER_FISH)


## Where to build next: carry on along the line from this reef's own coral, as
## close to home as possible; if land stops the line everywhere, start again on
## the nearest part of it. Returns (-1, -1) if there is nowhere left.
func claim_site() -> Vector2i:
	var best := Vector2i(-1, -1)
	if _full:
		return best
	var best_d := 1 << 30
	for t in _tips.keys():
		if life.coral.has(t):               # another reef got there first
			_tips.erase(t)
		elif _far(t) < best_d and not _claimed.has(t):
			best = t
			best_d = _far(t)
	if best.x < 0:
		for y in range(home.y - S.REEF_SPAN, home.y + S.REEF_SPAN + 1):
			for x in range(home.x - S.REEF_SPAN, home.x + S.REEF_SPAN + 1):
				var t := Vector2i(x, y)
				var d := _far(t)
				if d < best_d and life.coral.place_on_line.has(t) and _can_build(t):
					best = t
					best_d = d
	if best.x >= 0:
		_claimed[best] = true
	else:
		_full = _claimed.is_empty()
	return best


func release_site(t: Vector2i) -> void:
	_claimed.erase(t)


func build(t: Vector2i) -> void:
	_claimed.erase(t)
	if life.coral.has(t):
		return
	coral.append(t)
	life.add_coral(t)
	_tips.erase(t)
	for n in life.coral.beside(t):
		if _can_build(n):
			_tips[n] = true
	for y in range(t.y - S.REEF_REACH, t.y + S.REEF_REACH + 1):
		for x in range(t.x - S.REEF_REACH, t.x + S.REEF_REACH + 1):
			var n := Vector2i(x, y)
			if life.body_of(n) == life.body_of(home) and not near.has(n):
				near[n] = true
				_open_near.append(n)


## Fish the crabs may eat: the reef's own that got away into deep water, and any at
## the reef while there are more than it can keep.
func look_for_prey() -> void:
	prey.clear()
	var surplus := fish_near() > fish_kept()
	for f in life.fish:
		if (surplus and near.has(f.tile)) or (life.is_stray(f, self) and _far(f.tile) <= S.CRAB_HUNT_RANGE):
			prey.append(f)


## A random tile of open water at the reef, or (-1, -1).
func random_near() -> Vector2i:
	for attempt in 12:
		if _open_near.is_empty():
			break
		var t: Vector2i = _open_near.pick_random()
		if not life.coral.has(t):
			return t
	return Vector2i(-1, -1)


func _far(t: Vector2i) -> int:
	return absi(t.x - home.x) + absi(t.y - home.y)


func _can_build(t: Vector2i) -> bool:
	return life.body_of(t) == life.body_of(home) and not life.coral.has(t) and not _claimed.has(t) and _far(t) <= S.REEF_SPAN
