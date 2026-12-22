import re

# ---------------------------------------------------------------- player: sword follows the hand bone
p = 'scripts/player.gd'
s = open(p).read()

old_body = '''	_back_socket = Node3D.new()
	_back_socket.name = "Socket_Back"
	_back_socket.position = Vector3(0.16, 1.24, -0.22)
	_back_socket.rotation = Vector3(0.35, 0.0, -0.75)
	add_child(_back_socket)

	_hand_socket = Node3D.new()
	_hand_socket.name = "Socket_Hand"
	_hand_socket.position = Vector3(0.34, 1.02, 0.30)
	_hand_socket.rotation = Vector3(-0.15, 0.0, 0.0)
	add_child(_hand_socket)'''

new_body = '''	_back_socket = Node3D.new()
	_back_socket.name = "Socket_Back"
	_back_socket.position = Vector3(0.16, 1.24, -0.22)
	_back_socket.rotation = Vector3(0.35, 0.0, -0.75)
	add_child(_back_socket)

	_hand_socket = Node3D.new()
	_hand_socket.name = "Socket_Hand"
	_hand_socket.position = Vector3(0.34, 1.02, 0.30)
	_hand_socket.rotation = Vector3(-0.15, 0.0, 0.0)
	add_child(_hand_socket)'''

assert old_body in s

# constants for the two grip offsets, tuned against the rig
s = s.replace('''var hero_model: RaadHeroModel''', '''var hero_model: RaadHeroModel

# the sword is placed on the rig's bones every frame, so it moves with the hand and never floats
const HAND_GRIP := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3.ZERO)
const BACK_CARRY := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3(0.06, 0.12, 0.16))
var _sword_follow := 0.0''')

# replace the per-frame movement with bone following
s = s.replace('''	move_and_slide()
	if hero_model != null:''', '''	move_and_slide()
	_update_sword_on_bones(delta)
	if hero_model != null:''')

s = s.replace('''func _state_name() -> String:''', '''## Puts the sword on the rig: on the spine when it is sheathed, in the right hand when it is drawn,
## blended over a tenth of a second so the draw reads as a draw.
func _update_sword_on_bones(delta: float) -> void:
	if sword == null or hero_model == null:
		return
	var hand := hero_model.bone("RightHand")
	var spine := hero_model.bone("Spine2")
	if hand == null or spine == null:
		return
	var wanted := 1.0 if sword.drawn else 0.0
	_sword_follow = move_toward(_sword_follow, wanted, delta / 0.10)
	var carry := spine.global_transform * BACK_CARRY
	var grip := hand.global_transform * HAND_GRIP
	sword.global_transform = carry.interpolate_with(grip, smoothstep(0.0, 1.0, _sword_follow))


func _state_name() -> String:''')
open(p, 'w').write(s)

# ---------------------------------------------------------------- enemy: a real model, tinted dark
p = 'scripts/enemy.gd'
s = open(p).read()

s = s.replace('''var _body_material: StandardMaterial3D''', '''var _body_material: StandardMaterial3D
var hero: RaadHeroModel
var _anim_state := "idle"
var _anim_time := 0.0''')

old_build_start = s.index('func _build() -> void:')
old_build_end = s.index('func _bar(color: Color, ratio: float) -> MeshInstance3D:')
new_build = '''func _build() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.42
	capsule.height = 1.85
	shape.shape = capsule
	shape.position = Vector3(0, 0.92, 0)
	add_child(shape)

	# the same rigged character as the player, tinted black so the two are not the same man on screen
	hero = RaadHeroModel.new()
	hero.name = "EnemyModel"
	add_child(hero)
	if not hero.build(RaadHeroModel.MODEL, Color(0.09, 0.09, 0.11, 1.0), 1.8, true):
		hero.queue_free()
		hero = null
		_body_material = StandardMaterial3D.new()
		_body_material.albedo_color = Color(0.34, 0.12, 0.12)
		var torso := MeshInstance3D.new()
		var torso_mesh := CapsuleMesh.new()
		torso_mesh.radius = 0.36
		torso_mesh.height = 1.25
		torso.mesh = torso_mesh
		torso.material_override = _body_material
		torso.position = Vector3(0, 0.95, 0)
		add_child(torso)

	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = Color(0.55, 0.56, 0.58)
	blade_mat.metallic = 0.7
	blade_mat.roughness = 0.4
	var blade := MeshInstance3D.new()
	blade.name = "Cleaver"
	var blade_mesh := BoxMesh.new()
	blade_mesh.size = Vector3(0.09, 0.62, 0.03)
	blade.mesh = blade_mesh
	blade.material_override = blade_mat
	blade.position = Vector3(0.42, 1.05, 0.28)
	blade.rotation.x = 0.4
	add_child(blade)

	_hp_back = _bar(Color(0.05, 0.05, 0.06), 1.0)
	_hp_fill = _bar(Color(0.75, 0.18, 0.14), 1.0)
	_hp_back.position = Vector3(0, 2.25, 0)
	_hp_fill.position = Vector3(0, 2.25, 0.01)


'''
s = s[:old_build_start] + new_build + s[old_build_end:]

# animate the enemy rig
s = s.replace('''	move_and_slide()''', '''	move_and_slide()
	if hero != null:
		_anim_time += delta
		var st := "idle"
		if _windup >= 0.0:
			st = "light"
			_anim_time = RaadSpec.ENEMY_ATTACK_WINDUP - _windup
		elif _stun > 0.0:
			st = "hitstun"
		hero.animate(delta, Vector2(velocity.x, velocity.z).length(), st, _anim_time)''', 1)

s = s.replace('''func _flash() -> void:
	if _body_material == null:
		return''', '''func _flash() -> void:
	if _body_material == null:
		return''')
open(p, 'w').write(s)
print("patched player.gd and enemy.gd")
