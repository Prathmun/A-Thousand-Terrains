extends Sprite2D
## One of the crab people (milestone 9). They arrive where fish have starved, swim
## to a shore beside deep water and build a reef there out of fish bones. At home
## each one, in order: builds with the bones it carries, fetches a fish corpse, or
## eats a fish that got away into the deep or is more than the reef can keep.
## Eating leaves bones to build with, and takes time to digest, so a few crabs can
## only keep a small reef in check. A crab starts bone white and pinkens with age.
## Numbers in terrain_settings.gd (Crab people).

const S := preload("res://scripts/terrain_settings.gd")
const AGES := [
	preload("res://art/crabs/crab-1.png"),
	preload("res://art/crabs/crab-2.png"),
	preload("res://art/crabs/crab-3.png"),
	preload("res://art/crabs/crab-4.png"),
	preload("res://art/crabs/crab-5.png"),
]
const BONES := preload("res://art/water/fish-dead-3.png")
const NOWHERE := Vector2i(-1, -1)

enum Job { SETTLE, IDLE, FETCH, BUILD, HUNT }

var life: Node                              # water_life.gd
var reef                                    # reef.gd
var tile: Vector2i
var age := 0.0
var job := Job.SETTLE
var bones := 0                              # tiles of coral it can still build
var _digesting := 0.0                       # seconds until it can eat again
var _target = null                          # the corpse or fish it is after
var _site := NOWHERE
var _chase := 0.0
var _from: Vector2i
var _progress := 1.0
var _wait := 0.0
var _load := Sprite2D.new()                 # the bones it carries, held over its head


func setup(l: Node, p_reef, t: Vector2i) -> void:
	life = l
	reef = p_reef
	tile = t
	_from = t
	centered = false
	offset = Vector2(-2, 0)                 # 12 pixels wide on an 8 pixel tile
	texture = AGES[0]
	position = Vector2(tile * S.TILE)
	_load.texture = BONES
	_load.centered = false
	_load.position = Vector2(0, -5)
	_load.visible = false
	add_child(_load)


func _process(delta: float) -> void:
	age += delta
	texture = AGES[mini(int(age / S.CRAB_STAGE_SECONDS), AGES.size() - 1)]
	_digesting = maxf(0.0, _digesting - delta)
	if job == Job.HUNT:
		_chase += delta
	if _progress < 1.0:
		_progress = minf(1.0, _progress + delta * S.CRAB_SPEED)
		position = (Vector2(_from).lerp(Vector2(tile), _progress) * S.TILE).round()
		return
	_wait -= delta
	if _wait > 0.0:
		return
	match job:
		Job.SETTLE:
			if tile == reef.home or not _swim_to(reef.home):
				job = Job.IDLE
		Job.FETCH: _fetch()
		Job.BUILD: _build()
		Job.HUNT: _hunt()
		_: _choose()


func _choose() -> void:
	if bones > 0:
		_site = reef.claim_site()
		if _site != NOWHERE:
			job = Job.BUILD
			return
	if bones == 0:
		_target = life.claim_corpse_near(reef.home, S.CRAB_RANGE)
		if _target != null:
			job = Job.FETCH
			return
	if _digesting <= 0.0:
		_target = life.prey_for(self)
		if _target != null:
			_target.hunted = true
			_chase = 0.0
			job = Job.HUNT
			return
	var t: Vector2i = reef.random_near()    # nothing to do: potter about the reef
	if t != NOWHERE and absi(t.x - tile.x) + absi(t.y - tile.y) <= 6:
		_swim_to(t)
	_wait = randf_range(0.5, 2.0)


func _fetch() -> void:
	if not is_instance_valid(_target) or _target.is_queued_for_deletion():
		job = Job.IDLE                      # it rotted away first
	elif tile == _target.get_meta("tile"):
		life.take_corpse(_target)
		_take_bones()
	elif not _swim_to(_target.get_meta("tile")):
		job = Job.IDLE


func _hunt() -> void:
	if not is_instance_valid(_target) or _target.is_queued_for_deletion():
		job = Job.IDLE                      # it starved first
		return
	if absi(tile.x - _target.tile.x) + absi(tile.y - _target.tile.y) <= 1:
		life.on_fish_caught(_target, reef)
		_digesting = S.CRAB_DIGEST_SECONDS
		_take_bones()
	elif _chase > S.CRAB_CHASE_SECONDS or not _swim_to(_target.tile):
		_target.hunted = false
		_digesting = S.CRAB_CHASE_SECONDS * 0.5
		job = Job.IDLE


func _build() -> void:
	if absi(tile.x - _site.x) + absi(tile.y - _site.y) <= 1:
		reef.build(_site)
		bones -= 1
		_load.visible = bones > 0
		_wait = S.CRAB_WORK_SECONDS
		job = Job.IDLE
	elif not _swim_to(_site):
		reef.release_site(_site)
		job = Job.IDLE


func _take_bones() -> void:
	bones += S.CORAL_PER_FISH_BONES
	_load.visible = true
	_wait = S.CRAB_WORK_SECONDS
	job = Job.IDLE


## Swim one tile toward `goal`. False if it can't be reached.
func _swim_to(goal: Vector2i) -> bool:
	var path: Array[Vector2i] = life.swim_path(tile, goal)
	if path.size() < 2:
		return path.size() == 1
	_from = tile
	tile = path[1]
	_progress = 0.0
	return true
