class_name RaadHeroModel
extends Node3D
## A rigged character from assets/characters (Mixamo skeleton, no animation clips in the glb).
## Everything here is procedural: idle breathing, walk/run cycle, attack twist, hit recoil - the glb has
## no clips, so the movement lives in this file, the same way the Unity slice drove its rig by code.
## The sword modelled inside the glb is hidden: the player carries RaadSword instead.
## The model's head has no face texture (flat skin material), so a hood and a shadowed face are built
## over it here; without them the head reads as a blank ball on screen.

const MODEL := "res://assets/characters/raad_rigged_v1.glb"
const TARGET_HEIGHT := 1.85

var root: Node3D
var bones := {}
var _rest := {}
var _rest_pos := {}
var _t := 0.0
var _phase := 0.0
var _hood: Node3D
var _player: AnimationPlayer
var _clips := {}


func build(model_path := MODEL, tint := Color(0, 0, 0, 0), height := TARGET_HEIGHT, hood := true) -> bool:
	var packed := load(model_path) as PackedScene
	if packed == null:
		push_warning("character model missing: " + model_path)
		return false
	root = packed.instantiate() as Node3D
	add_child(root)
	# the glb faces +Z; the player's forward is -Z, so turn the model round
	root.rotation.y = PI

	# hide the sword that came inside the model: the game's own sword is the one that moves
	for n in _all_nodes(root):
		if String(n.name).to_lower().contains("sword") and n is Node3D:
			(n as Node3D).visible = false

	if tint.a > 0.0:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = 0.7
		for n in _all_nodes(root):
			var mi := n as MeshInstance3D
			if mi != null and mi.mesh != null:
				mi.material_override = mat

	var b := _measure()
	if b.size.y > 0.01:
		var s := height / b.size.y
		root.scale = Vector3.ONE * s
		b = _measure()
		root.position.y -= b.position.y

	for n in _all_nodes(root):
		var nm := String(n.name)
		for key in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head",
				"LeftArm", "RightArm", "LeftForeArm", "RightForeArm",
				"LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot",
				"RightHand", "LeftHand"]:
			if nm.ends_with(key) and not bones.has(key):
				bones[key] = n
	for key in bones.keys():
		_rest[key] = (bones[key] as Node3D).rotation
		_rest_pos[key] = (bones[key] as Node3D).position

	# The Unity character GLBs ship their clips inside the file (Idle, Walk, Run, Attack, Hit, Death...).
	# When they are there, play them by name; only fall back to the procedural cycle when they are not.
	_collect_clips()

	if hood and _clips.is_empty():
		_build_hood()
	return true


func _collect_clips() -> void:
	for n in _all_nodes(root):
		var ap := n as AnimationPlayer
		if ap != null:
			_player = ap
			break
	if _player == null:
		return
	for name in _player.get_animation_list():
		var key := String(name)
		if key.begins_with("RESET"):
			continue
		_clips[key] = true


func has_clips() -> bool:
	return not _clips.is_empty()


func clip_names() -> Array:
	return _clips.keys()


## Plays a clip if the model has one under that name; returns false when the model has no clips,
## which is the signal to fall back to the procedural cycle.
func play(clip: String, blend := 0.18) -> bool:
	if _player == null or not _clips.has(clip):
		return false
	_player.play(clip, blend)
	return true


## A hood and a shadowed face over the model's blank head: the glb ships the head with a flat skin
## material and no face texture, and a bare ball reads as a bug on screen.
func _build_hood() -> void:
	var head := bones.get("Head") as Node3D
	if head == null:
		return
	_hood = Node3D.new()
	_hood.name = "Hood"
	head.add_child(_hood)

	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.20, 0.07, 0.07)
	cloth.roughness = 0.9

	var shadow := StandardMaterial3D.new()
	shadow.albedo_color = Color(0.05, 0.04, 0.04)
	shadow.roughness = 1.0

	# the cowl: a squashed sphere behind and over the skull
	var cowl := MeshInstance3D.new()
	var cowl_mesh := SphereMesh.new()
	cowl_mesh.radius = 0.145
	cowl_mesh.height = 0.30
	cowl.mesh = cowl_mesh
	cowl.material_override = cloth
	cowl.position = Vector3(0.0, 0.045, 0.012)
	cowl.scale = Vector3(1.12, 1.15, 1.12)
	_hood.add_child(cowl)

	# the face in shadow, a touch in front of the skull
	var face := MeshInstance3D.new()
	var face_mesh := SphereMesh.new()
	face_mesh.radius = 0.105
	face_mesh.height = 0.20
	face.mesh = face_mesh
	face.material_override = shadow
	face.position = Vector3(0.0, 0.005, -0.062)
	face.scale = Vector3(1.0, 1.05, 0.5)
	_hood.add_child(face)

	# a short mantle over the shoulders so the hood does not look stuck on
	var mantle := MeshInstance3D.new()
	var mantle_mesh := SphereMesh.new()
	mantle_mesh.radius = 0.2
	mantle_mesh.height = 0.16
	mantle.mesh = mantle_mesh
	mantle.material_override = cloth
	mantle.position = Vector3(0.0, -0.05, 0.02)
	mantle.scale = Vector3(1.35, 0.6, 1.2)
	_hood.add_child(mantle)


func _all_nodes(n: Node) -> Array:
	var out := []
	var stack := [n]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		out.append(cur)
		for c in cur.get_children():
			stack.append(c)
	return out


func _measure() -> AABB:
	var inv := root.global_transform.affine_inverse()
	var out := AABB()
	var first := true
	for n in _all_nodes(root):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or not mi.visible:
			continue
		var box: AABB = inv * mi.global_transform * mi.get_aabb()
		if first:
			out = box
			first = false
		else:
			out = out.merge(box)
	return out


func bone(name_key: String) -> Node3D:
	return bones.get(name_key) as Node3D


## speed: horizontal metres/second; state: "idle"/"light"/"heavy"/"dodge"/"hitstun"; t: time in that state.
func animate(delta: float, speed: float, state: String, state_time: float) -> void:
	_t += delta
	if has_clips():
		_animate_with_clips(speed, state)
		return
	var moving := speed > 0.2
	var run := speed > 6.0
	var rate := 9.5 if run else 5.5
	if moving:
		_phase += delta * rate
	var swing := (sin(_phase) * (0.8 if run else 0.45)) if moving else 0.0
	var bob := absf(sin(_phase)) * (0.05 if moving else 0.0)
	var breath := sin(_t * 1.9) * 0.015

	_rot("Hips", Vector3(0.0, sin(_phase) * 0.06 if moving else 0.0, 0.0))
	_bob(bob + breath)
	_rot("Spine", Vector3(0.03 if moving else 0.0, -swing * 0.08, 0.0))
	_rot("Spine1", Vector3(0.0, -swing * 0.10, 0.0))
	_rot("Spine2", Vector3(0.0, -swing * 0.12, 0.0))
	_rot("Neck", Vector3(-0.04, swing * 0.06, 0.0))
	_rot("LeftUpLeg", Vector3(swing, 0.0, 0.0))
	_rot("RightUpLeg", Vector3(-swing, 0.0, 0.0))
	_rot("LeftLeg", Vector3(-maxf(0.0, swing) * 0.6, 0.0, 0.0))
	_rot("RightLeg", Vector3(-maxf(0.0, -swing) * 0.6, 0.0, 0.0))
	_rot("LeftArm", Vector3(-swing * 0.7, 0.0, 0.06))
	_rot("RightArm", Vector3(swing * 0.7, 0.0, -0.06))

	match state:
		"light":
			var k := clampf(state_time / 0.35, 0.0, 1.0)
			var arc := sin(k * PI)
			_rot("Spine2", Vector3(0.0, -0.9 * arc, 0.0))
			_rot("RightArm", Vector3(-1.5 * arc, 0.0, -0.4 * arc))
			_rot("RightForeArm", Vector3(-0.5 * arc, 0.0, 0.0))
			_rot("LeftArm", Vector3(0.4 * arc, 0.0, 0.2 * arc))
		"heavy":
			var k2 := clampf(state_time / 0.4, 0.0, 1.0)
			var arc2 := sin(k2 * PI)
			_rot("Spine2", Vector3(0.1 * arc2, -1.3 * arc2, 0.0))
			_rot("RightArm", Vector3(-2.1 * arc2, 0.0, -0.6 * arc2))
			_rot("RightForeArm", Vector3(-0.7 * arc2, 0.0, 0.0))
			_rot("LeftUpLeg", Vector3(-0.2 * arc2, 0.0, 0.0))
		"dodge":
			_rot("Hips", Vector3(0.25, 0.0, 0.0))
			_rot("Spine1", Vector3(0.2, 0.0, 0.0))
		"hitstun":
			var k3 := clampf(state_time / 0.25, 0.0, 1.0)
			_rot("Spine1", Vector3(-0.35 * (1.0 - k3), 0.0, 0.0))
			_rot("Head", Vector3(-0.2 * (1.0 - k3), 0.0, 0.0))


func _animate_with_clips(speed: float, state: String) -> void:
	match state:
		"light", "heavy":
			play("Attack", 0.08)
		"hitstun":
			play("Hit", 0.06)
		"dodge":
			play("Dodge", 0.06)
		_:
			if speed > 6.0:
				play("Run", 0.2)
			elif speed > 0.2:
				play("Walk", 0.2)
			else:
				play("Idle", 0.25)


func _rot(key: String, delta_rot: Vector3) -> void:
	var node := bones.get(key) as Node3D
	if node == null:
		return
	var rest: Vector3 = _rest[key]
	node.rotation = rest + delta_rot


func _bob(amount: float) -> void:
	var hips := bones.get("Hips") as Node3D
	if hips == null:
		return
	var rest: Vector3 = _rest_pos["Hips"]
	hips.position = Vector3(rest.x, rest.y + amount, rest.z)
