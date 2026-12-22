class_name RaadSword
extends Node3D
## Raad's sword: on his back until he attacks, then in his hand for the swing and back again.
## The Unity project animates this with a rigged model; this slice builds the sword from primitives
## and moves it between two sockets with a tween, so the draw/sheathe reads on screen from day one.

var back_socket: Node3D
var hand_socket: Node3D
var blade_pivot: Node3D
var _tween: Tween
var drawn := false


func build() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.72, 0.74, 0.78)
	steel.metallic = 0.85
	steel.roughness = 0.32

	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.16, 0.13, 0.11)
	dark.roughness = 0.7

	blade_pivot = Node3D.new()
	blade_pivot.name = "BladePivot"
	add_child(blade_pivot)

	var blade := MeshInstance3D.new()
	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(0.13, 1.02, 0.028)
	blade.mesh = blade_mesh
	blade.material_override = steel
	blade.position = Vector3(0, 0.72, 0)
	blade_pivot.add_child(blade)

	var tip := MeshInstance3D.new()
	var tip_mesh := BoxMesh.new()
	tip_mesh.size = Vector3(0.09, 0.20, 0.028)
	tip.mesh = tip_mesh
	tip.material_override = steel
	tip.position = Vector3(0, 1.3, 0)
	tip.rotation.z = 0.0
	blade_pivot.add_child(tip)

	var guard := MeshInstance3D.new()
	var guard_mesh := BoxMesh.new()
	guard_mesh.size = Vector3(0.34, 0.07, 0.07)
	guard.mesh = guard_mesh
	guard.material_override = dark
	guard.position = Vector3(0, 0.2, 0)
	blade_pivot.add_child(guard)

	var grip := MeshInstance3D.new()
	var grip_mesh := BoxMesh.new()
	grip_mesh.size = Vector3(0.07, 0.22, 0.07)
	grip.mesh = grip_mesh
	grip.material_override = dark
	grip.position = Vector3(0, 0.08, 0)
	blade_pivot.add_child(grip)


func sheathe(instant := false) -> void:
	if back_socket == null:
		return
	drawn = false
	_move_to(back_socket, instant)


func draw(instant := false) -> void:
	if hand_socket == null:
		return
	drawn = true
	_move_to(hand_socket, instant)


func _move_to(socket: Node3D, instant: bool) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if instant:
		global_transform = socket.global_transform
		return
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(self, "global_position", socket.global_position, 0.12)
	_tween.tween_property(self, "global_rotation", socket.global_rotation, 0.12)


## The swing itself: a fast arc on the blade pivot, heavier and slower for the heavy attack.
func swing(heavy: bool, total: float) -> void:
	if blade_pivot == null:
		return
	var arc := 2.1 if heavy else 1.5
	var wind := 0.16 if heavy else 0.11
	blade_pivot.rotation = Vector3.ZERO
	var t := create_tween()
	t.tween_property(blade_pivot, "rotation:x", -arc * 0.35, wind)
	t.tween_property(blade_pivot, "rotation:x", arc, maxf(0.08, total - wind - 0.12))
	t.tween_property(blade_pivot, "rotation:x", 0.0, 0.12)
