class_name RaadEnemy
extends CharacterBody3D
## One enemy for the slice: a village soldier that walks to the player, winds up and strikes.
## HP and hitstun are the Unity placeholders (PlaceholderNumbers.EnemyHitPoints = 30, three clean
## light contacts), so the feel of one exchange matches the Unity build.

signal health_changed(current: float, maximum: float)
signal defeated

const ENEMY_MODEL := "res://assets/characters/enemies/monk.glb"

var health := RaadSpec.ENEMY_HIT_POINTS
var player: RaadPlayer
var spawn_position := Vector3.ZERO

var _stun := 0.0
var _attack_cd := 0.0
var _windup := -1.0
var _dead := false
var _respawn := 0.0
var _body_material: StandardMaterial3D
var hero: RaadHeroModel
var _anim_state := "idle"
var _anim_time := 0.0
var _hp_back: MeshInstance3D
var _hp_fill: MeshInstance3D


func _ready() -> void:
	add_to_group("enemies")
	if spawn_position == Vector3.ZERO:
		spawn_position = global_position
	_build()


func _build() -> void:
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
	if not hero.build(ENEMY_MODEL, Color(0.52, 0.55, 0.68, 1.0), 1.85, false):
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
	_hp_back.position = Vector3(0, 2.05, 0)
	_hp_fill.position = Vector3(0, 2.05, 0.01)


func _bar(color: Color, ratio: float) -> MeshInstance3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.no_depth_test = false
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55 * ratio, 0.05)
	mi.mesh = quad
	mi.material_override = mat
	add_child(mi)
	return mi


func show_bar(on: bool) -> void:
	if _hp_back != null:
		_hp_back.visible = on
	if _hp_fill != null:
		_hp_fill.visible = on


func _update_bar() -> void:
	var ratio := clampf(health / RaadSpec.ENEMY_HIT_POINTS, 0.0, 1.0)
	if _hp_fill != null:
		var quad := _hp_fill.mesh as QuadMesh
		quad.size = Vector2(0.55 * ratio, 0.05)
		_hp_fill.position.x = -0.275 * (1.0 - ratio)


func _physics_process(delta: float) -> void:
	if _dead:
		_respawn -= delta
		if _respawn <= 0.0:
			_revive()
		return
	if player == null or not is_instance_valid(player):
		return

	_stun = maxf(0.0, _stun - delta)
	_attack_cd = maxf(0.0, _attack_cd - delta)

	var to := player.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	var dir := to.normalized() if dist > 0.01 else Vector3.ZERO

	if _stun > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
	elif _windup >= 0.0:
		_windup -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		if _windup < 0.0:
			if dist <= RaadSpec.ENEMY_ATTACK_RANGE + 0.4:
				player.take_damage(RaadSpec.ENEMY_DAMAGE, global_position)
			_attack_cd = RaadSpec.ENEMY_ATTACK_INTERVAL
	else:
		if dist > RaadSpec.ENEMY_SIGHT:
			velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
		elif dist > RaadSpec.ENEMY_ATTACK_RANGE - 0.3:
			velocity.x = dir.x * RaadSpec.ENEMY_SPEED
			velocity.z = dir.z * RaadSpec.ENEMY_SPEED
		else:
			velocity.x = 0.0
			velocity.z = 0.0
			if _attack_cd <= 0.0:
				_windup = RaadSpec.ENEMY_ATTACK_WINDUP

	if dir.length() > 0.01 and _windup < 0.0:
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), clampf(8.0 * delta, 0.0, 1.0))

	if not is_on_floor():
		velocity.y += RaadSpec.GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -2.0

	move_and_slide()
	if hero != null:
		_anim_time += delta
		var st := "idle"
		if _windup >= 0.0:
			st = "light"
			_anim_time = RaadSpec.ENEMY_ATTACK_WINDUP - _windup
		elif _stun > 0.0:
			st = "hitstun"
		hero.animate(delta, Vector2(velocity.x, velocity.z).length(), st, _anim_time)


func take_damage(amount: float, from: Vector3) -> void:
	if _dead:
		return
	health = maxf(0.0, health - amount)
	_stun = RaadSpec.ENEMY_HITSTUN
	_windup = -1.0
	health_changed.emit(health, RaadSpec.ENEMY_HIT_POINTS)
	_update_bar()
	var away := global_position - from
	away.y = 0.0
	if away.length() > 0.01:
		velocity += away.normalized() * 2.5
	_flash()
	if health <= 0.0:
		_die()


func _flash() -> void:
	if _body_material == null:
		return
	_body_material.albedo_color = Color(0.85, 0.35, 0.3)
	var t := create_tween()
	t.tween_property(_body_material, "albedo_color", Color(0.34, 0.12, 0.12), 0.18)


func _die() -> void:
	_dead = true
	_respawn = 4.0
	visible = false
	defeated.emit()


## Puts a recycled body back on the field at a new spot (the stage pool calls this).
func reset_for_spawn(pos: Vector3) -> void:
	_dead = false
	health = RaadSpec.ENEMY_HIT_POINTS
	_stun = 0.0
	_windup = -1.0
	_attack_cd = 0.0
	_respawn = 0.0
	spawn_position = pos
	global_position = pos
	velocity = Vector3.ZERO
	visible = true
	set_physics_process(true)
	_update_bar()
	health_changed.emit(health, RaadSpec.ENEMY_HIT_POINTS)


func is_dead() -> bool:
	return _dead


## A body the stage has finished with: it stays down instead of reviving, and goes back to the pool.
func retire() -> void:
	_dead = true
	_respawn = 1.0e9
	visible = false


func _revive() -> void:
	_dead = false
	health = RaadSpec.ENEMY_HIT_POINTS
	global_position = spawn_position
	velocity = Vector3.ZERO
	visible = true
	_update_bar()
	health_changed.emit(health, RaadSpec.ENEMY_HIT_POINTS)
