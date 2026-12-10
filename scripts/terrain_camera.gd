extends Camera2D
## Pan with WASD, the arrow keys or a mouse drag (any button); zoom with the
## scroll wheel, keeping the point under the cursor in place.

const S := preload("res://scripts/terrain_settings.gd")

var _dragging := false


func _ready() -> void:
	zoom = Vector2.ONE * S.ZOOM_START
	position = Vector2(S.MAP_SIZE * S.TILE) * 0.5


func _process(delta: float) -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): dir.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): dir.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): dir.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): dir.y += 1
	if dir != Vector2.ZERO:
		position += dir.normalized() * S.PAN_SPEED * delta / zoom.x
		_clamp()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_by(S.ZOOM_STEP)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_by(1.0 / S.ZOOM_STEP)
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		position -= (event as InputEventMouseMotion).relative / zoom.x
		_clamp()


func _zoom_by(factor: float) -> void:
	var before := get_global_mouse_position()
	zoom = Vector2.ONE * clampf(zoom.x * factor, S.ZOOM_MIN, S.ZOOM_MAX)
	force_update_scroll()
	position += before - get_global_mouse_position()
	_clamp()


## Keep the view's centre over the map.
func _clamp() -> void:
	var size := Vector2(S.MAP_SIZE * S.TILE)
	position = position.clamp(Vector2.ZERO, size)
