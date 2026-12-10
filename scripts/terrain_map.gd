extends RefCounted
## Per-tile terrain data. Each value runs from 0 to 1. Moisture is used while
## generating; region is the placement result (generation only).

enum Region { OPEN, WATER, DESERT }

var size: Vector2i
var water := PackedFloat32Array()
var roots := PackedFloat32Array()
var smoothness := PackedFloat32Array()
var moisture := PackedFloat32Array()
var region := PackedByteArray()


func _init(map_size: Vector2i) -> void:
	size = map_size
	var n := size.x * size.y
	water.resize(n)
	roots.resize(n)
	smoothness.resize(n)
	moisture.resize(n)
	region.resize(n)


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
	return hash(h)
