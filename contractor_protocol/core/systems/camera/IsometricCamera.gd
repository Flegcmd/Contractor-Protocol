extends Camera2D
class_name IsometricCamera
## =============================================================================
## IsometricCamera.gd - Kamera s IZOMETRICKOU PROJEKCIOU a vizuálnou rotáciou
## =============================================================================
## 
## Q/E teraz vizuálne rotuje celý svet o 90°
## WASD pohybuje v izometrickom priestore
## =============================================================================

signal rotation_changed(new_direction: int)
signal zoom_changed(new_zoom: float)
signal camera_moved(new_position: Vector2)

enum Direction { NORTH, EAST, SOUTH, WEST }

@export var follow_target: Node2D
@export_range(0.01, 1.0) var follow_speed: float = 0.1
@export var move_speed: float = 500.0
@export var min_zoom: float = 0.25
@export var max_zoom: float = 2.0
@export var zoom_speed: float = 0.1
@export var rotation_duration: float = 0.3
@export var free_movement: bool = true

var current_direction: Direction = Direction.NORTH
var target_direction: Direction = Direction.NORTH
var current_rotation_angle: float = 0.0
var target_rotation_angle: float = 0.0
var is_rotating: bool = false
var current_zoom: float = 1.0
var target_zoom: float = 1.0
var movement_input: Vector2 = Vector2.ZERO

var _q_was_pressed: bool = false
var _e_was_pressed: bool = false

## Izometrické konštanty
const TILE_WIDTH: int = 64
const TILE_HEIGHT: int = 32

const DIRECTION_ANGLES = {
	Direction.NORTH: 0.0,
	Direction.EAST: -PI / 2,   # -90° (otočíme svet, nie kameru)
	Direction.SOUTH: -PI,      # -180°
	Direction.WEST: -PI * 1.5  # -270°
}


func _ready() -> void:
	zoom = Vector2(current_zoom, current_zoom)
	print("[IsometricCamera] Pripravená - IZOMETRICKÁ VERZIA")
	print("[IsometricCamera] Ovládanie: WASD = pohyb, Q/E = rotácia sveta, Scroll = zoom")


func _process(delta: float) -> void:
	_handle_movement_input()
	_handle_rotation_input()
	
	_update_movement(delta)
	_update_rotation(delta)
	_update_zoom(delta)
	
	if follow_target and not free_movement:
		_follow_target(delta)


func _handle_movement_input() -> void:
	movement_input = Vector2.ZERO
	
	# WASD - priame klávesy
	if Input.is_key_pressed(KEY_W):
		print("[DEBUG] W priamo!")
		movement_input.y -= 1
	if Input.is_key_pressed(KEY_S):
		print("[DEBUG] S priamo!")
		movement_input.y += 1
	if Input.is_key_pressed(KEY_A):
		print("[DEBUG] A priamo!")
		movement_input.x -= 1
	if Input.is_key_pressed(KEY_D):
		print("[DEBUG] D priamo!")
		movement_input.x += 1
	
	# Šípky
	if Input.is_key_pressed(KEY_UP):
		movement_input.y -= 1
	if Input.is_key_pressed(KEY_DOWN):
		movement_input.y += 1
	if Input.is_key_pressed(KEY_LEFT):
		movement_input.x -= 1
	if Input.is_key_pressed(KEY_RIGHT):
		movement_input.x += 1
	
	movement_input = movement_input.normalized()


func _handle_rotation_input() -> void:
	var q_pressed = Input.is_key_pressed(KEY_Q)
	if q_pressed and not _q_was_pressed:
		print("[DEBUG] Q priamo!")
		rotate_camera(-1)
	_q_was_pressed = q_pressed
	
	var e_pressed = Input.is_key_pressed(KEY_E)
	if e_pressed and not _e_was_pressed:
		print("[DEBUG] E priamo!")
		rotate_camera(1)
	_e_was_pressed = e_pressed


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				print("[DEBUG] Scroll UP priamo!")
				zoom_camera(1)
			MOUSE_BUTTON_WHEEL_DOWN:
				print("[DEBUG] Scroll DOWN priamo!")
				zoom_camera(-1)


func _update_movement(delta: float) -> void:
	if not free_movement or movement_input == Vector2.ZERO:
		return
	
	var adjusted_speed = move_speed / current_zoom
	
	# Transformujeme pohyb do izometrického priestoru
	var iso_movement = _cart_to_iso_direction(movement_input)
	
	# Rotujeme pohyb podľa aktuálneho smeru kamery
	var rotated_movement = iso_movement.rotated(current_rotation_angle)
	
	global_position += rotated_movement * adjusted_speed * delta
	
	if ChunkManager:
		ChunkManager.update_player_position(global_position)
	
	camera_moved.emit(global_position)


## Transformuje kartézsky smer na izometrický
func _cart_to_iso_direction(cart_dir: Vector2) -> Vector2:
	# V izometrickej projekcii:
	# "hore" (0,-1) ide diagonálne hore-vpravo
	# "vľavo" (-1,0) ide diagonálne hore-vľavo
	var iso_x = (cart_dir.x - cart_dir.y) * 0.5
	var iso_y = (cart_dir.x + cart_dir.y) * 0.5
	return Vector2(iso_x, iso_y).normalized()


func rotate_camera(steps: int) -> void:
	var new_direction_int = (current_direction + steps) % 4
	if new_direction_int < 0:
		new_direction_int += 4
	
	target_direction = new_direction_int as Direction
	target_rotation_angle = DIRECTION_ANGLES[target_direction]
	
	# Zabezpečíme najkratšiu cestu rotácie
	var angle_diff = target_rotation_angle - current_rotation_angle
	while angle_diff > PI:
		target_rotation_angle -= 2 * PI
		angle_diff = target_rotation_angle - current_rotation_angle
	while angle_diff < -PI:
		target_rotation_angle += 2 * PI
		angle_diff = target_rotation_angle - current_rotation_angle
	
	is_rotating = true
	print("[IsometricCamera] Rotácia na: ", Direction.keys()[target_direction])


func _update_rotation(delta: float) -> void:
	if not is_rotating:
		return
	
	var rotation_speed = (2 * PI) / rotation_duration * delta
	current_rotation_angle = move_toward(current_rotation_angle, target_rotation_angle, rotation_speed)
	
	# VIZUÁLNA ROTÁCIA - otočíme parent node (World)
	var parent = get_parent()
	if parent:
		parent.rotation = -current_rotation_angle  # Záporné, lebo rotujeme svet, nie kameru
	
	if abs(current_rotation_angle - target_rotation_angle) < 0.01:
		current_rotation_angle = target_rotation_angle
		current_direction = target_direction
		is_rotating = false
		rotation_changed.emit(current_direction)


func get_direction_index() -> int:
	return current_direction


func zoom_camera(direction: int) -> void:
	target_zoom = clamp(target_zoom + direction * zoom_speed, min_zoom, max_zoom)
	print("[IsometricCamera] Zoom: %.2f" % target_zoom)


func set_zoom_level(value: float) -> void:
	target_zoom = clamp(value, min_zoom, max_zoom)


func _update_zoom(delta: float) -> void:
	if abs(current_zoom - target_zoom) < 0.001:
		return
	
	current_zoom = lerp(current_zoom, target_zoom, 10 * delta)
	zoom = Vector2(current_zoom, current_zoom)
	
	if abs(current_zoom - target_zoom) < 0.001:
		zoom_changed.emit(current_zoom)


func _follow_target(_delta: float) -> void:
	if not follow_target:
		return
	global_position = global_position.lerp(follow_target.global_position, follow_speed)


func set_follow_target(target: Node2D) -> void:
	follow_target = target
	if target:
		global_position = target.global_position
		free_movement = false
	else:
		free_movement = true


func screen_to_world(screen_pos: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * screen_pos


func world_to_screen(world_pos: Vector2) -> Vector2:
	return get_canvas_transform() * world_pos


func get_visible_rect() -> Rect2:
	var viewport_size = get_viewport_rect().size
	var top_left = screen_to_world(Vector2.ZERO)
	var bottom_right = screen_to_world(viewport_size)
	return Rect2(top_left, bottom_right - top_left)
