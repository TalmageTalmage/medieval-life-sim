class_name FreeCamera
extends Camera2D
## Dev camera: WASD or arrows to pan, mouse wheel to zoom (around the cursor),
## middle mouse to drag. Its position is kept in world tile coordinates; the
## render position is derived through the floating origin, which it rebases
## when it strays too far. In Phase 1b the camera follows the player instead.

const PAN_SPEED_PX := 1100.0
const ZOOM_MIN := 0.03
const ZOOM_MAX := 2.0
const ZOOM_STEP := 1.15
const REBASE_DISTANCE_TILES := 64.0

## Off while the console is open, so typing doesn't pan the camera.
var keys_enabled := true
var origin: FloatingOrigin
var focus_tile := Vector2.ZERO
var bounds := Rect2()  # tile-space limits for focus_tile
var _dragging := false


func setup(floating_origin: FloatingOrigin, tile_bounds: Rect2) -> void:
	origin = floating_origin
	bounds = tile_bounds


func set_zoom_level(level: float) -> void:
	var z := clampf(level, ZOOM_MIN, ZOOM_MAX)
	zoom = Vector2(z, z)


## What the camera sees, in render space.
func view_rect() -> Rect2:
	var view_size := get_viewport_rect().size / zoom
	return Rect2(position - view_size * 0.5, view_size)


func _process(delta: float) -> void:
	if origin == null:
		return
	var dir := Input.get_vector(&"cam_left", &"cam_right", &"cam_up", &"cam_down") if keys_enabled else Vector2.ZERO
	if dir != Vector2.ZERO:
		focus_tile += FloatingOrigin.iso_inverse(dir * PAN_SPEED_PX * delta / zoom.x)
	_apply()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(mb.position, ZOOM_STEP)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(mb.position, 1.0 / ZOOM_STEP)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		focus_tile -= FloatingOrigin.iso_inverse(mm.relative / zoom.x)
		_apply()


func _zoom_at(screen_pos: Vector2, factor: float) -> void:
	var offset := screen_pos - get_viewport_rect().size * 0.5
	var under_cursor := focus_tile + FloatingOrigin.iso_inverse(offset / zoom.x)
	set_zoom_level(zoom.x * factor)
	focus_tile = under_cursor - FloatingOrigin.iso_inverse(offset / zoom.x)
	_apply()


func _apply() -> void:
	focus_tile = Vector2(
		clampf(focus_tile.x, bounds.position.x, bounds.end.x),
		clampf(focus_tile.y, bounds.position.y, bounds.end.y))
	origin.maybe_rebase(focus_tile, REBASE_DISTANCE_TILES)
	position = origin.tile_to_render(focus_tile)
