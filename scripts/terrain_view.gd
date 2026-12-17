extends Sprite2D
## Draws a terrain map, one pixel per tile scaled up to TILE pixels. Shows
## tile types, or a heat map of one value. Redraws only when asked.

const S := preload("res://scripts/terrain_settings.gd")

enum Mode { TYPES, WATER, ROOTS, SMOOTHNESS, MOISTURE }
const MODE_NAMES := ["types", "water", "roots", "smoothness", "moisture"]

var mode := Mode.TYPES
var _image: Image


func _ready() -> void:
	centered = false
	scale = Vector2(S.TILE, S.TILE)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func cycle_mode() -> void:
	mode = (mode + 1) % MODE_NAMES.size()


func mode_name() -> String:
	return MODE_NAMES[mode]


static func _heat(v: float) -> Color:
	var stops: Array = S.HEAT_COLORS
	var t := clampf(v, 0.0, 1.0) * (stops.size() - 1)
	var k := mini(int(t), stops.size() - 2)
	return (stops[k] as Color).lerp(stops[k + 1], t - k)


## Tiles the water collapse hasn't decided yet show as UNDECIDED_COLORS in
## every view; stall_tile (if on the map) shows as STALL_COLOR.
func redraw(map, stall_tile := Vector2i(-1, -1)) -> void:
	var n: int = map.count()
	var bytes := PackedByteArray()
	bytes.resize(n * 3)
	var values: PackedFloat32Array
	match mode:
		Mode.WATER: values = map.water
		Mode.ROOTS: values = map.roots
		Mode.SMOOTHNESS: values = map.smoothness
		Mode.MOISTURE: values = map.moisture
	for i in n:
		var c: Color
		if not map.decided[i]:
			c = S.UNDECIDED_COLORS[map.desert[i]]
		elif mode == Mode.TYPES:
			c = S.TYPE_COLORS[S.type_of(map.water[i], map.roots[i])]
		else:
			c = _heat(values[i])
		bytes[i * 3] = c.r8
		bytes[i * 3 + 1] = c.g8
		bytes[i * 3 + 2] = c.b8
	if stall_tile.x >= 0:
		var k: int = map.index(stall_tile.x, stall_tile.y) * 3
		bytes[k] = S.STALL_COLOR.r8
		bytes[k + 1] = S.STALL_COLOR.g8
		bytes[k + 2] = S.STALL_COLOR.b8
	_image = Image.create_from_data(map.size.x, map.size.y, false, Image.FORMAT_RGB8, bytes)
	if texture == null or texture.get_size() != Vector2(map.size):
		texture = ImageTexture.create_from_image(_image)
	else:
		(texture as ImageTexture).update(_image)
