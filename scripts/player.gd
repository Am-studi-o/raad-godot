class_name RaadPlayer
extends CharacterBody3D
## The player: movement, the light/heavy/dodge state machine and the sword on his back.
## Numbers come from RaadSpec (ported from Unity's CombatNumbers.cs), so the slice plays with the same
## timings the Unity build was tuned to: light 0.32 s to the damage frame / 0.71 s total, heavy 0.33/0.74,
## dodge 0.433 s over 2.32 m with i-frames from 0.067 s to 0.350 s.

signal health_changed(current: float, maximum: float)
signal stamina_changed(current: float, maximum: float)
signal state_changed(state_name: String)
signal hit_landed(damage: float, target_name: String)

enum State { IDLE, LIGHT, HEAVY, DODGE, HITSTUN }

var health := RaadSpec.PLAYER_MAX_HEALTH
var stamina := RaadSpec.STAMINA_MAX
var state: int = State.IDLE
var state_elapsed := 0.0

var camera_rig: RaadCameraRig
var sword: RaadSword
var touch_move := Vector2.ZERO
var guarding := false
var _deflect_window := 0.0
var _heal_cd := 0.0
var touch_attack := false
var touch_jump := false
var touch_dodge := false

var _stamina_delay := 0.0
var _dodge_cd := 0.0
var _iframe := 0.0
var _hit_fired := false
var _dodge_dir := Vector3.ZERO
var _spawn := Vector3.ZERO
var _hand_socket: Node3D
var _back_socket: Node3D
var _swing_arm: Node3D
var hero_model: RaadHeroModel

# the sword is placed on the rig's bones every frame, so it moves with the hand and never floats
# bone axes on this rig: +Y up the bone, +X forward, +Z to the character's right
var HAND_GRIP := Transform3D(Basis(), Vector3(0.0, 0.04, 0.0))
var BACK_CARRY := Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(-38.0)) * Basis(Vector3(1, 0, 0), deg_to_rad(96.0)), Vector3(-0.14, 0.22, 0.04))
var _sword_follow := 0.0
var _printed_bones := false


func _ready() -> void:
	add_to_group("player")
	_spawn = RaadSpec.PLAYER_START
	_build_body()
	_build_sword()
	health_changed.emit(health, RaadSpec.PLAYER_MAX_HEALTH)
	stamina_changed.emit(stamina, RaadSpec.STAMINA_MAX)


# ---------------------------------------------------------------- body

func _build_body() -> void:
	var shape := CollisionShape3D.new()
	shape.name = "BodyShape"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)

	var hero := RaadHeroModel.new()
	hero.name = "HeroModel"
	add_child(hero)
	if hero.build():
		_settle_later(hero)
		hero_model = hero
	else:
		hero.queue_free()
		_build_fallback_body()

	_back_socket = Node3D.new()
	_back_socket.name = "Socket_Back"
	_back_socket.position = Vector3(0.16, 1.24, -0.22)
	_back_socket.rotation = Vector3(0.35, 0.0, -0.75)
	add_child(_back_socket)

	_hand_socket = Node3D.new()
	_hand_socket.name = "Socket_Hand"
	_hand_socket.position = Vector3(0.34, 1.02, 0.30)
	_hand_socket.rotation = Vector3(-0.15, 0.0, 0.0)
	add_child(_hand_socket)


## Only used when the rigged model is missing: a capsule body so the slice still runs.
func _build_fallback_body() -> void:
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.20, 0.22, 0.26)
	var torso := MeshInstance3D.new()
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.32
	torso_mesh.height = 1.15
	torso.mesh = torso_mesh
	torso.material_override = cloth
	torso.position = Vector3(0, 0.95, 0)
	add_child(torso)


func _build_sword() -> void:
	sword = RaadSword.new()
	sword.name = "Sword"
	add_child(sword)
	sword.build()
	sword.scale = Vector3(0.40, 0.40, 0.40)
	sword.back_socket = _back_socket
	sword.hand_socket = _hand_socket
	sword.sheathe(true)


# ---------------------------------------------------------------- loop

func _settle_later(h: RaadHeroModel) -> void:
	await get_tree().create_timer(0.45).timeout
	h.settle_on_ground()


func _physics_process(delta: float) -> void:
	if delta <= 0.0:
		return
	state_elapsed += delta
	_iframe = maxf(0.0, _iframe - delta)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	_tick_stamina(delta)
	_tick_state()

	if _pressed_once("light", KEY_J):
		try_light()
	if _pressed_once("heavy", KEY_K):
		try_heavy()
	if _pressed_once("jump", KEY_SPACE):
		try_jump()
	if _pressed_once("dodge", KEY_Q) or _pressed_once("dodge_alt", KEY_L):
		try_dodge()

	var move := _move_input()
	var dir := Vector3.ZERO
	if camera_rig != null:
		dir = camera_rig.flat_forward() * move.y + camera_rig.flat_right() * move.x
	if dir.length() > 1.0:
		dir = dir.normalized()

	var speed := RaadSpec.SPRINT_SPEED if Input.is_physical_key_pressed(KEY_SHIFT) else RaadSpec.WALK_SPEED

	match state:
		State.DODGE:
			var dodge_speed := RaadSpec.DODGE_DISTANCE / RaadSpec.DODGE_TOTAL
			velocity.x = _dodge_dir.x * dodge_speed
			velocity.z = _dodge_dir.z * dodge_speed
		State.HITSTUN:
			velocity.x = move_toward(velocity.x, 0.0, 18.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 18.0 * delta)
		_:
			velocity.x = dir.x * speed
			velocity.z = dir.z * speed

	if not is_on_floor():
		velocity.y += RaadSpec.GRAVITY * delta
	elif velocity.y < 0.0:
		velocity.y = -2.0

	if dir.length() > 0.05 and state != State.DODGE:
		var yaw := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, yaw, clampf(RaadSpec.TURN_RATE * delta, 0.0, 1.0))

	move_and_slide()
	_update_sword_on_bones(delta)
	if hero_model != null:
		var speed_now := Vector2(velocity.x, velocity.z).length()
		hero_model.animate(delta, speed_now, _state_name(), state_elapsed)


var _prev_keys := {}

## True only on the frame a key goes down, so holding it does not repeat the action.
func _pressed_once(id: String, keycode: int) -> bool:
	var down := Input.is_physical_key_pressed(keycode)
	var was: bool = _prev_keys.get(id, false)
	_prev_keys[id] = down
	return down and not was


func _move_input() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if v.length() < 0.1 and touch_move.length() > 0.12:
		v = touch_move
	if v.length() > 1.0:
		v = v.normalized()
	return v


func _tick_stamina(delta: float) -> void:
	_deflect_window = maxf(0.0, _deflect_window - delta)
	_heal_cd = maxf(0.0, _heal_cd - delta)
	if _stamina_delay > 0.0:
		_stamina_delay -= delta
		return
	if stamina < RaadSpec.STAMINA_MAX:
		stamina = minf(RaadSpec.STAMINA_MAX, stamina + RaadSpec.STAMINA_REGEN_PER_SECOND * delta)
		stamina_changed.emit(stamina, RaadSpec.STAMINA_MAX)


func _tick_state() -> void:
	match state:
		State.LIGHT:
			if not _hit_fired and state_elapsed >= RaadSpec.LIGHT_DAMAGE_FRAME:
				_hit_fired = true
				_fire_hit(RaadSpec.LIGHT_DAMAGE)
			if state_elapsed >= RaadSpec.LIGHT_TOTAL:
				_end_action()
		State.HEAVY:
			if not _hit_fired and state_elapsed >= RaadSpec.HEAVY_DAMAGE_FRAME:
				_hit_fired = true
				_fire_hit(RaadSpec.HEAVY_DAMAGE)
			if state_elapsed >= RaadSpec.HEAVY_TOTAL:
				_end_action()
		State.DODGE:
			if state_elapsed >= RaadSpec.DODGE_TOTAL:
				_end_action()
		State.HITSTUN:
			if state_elapsed >= RaadSpec.PLAYER_HITSTUN:
				_end_action()


func _end_action() -> void:
	state = State.IDLE
	state_elapsed = 0.0
	_hit_fired = false
	if sword != null:
		sword.sheathe()
	state_changed.emit("idle")


# ---------------------------------------------------------------- actions

## Puts the sword on the rig: on the spine when it is sheathed, in the right hand when it is drawn,
## blended over a tenth of a second so the draw reads as a draw.
func _update_sword_on_bones(delta: float) -> void:
	if sword == null or hero_model == null:
		return
	if not hero_model.has_bone("RightHand") or not hero_model.has_bone("Spine2"):
		return
	var wanted := 1.0 if sword.drawn else 0.0
	_sword_follow = move_toward(_sword_follow, wanted, delta / 0.10)
	if not _printed_bones:
		_printed_bones = true
		var hb := hero_model.bone_transform("RightHand")
		var sb := hero_model.bone_transform("Spine2")
		print("[RAAD-BONES] hand x=%s y=%s z=%s origin=%s" % [str(hb.basis.x), str(hb.basis.y), str(hb.basis.z), str(hb.origin)])
		print("[RAAD-BONES] spine x=%s y=%s z=%s origin=%s" % [str(sb.basis.x), str(sb.basis.y), str(sb.basis.z), str(sb.origin)])
	var spine_bone := hero_model.bone_transform("Spine2")
	spine_bone.basis = spine_bone.basis.orthonormalized()
	var hand_bone := hero_model.bone_transform("RightHand")
	hand_bone.basis = hand_bone.basis.orthonormalized()
	var carry := spine_bone * BACK_CARRY
	var grip := hand_bone * HAND_GRIP
	sword.global_transform = carry.interpolate_with(grip, smoothstep(0.0, 1.0, _sword_follow))
	sword.visible = _sword_follow > 0.02


func _state_name() -> String:
	match state:
		State.LIGHT: return "light"
		State.HEAVY: return "heavy"
		State.DODGE: return "dodge"
		State.HITSTUN: return "hitstun"
	return "idle"


func can_act() -> bool:
	return state == State.IDLE


func try_light() -> bool:
	if not can_act():
		return false
	if stamina < RaadSpec.LIGHT_STAMINA:
		return false
	_spend(RaadSpec.LIGHT_STAMINA)
	state = State.LIGHT
	state_elapsed = 0.0
	_hit_fired = false
	sword.draw()
	sword.swing(false, RaadSpec.LIGHT_TOTAL)
	state_changed.emit("light")
	return true


func try_heavy() -> bool:
	if not can_act():
		return false
	if stamina < RaadSpec.HEAVY_STAMINA:
		return false
	_spend(RaadSpec.HEAVY_STAMINA)
	state = State.HEAVY
	state_elapsed = 0.0
	_hit_fired = false
	sword.draw()
	sword.swing(true, RaadSpec.HEAVY_TOTAL)
	state_changed.emit("heavy")
	return true


func try_dodge() -> bool:
	if not can_act() or _dodge_cd > 0.0:
		return false
	if stamina < RaadSpec.DODGE_STAMINA:
		return false
	_spend(RaadSpec.DODGE_STAMINA)
	var dir := _move_input()
	var world := Vector3.ZERO
	if camera_rig != null:
		world = camera_rig.flat_forward() * dir.y + camera_rig.flat_right() * dir.x
	if world.length() < 0.1:
		world = -global_transform.basis.z
	_dodge_dir = world.normalized()
	_dodge_cd = RaadSpec.DODGE_COOLDOWN
	state = State.DODGE
	state_elapsed = 0.0
	_iframe = RaadSpec.DODGE_IFRAME_END
	state_changed.emit("dodge")
	return true


func try_jump() -> bool:
	if not can_act() or not is_on_floor():
		return false
	velocity.y = RaadSpec.JUMP_VELOCITY
	return true


func _spend(amount: float) -> void:
	stamina = maxf(0.0, stamina - amount)
	_stamina_delay = RaadSpec.STAMINA_REGEN_DELAY
	stamina_changed.emit(stamina, RaadSpec.STAMINA_MAX)


func _fire_hit(damage: float) -> void:
	var half_angle := deg_to_rad(RaadSpec.ATTACK_HALF_ANGLE_DEG)
	var forward := -global_transform.basis.z
	for e in get_tree().get_nodes_in_group("enemies"):
		if not (e is Node3D):
			continue
		var target := e as Node3D
		var to := target.global_position - global_position
		to.y = 0.0
		if to.length() > RaadSpec.ATTACK_RANGE + 0.6:
			continue
		if forward.angle_to(to.normalized()) > half_angle:
			continue
		if target.has_method("take_damage"):
			target.take_damage(damage, global_position)
			hit_landed.emit(damage, target.name)


# ---------------------------------------------------------------- damage

func take_damage(amount: float, from: Vector3) -> void:
	if _iframe > 0.0:
		return
	if _deflect_window > 0.0:
		# a clean deflect: no damage, and the attacker eats the counter
		_deflect_window = 0.0
		state = State.IDLE
		return
	if guarding:
		amount *= 0.25
	health = maxf(0.0, health - amount)
	_iframe = RaadSpec.PLAYER_POST_HIT_IFRAMES
	health_changed.emit(health, RaadSpec.PLAYER_MAX_HEALTH)
	state = State.HITSTUN
	state_elapsed = 0.0
	var away := global_position - from
	away.y = 0.0
	if away.length() > 0.01:
		velocity += away.normalized() * 3.0
	if health <= 0.0:
		_respawn()


func set_guard(on: bool) -> void:
	guarding = on and can_act()


func try_deflect() -> bool:
	if not can_act():
		return false
	_deflect_window = 0.30
	return true


func try_heal() -> bool:
	if _heal_cd > 0.0 or health >= RaadSpec.PLAYER_MAX_HEALTH:
		return false
	_heal_cd = 8.0
	health = minf(RaadSpec.PLAYER_MAX_HEALTH, health + 35.0)
	health_changed.emit(health, RaadSpec.PLAYER_MAX_HEALTH)
	return true


func _respawn() -> void:
	health = RaadSpec.PLAYER_MAX_HEALTH
	stamina = RaadSpec.STAMINA_MAX
	global_position = _spawn + Vector3(0, 0.2, 0)
	velocity = Vector3.ZERO
	state = State.IDLE
	health_changed.emit(health, RaadSpec.PLAYER_MAX_HEALTH)
	stamina_changed.emit(stamina, RaadSpec.STAMINA_MAX)
