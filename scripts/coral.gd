extends Node2D
## All the coral on the map (milestone 9). Coral only grows on one line: a Hilbert
## curve that folds across the whole map with a tile of open water between its
## folds. Every reef is a stretch of that same line, broken where there is land.
## Coral starts bone white and turns pink as it ages. It is drawn as one lumpy,
## grooved mass (Prathmun's pick, sketch D4) into a single map-sized image.
## Numbers in terrain_settings.gd (Crab people).

const S := preload("res://scripts/terrain_settings.gd")
const GROOVES := preload("res://art/crabs/coral-grooves.png")
const CURVE_CELLS := 64                     # a power of two; at 2 tiles per cell it covers 128 tiles
const MASS_RADIUS := 4.3                    # pixels from the line to the coral's edge
const LUMPS := 1.1                          # how far that edge wanders
# Ridge and groove colours: new, turning, old.
const COLORS := [
	[Color("e8e6ff"), Color("8a8fc4")],
	[Color("e8e6ff"), Color("ff2e88")],
	[Color("ff2e88"), Color("b3126b")],
]

var line: Array[Vector2i] = []              # the curve's tiles, in order
var place_on_line: Dictionary = {}          # Vector2i -> index into line
var age: Dictionary = {}                    # Vector2i -> seconds since this coral was built
var _stage: Dictionary = {}                 # Vector2i -> index into COLORS
var _size: Vector2i
var _image: Image
var _sprite := Sprite2D.new()
var _grooves: Image
var _dirty := false
var _clock := 0.0


func setup(map_size: Vector2i) -> void:
	_size = map_size
	var cells: Array[Vector2i] = []
	for d in CURVE_CELLS * CURVE_CELLS:
		cells.append(_hilbert(d))
	for k in cells.size():
		_add_to_line(cells[k] * 2)
		if k + 1 < cells.size():
			_add_to_line(cells[k] + cells[k + 1])
	_grooves = GROOVES.get_image()
	_grooves.decompress()
	_image = Image.create(map_size.x * S.TILE, map_size.y * S.TILE, false, Image.FORMAT_RGBA8)
	_sprite.centered = false
	_sprite.texture = ImageTexture.create_from_image(_image)
	add_child(_sprite)


func has(t: Vector2i) -> bool:
	return age.has(t)


func add(t: Vector2i) -> void:
	age[t] = 0.0
	_stage[t] = 0
	_draw_around(t)


## The tiles before and after t on the line.
func beside(t: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var k: int = place_on_line[t]
	if k > 0:
		out.append(line[k - 1])
	if k + 1 < line.size():
		out.append(line[k + 1])
	return out


func _process(delta: float) -> void:
	_clock += delta
	if _clock < 0.5:
		return
	for t in age:
		age[t] += _clock
		var stage := mini(int(age[t] / S.CORAL_STAGE_SECONDS), COLORS.size() - 1)
		if stage != _stage[t]:
			_stage[t] = stage
			_draw_around(t)
	_clock = 0.0
	if _dirty:
		_dirty = false
		(_sprite.texture as ImageTexture).update(_image)


func _add_to_line(t: Vector2i) -> void:
	place_on_line[t] = line.size()
	line.append(t)


static func _hilbert(d: int) -> Vector2i:
	var p := Vector2i.ZERO
	var s := 1
	while s < CURVE_CELLS:
		var rx := 1 & (d / 2)
		var ry := 1 & (d ^ rx)
		if ry == 0:
			if rx == 1:
				p = Vector2i(s - 1, s - 1) - p
			p = Vector2i(p.y, p.x)
		p += Vector2i(s * rx, s * ry)
		d /= 4
		s *= 2
	return p


## Repaint the pixels coral on t can reach. Each pixel takes the colour of the
## nearest coral, measured to the stretch of line that coral covers.
func _draw_around(t: Vector2i) -> void:
	var stretches := []                     # [from, to, stage]
	for y in range(t.y - 2, t.y + 3):
		for x in range(t.x - 2, t.x + 3):
			var c := Vector2i(x, y)
			if not age.has(c):
				continue
			var mid := _centre(c)
			stretches.append([mid, mid, _stage[c]])
			for n in beside(c):
				if age.has(n):
					stretches.append([mid, (mid + _centre(n)) * 0.5, _stage[c]])
	var lo := (t * S.TILE - Vector2i(3, 3)).maxi(0)
	var hi := (t * S.TILE + Vector2i(S.TILE + 3, S.TILE + 3)).min(_size * S.TILE)
	for y in range(lo.y, hi.y):
		for x in range(lo.x, hi.x):
			var p := Vector2(x, y)
			var best := 1e9
			var stage := 0
			for s in stretches:
				var q := p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, s[0], s[1]) if s[0] != s[1] else s[0])
				if q < best:
					best = q
					stage = s[2]
			var color := Color.TRANSPARENT
			if sqrt(best) <= MASS_RADIUS + LUMPS * sin(x * 0.9 + 1.0) * cos(y * 0.8):
				var ridge := _grooves.get_pixel(x % _grooves.get_width(), y % _grooves.get_height()).r > 0.5
				color = COLORS[stage][0 if ridge else 1]
			_image.set_pixel(x, y, color)
	_dirty = true


func _centre(t: Vector2i) -> Vector2:
	return Vector2(t * S.TILE) + Vector2(3.5, 3.5)
