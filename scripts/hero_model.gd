class_name RaadHeroModel
extends Node3D
## The real RAAD knight (assets/characters/knight_rigged_120k.glb: 120k triangles, one skin,
## 22 Mixamo bones, one material with an embedded JPEG, no animation clips).
## Because the file carries no clips, the movement is written here: idle breathing, walk/run cycle,
## attack twist, dodge lean and hit recoil, all applied to the Skeleton3D's bone poses.
## If a model arrives that does carry clips, they are played by name instead (see _collect_clips).

const MODEL := "res://assets/characters/knight_final.glb"
const TARGET_HEIGHT := 1.9

var root: Node3D
var skel: Skeleton3D
var bones := {}          # key -> {node: Node3D} for node-based rigs
var bone_idx := {}       # key -> bone index for Skeleton3D rigs
var _rest := {}
var _rest_pos := {}
var _t := 0.0
var _phase := 0.0
var _player: AnimationPlayer
var clip_count := 0
var _clips := {}

const KEYS := ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head",
	"LeftArm", "RightArm", "LeftForeArm", "RightForeArm",
	"LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot",
	"RightHand", "LeftHand"]


func build(model_path := MODEL, tint := Color(0, 0, 0, 0), height := TARGET_HEIGHT, repair_rig := true) -> bool:
	var packed := load(model_path) as PackedScene
	if packed == null:
		push_warning("character model missing: " + model_path)
		return false
	root = packed.instantiate() as Node3D
	add_child(root)
	# the glb faces +Z; the player's forward is -Z, so turn the model round
	root.rotation.y = PI

	for n in _all_nodes(root):
		if String(n.name).to_lower().contains("sword") and n is Node3D:
			(n as Node3D).visible = false

	if tint.a > 0.0:
		# tint MULTIPLIES the model's own textures. A flat override wiped every detail and turned
		# the enemies into featureless black shapes.
		for n in _all_nodes(root):
			var mi := n as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for i in mi.mesh.get_surface_count():
				var src := mi.get_active_material(i)
				if src == null:
					continue
				var m := src.duplicate() as StandardMaterial3D
				if m == null:
					continue
				m.albedo_color = Color(
					m.albedo_color.r * tint.r,
					m.albedo_color.g * tint.g,
					m.albedo_color.b * tint.b, m.albedo_color.a)
				m.roughness = maxf(m.roughness, 0.75)
				m.metallic = minf(m.metallic, 0.1)
				mi.set_surface_override_material(i, m)

	_tune_materials()

	var b := _measure()
	if b.size.y > 0.01:
		var s := height / b.size.y
		root.scale = Vector3.ONE * s
		b = _measure()
		root.position.y -= b.position.y

	_collect_bones()
	_collect_clips()
	if repair_rig:
		fix_absolute_rig(skel)
	clip_count = attach_library()
	return true


## This export writes each bone's translation as its WORLD position and the matching inverse bind
## matrix, but keeps the bones nested in a hierarchy - so every bone is moved twice and the mesh
## explodes into shards. Rebasing each rest to (own origin - parent origin) makes the chain add up to
## the position the bind matrices expect, which is the pose the mesh was skinned in.
static func fix_absolute_rig(skeleton: Skeleton3D) -> bool:
	if skeleton == null:
		return false
	var count := skeleton.get_bone_count()
	if count == 0:
		return false
	var origins := []
	for i in count:
		origins.append(skeleton.get_bone_rest(i).origin)
	var chain := 0.0
	for i in count:
		var par := skeleton.get_bone_parent(i)
		if par >= 0:
			chain += origins[i].distance_to(origins[par])
	var deepest := 0.0
	for o in origins:
		deepest = maxf(deepest, (o as Vector3).length())
	if deepest < 0.001:
		return false
	if chain < deepest * 1.35:
		return false  # already a normal local rig
	for i in count:
		var par := skeleton.get_bone_parent(i)
		var local: Vector3 = origins[i] - (origins[par] if par >= 0 else Vector3.ZERO)
		var rest := skeleton.get_bone_rest(i)
		rest.origin = local
		skeleton.set_bone_rest(i, rest)
	skeleton.reset_bone_poses()
	return true


# ---------------------------------------------------------------- rig

func _collect_bones() -> void:
	for n in _all_nodes(root):
		if n is Skeleton3D and skel == null:
			skel = n as Skeleton3D
	if skel != null:
		for i in skel.get_bone_count():
			var bname := String(skel.get_bone_name(i)).replace("mixamorig_", "").replace("mixamorig:", "")
			for key in KEYS:
				if bname == key and not bone_idx.has(key):
					bone_idx[key] = i
		for key in bone_idx.keys():
			var i: int = bone_idx[key]
			_rest[key] = skel.get_bone_pose_rotation(i)
			_rest_pos[key] = skel.get_bone_pose_position(i)
		return
	for n in _all_nodes(root):
		var nm := String(n.name).replace("mixamorig:", "").replace("mixamorig_", "")
		for key in KEYS:
			if nm.ends_with(key) and not bones.has(key):
				bones[key] = n
	for key in bones.keys():
		_rest[key] = (bones[key] as Node3D).rotation
		_rest_pos[key] = (bones[key] as Node3D).position


func has_bone(key: String) -> bool:
	return bone_idx.has(key) or bones.has(key)


## World transform of a bone, for anything that has to ride the rig (the sword in the hand).
func bone_transform(key: String) -> Transform3D:
	if skel != null and bone_idx.has(key):
		return skel.global_transform * skel.get_bone_global_pose(bone_idx[key])
	if bones.has(key):
		return (bones[key] as Node3D).global_transform
	return global_transform


func bone(key: String) -> Node3D:
	return bones.get(key) as Node3D


func _tune_materials() -> void:
	# the export ships metallic 1 / roughness 1, which flattens every detail of the texture
	for n in _all_nodes(root):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i)
			if src == null:
				continue
			var m := src.duplicate() as StandardMaterial3D
			if m == null:
				continue
			m.metallic = 0.0
			m.metallic_specular = 0.35
			m.roughness = 0.72
			# the export's texture is very dark; lift it so the hero reads against the dusk
			m.albedo_color = m.albedo_color * 1.65
			m.emission_enabled = false
			mi.set_surface_override_material(i, m)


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


## The Mixamo clips retargeted onto this skeleton (tools/make_clips.gd builds the library).
func attach_library(path := "res://assets/anim/clips.res") -> int:
	if not ResourceLoader.exists(path):
		return 0
	var lib := (load(path) as AnimationLibrary).duplicate(true)
	if lib == null:
		return 0
	if _player == null:
		_player = AnimationPlayer.new()
		_player.name = "RaadClips"
		add_child(_player)
	# the library goes on whichever player we ended up with: the GLB has none, but if one ever ships
	# inside the model this must still attach, or every clip name resolves to nothing
	if not _player.has_animation_library("raad"):
		_player.add_animation_library("raad", lib)
	_retarget_tracks(lib)
	for key in lib.get_animation_list():
		_clips[String(key)] = true
	if _player.has_animation("raad/idle"):
		_player.play("raad/idle")
	return lib.get_animation_list().size()


## The clips were built from FBX-converted glTF, whose track paths are `RootNode/mixamorig_Hips`.
## This model's skeleton node is called `Skeleton3D`, so every track missed and the hero stood in
## its bind pose while the animation "played". Rewrite each track to this model's real bone path.
func _retarget_tracks(lib: AnimationLibrary) -> void:
	var sk: Skeleton3D = null
	for n in _all_nodes(root):
		sk = n as Skeleton3D
		if sk != null:
			break
	if sk == null or _player == null:
		return
	var base: Node = _player.get_node_or_null(_player.root_node)
	if base == null:
		base = _player.get_parent()
	if base == null:
		return
	var skel_path := String(base.get_path_to(sk))
	var fixed := 0
	for clip_name in lib.get_animation_list():
		var anim := lib.get_animation(clip_name)
		if anim == null:
			continue
		for i in anim.get_track_count():
			var old := String(anim.track_get_path(i))
			var bone := old.get_slice(":", 1)
			if bone == "":
				bone = old.get_file()
			var want := skel_path + ":" + bone
			if String(anim.track_get_path(i)) != want:
				anim.track_set_path(i, NodePath(want))
				fixed += 1
	if fixed > 0:
		print("[RAAD-GODOT] clips retargeted tracks=%d skeleton=%s" % [fixed, skel_path])


## Measured after the idle clip has been running: a bind-pose measurement leaves the feet sunk
## into the street once the hips settle, which reads as the hero standing in the ground.
func settle_on_ground() -> void:
	if root == null:
		return
	var b := _measure()
	if b.position.y < -0.002:
		root.position.y -= b.position.y


func has_clips() -> bool:
	return not _clips.is_empty()


func play(clip: String, blend := 0.18) -> bool:
	if _player == null or not _clips.has(clip):
		return false
	var want := clip
	if _player.has_animation_library("raad") and _player.has_animation("raad/" + clip):
		want = "raad/" + clip
	_player.play(want, blend)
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


# ---------------------------------------------------------------- animation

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
	var swing := (sin(_phase) * (0.85 if run else 0.45)) if moving else 0.0
	var bob := absf(sin(_phase)) * (0.05 if moving else 0.0)
	var breath := sin(_t * 1.9) * 0.012

	_rot("Hips", Vector3(0.0, sin(_phase) * 0.07 if moving else 0.0, 0.0))
	_bob(bob + breath)
	_rot("Spine", Vector3(0.04 if moving else 0.0, -swing * 0.08, 0.0))
	_rot("Spine1", Vector3(0.0, -swing * 0.10, 0.0))
	_rot("Spine2", Vector3(0.0, -swing * 0.12, 0.0))
	_rot("Neck", Vector3(-0.05, swing * 0.06, 0.0))
	_rot("LeftUpLeg", Vector3(swing, 0.0, 0.0))
	_rot("RightUpLeg", Vector3(-swing, 0.0, 0.0))
	_rot("LeftLeg", Vector3(-maxf(0.0, swing) * 0.7, 0.0, 0.0))
	_rot("RightLeg", Vector3(-maxf(0.0, -swing) * 0.7, 0.0, 0.0))
	_rot("LeftArm", Vector3(-swing * 0.65, 0.0, 0.05))
	_rot("RightArm", Vector3(swing * 0.65, 0.0, -0.05))

	match state:
		"light":
			var k := clampf(state_time / 0.35, 0.0, 1.0)
			var arc := sin(k * PI)
			_rot("Spine2", Vector3(0.0, -0.9 * arc, 0.0))
			_rot("RightArm", Vector3(-1.6 * arc, 0.0, -0.45 * arc))
			_rot("RightForeArm", Vector3(-0.55 * arc, 0.0, 0.0))
			_rot("LeftArm", Vector3(0.4 * arc, 0.0, 0.2 * arc))
		"heavy":
			var k2 := clampf(state_time / 0.4, 0.0, 1.0)
			var arc2 := sin(k2 * PI)
			_rot("Spine2", Vector3(0.12 * arc2, -1.3 * arc2, 0.0))
			_rot("RightArm", Vector3(-2.2 * arc2, 0.0, -0.6 * arc2))
			_rot("RightForeArm", Vector3(-0.75 * arc2, 0.0, 0.0))
			_rot("LeftUpLeg", Vector3(-0.2 * arc2, 0.0, 0.0))
		"dodge":
			_rot("Hips", Vector3(0.25, 0.0, 0.0))
			_rot("Spine1", Vector3(0.2, 0.0, 0.0))
		"hitstun":
			var k3 := clampf(state_time / 0.25, 0.0, 1.0)
			_rot("Spine1", Vector3(-0.35 * (1.0 - k3), 0.0, 0.0))
			_rot("Head", Vector3(-0.22 * (1.0 - k3), 0.0, 0.0))


func _animate_with_clips(speed: float, state: String) -> void:
	var want := "raad/idle"
	if state == "light" or state == "heavy":
		want = "raad/attack"
	elif state == "hitstun":
		want = "raad/hit"
	elif state == "dodge":
		want = "raad/dodge"
	elif state == "dead":
		want = "raad/death"
	elif speed > 6.0:
		want = "raad/sprint"
	elif speed > 2.4:
		want = "raad/run"
	elif speed > 0.25:
		want = "raad/walk"
	if _player == null:
		return
	if _player.current_animation != want:
		_player.play(want, 0.22)
	return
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
	if skel != null and bone_idx.has(key):
		var i: int = bone_idx[key]
		var rest: Quaternion = _rest[key]
		var q := Quaternion.from_euler(rest.get_euler() + delta_rot)
		skel.set_bone_pose_rotation(i, q)
		return
	var node := bones.get(key) as Node3D
	if node == null:
		return
	var rest_e: Vector3 = _rest[key]
	node.rotation = rest_e + delta_rot


func _bob(amount: float) -> void:
	if skel != null and bone_idx.has("Hips"):
		var i: int = bone_idx["Hips"]
		var rest: Vector3 = _rest_pos["Hips"]
		skel.set_bone_pose_position(i, rest + Vector3(0.0, amount, 0.0))
		return
	var hips := bones.get("Hips") as Node3D
	if hips == null:
		return
	var rest_v: Vector3 = _rest_pos["Hips"]
	hips.position = rest_v + Vector3(0.0, amount, 0.0)
