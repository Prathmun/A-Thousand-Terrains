extends RefCounted
## Per-tile terrain data. Each value runs from 0 to 1. Moisture is used while
## generating; region, desert and decided are placement results (generation only).

## A water tile is WATER even where it crosses the desert; desert holds the
## desert wedge underneath, whatever sits on top of it.
enum Region { OPEN, WATER, DESERT }

var size: Vector2i
var water := PackedFloat32Array()
var roots := PackedFloat32Array()
var smoothness := PackedFloat32Array()
var moisture := PackedFloat32Array()
var region := PackedByteArray()
var desert := PackedByteArray()     # 1 inside the desert wedge
var decided := PackedByteArray()    # 1 once wave function collapse has chosen this tile's piece


func _init(map_size: Vector2i) -> void:
	size = map_size
	var n := size.x * size.y
	water.resize(n)
	roots.resize(n)
	smoothness.resize(n)
	moisture.resize(n)
	region.resize(n)
	desert.resize(n)
	decided.resize(n)


func count() -> int:
	return size.x * size.y


func index(x: int, y: int) -> int:
	return y * size.x + x


## A hash of every value, for checking that the same seed gives the same map.
func fingerprint() -> int:
	var h := PackedByteArray()
	h.append_array(water.to_byte_array())
	h.append_array(roots.to_byte_array())
	h.append_array(smoothness.to_byte_array())
	h.append_array(moisture.to_byte_array())
	h.append_array(region)
	h.append_array(desert)
	h.append_array(decided)
	return hash(h)
