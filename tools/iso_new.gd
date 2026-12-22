extends SceneTree

var frames := 0
var skeleton: Skeleton3D


func _initialize() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.22, 0.24, 0.27)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8, 0.82, 0.85)
	e.ambient_light_energy = 0.6
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, -0.7, 0.0)
	sun.light_energy = 2.0
	world.add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0.55, 0.75, 1.5)
	world.add_child(cam)
	cam.look_at(Vector3(0.0, 0.5, 0.0), Vector3.UP)
	cam.current = true
	var path := "res://assets/characters/knight_fixed.glb"
	var do_fix := true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--model="):
			path = a.substr(8)
		if a == "--nofix":
			do_fix = false
	var packed := load(path) as PackedScene
	var model := packed.instantiate() as Node3D
	world.add_child(model)
	for n in model.find_children("*", "Skeleton3D", true, false):
		skeleton = n as Skeleton3D
		print("[NEW] bones=", skeleton.get_bone_count(), " fix_applied=", (RaadHeroModel.fix_absolute_rig(skeleton) if do_fix else false))
		for b in skeleton.get_bone_count():
			if skeleton.get_bone_name(b).contains("Head"):
				print("[NEW] bone ", skeleton.get_bone_name(b), " rest=", skeleton.get_bone_rest(b).origin)
		var aabb := AABB()
		var first := true
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			var m: Mesh = (mi as MeshInstance3D).mesh
			if m == null:
				continue
			if first:
				aabb = m.get_aabb()
				first = false
			else:
				aabb = aabb.merge(m.get_aabb())
		print("[NEW] mesh_aabb size=", aabb.size, " center=", aabb.get_center())


func _process(_delta: float) -> bool:
	frames += 1
	if frames == 40:
		print("[NEW] rest err=", root.get_texture().get_image().save_png("/downloads/kn_fixed_rest.png"))
		if skeleton != null:
			for b in skeleton.get_bone_count():
				if skeleton.get_bone_name(b).contains("Head"):
					skeleton.set_bone_pose_rotation(b, Quaternion(Vector3.RIGHT, deg_to_rad(25.0)))
	if frames == 80:
		print("[NEW] turn err=", root.get_texture().get_image().save_png("/downloads/kn_fixed_turn.png"))
		return true
	return false
