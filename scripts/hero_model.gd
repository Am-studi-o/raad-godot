class_name RaadHeroModel
extends Node3D
## The real RAAD hero (assets/characters/raad_rigged_v1.glb, Mixamo rig, no animation clips).
## Everything here is procedural: idle breathing, walk/run cycle, attack twist, hit recoil. The glb has
## no clips, so the movement lives in this file - the same way the Unity slice drove its rig by code.
## The sword modelled inside the glb is hidden: the player carries RaadSword instead.

const MODEL := "res://assets/characters/raad_rigged_v1.glb"
const TARGET_HEIGHT := 1.85

var root: Node3D
var bones := {}
var _rest := {}
var _rest_pos := {}
var _t := 0.0
var _phase := 0.0


func build() -> bool:
	var packed := load(MODEL) as PackedScene
	if packed == null:
		push_warning("hero model missing: " + MODEL)
		return false
	root = packed.instantiate() as Node3D
	add_child(root)
	# the glb faces +Z; the player's forward is -Z, so turn the model round
	root.rotation.y = PI

	# hide the sword that came inside the model: the game's own sword is the one that moves
	for n in _all_nodes(root):
		if String(n.name).to_lower().contains("sword"):
			if n is Node3D:
				(n as Node3D).visible = false

	var b := _measure()
	if b.size.y > 0.01:
		var s := TARGET_HEIGHT / b.size.y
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
	return true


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


## speed: horizontal metres/second; state: "idle"/"light"/"heavy"/"dodge"/"hitstun"; t: time in that state.
func animate(delta: float, speed: float, state: String, state_time: float) -> void:
	_t += delta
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
