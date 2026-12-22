class_name RaadCameraRig
extends Node3D
## Third-person follow camera, ported from Unity's ThirdPersonCameraRig + CharacterCameraCollider.
## Holds a fixed distance behind the target, pulls in when geometry is in the way (SpringArm3D does the
## sphere cast), and turns with the mouse (right button held) or a touch drag on the right of the screen.

var target: Node3D
var yaw := 0.0
var pitch := -0.16
var spring: SpringArm3D
var camera: Camera3D
var distance := RaadSpec.CAM_DISTANCE
var _smooth_position := Vector3.ZERO
var _initialised := false


func _ready() -> void:
	spring = SpringArm3D.new()
	spring.name = "SpringArm"
	spring.spring_length = distance
	spring.margin = 0.15
	spring.collision_mask = 1
	var sphere := SphereShape3D.new()
	sphere.radius = 0.25
	spring.shape = sphere
	add_child(spring)

	camera = Camera3D.new()
	camera.name = "Camera3D"
	camera.fov = 62.0
	camera.near = 0.08
	camera.far = 400.0
	camera.position = Vector3(0, 0, distance)
	spring.add_child(camera)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
			_rotate(event.relative)
	elif event is InputEventScreenDrag:
		if event.position.x > get_viewport().get_visible_rect().size.x * 0.35:
			_rotate(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = clampf(distance - 0.4, 2.0, 7.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = clampf(distance + 0.4, 2.0, 7.0)


func _rotate(relative: Vector2) -> void:
	yaw -= relative.x * 0.005
	pitch = clampf(pitch - relative.y * 0.004, -1.1, 0.55)


func _process(delta: float) -> void:
	if target == null:
		return
	var wanted := target.global_position + Vector3.UP * (RaadSpec.CAM_HEIGHT * 0.85)
	if not _initialised:
		_smooth_position = wanted
		_initialised = true
	_smooth_position = _smooth_position.lerp(wanted, clampf(RaadSpec.CAM_FOLLOW_SHARPNESS * delta, 0.0, 1.0))
	global_position = _smooth_position
	rotation = Vector3(pitch, yaw, 0.0)
	spring.spring_length = distance
	camera.position = Vector3(0, 0, distance)


func flat_forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


func flat_right() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))
