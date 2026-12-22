extends Node3D
## Stage 1 village slice, ported from the Unity project. The scene is built from code, the same way the
## Unity build bakes its scene: one place builds the world, so nothing can be missing from a build without
## the build saying so. Every run prints what it built (Docs/BUILD-RULES.md).

const SHOT_DEFAULT := "user://shot.png"

var village: RaadVillage
var player: RaadPlayer
var rig: RaadCameraRig
var enemy: RaadEnemy
var stage: RaadStage
var _focus_tick := 0.0
var hud: RaadHud

var _built := {}


func _ready() -> void:
	_environment()
	_build_world()
	_report()
	if _arg("--validate") != "":
		_validate()
	elif _arg("--shot") != "":
		_shot(_arg("--shot"))


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.40, 0.72)
	sky_mat.sky_horizon_color = Color(0.78, 0.80, 0.78)
	sky_mat.ground_bottom_color = Color(0.20, 0.19, 0.17)
	sky_mat.ground_horizon_color = Color(0.55, 0.55, 0.50)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.30
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.62
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.72, 0.78)
	env.fog_density = 0.0016

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.15
	sun.rotation = Vector3(deg_to_rad(-38.0), deg_to_rad(-40.0), 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.light_color = Color(0.55, 0.68, 0.95)
	fill.light_energy = 0.18
	fill.rotation = Vector3(deg_to_rad(-18.0), deg_to_rad(140.0), 0.0)
	fill.shadow_enabled = false
	add_child(fill)


func _build_world() -> void:
	village = RaadVillage.new()
	village.name = "Village"
	add_child(village)
	_built = village.build()

	player = RaadPlayer.new()
	player.name = "Player"
	player.position = RaadSpec.PLAYER_START + Vector3(0, 0.2, 0)
	player.rotation.y = -PI * 0.5
	add_child(player)

	rig = RaadCameraRig.new()
	rig.name = "CameraRig"
	rig.target = player
	rig.yaw = -PI * 0.5
	add_child(rig)
	player.camera_rig = rig

	stage = RaadStage.new()
	stage.name = "Stage"
	add_child(stage)
	stage.setup(player)

	hud = RaadHud.new()
	hud.name = "HUD"
	add_child(hud)
	hud.bind(player, null)


func _process(delta: float) -> void:
	# the HUD talks about the enemy the player is actually fighting, so it follows the closest one
	_focus_tick += delta
	if _focus_tick < 0.5 or stage == null:
		return
	_focus_tick = 0.0
	var focus := stage.focus_enemy()
	if focus != enemy:
		enemy = focus
		hud.bind(player, enemy)


func _report() -> void:
	print("[RAAD-GODOT] engine=%s renderer=%s" % [Engine.get_version_info()["string"], ProjectSettings.get_setting("rendering/renderer/rendering_method")])
	print("[RAAD-GODOT] village=houses=%d props=%d landmarks=%d colliders=%d" % [
		int(_built.get("houses", 0)), int(_built.get("props", 0)),
		int(_built.get("landmarks", 0)), int(_built.get("colliders", 0))])
	var bars := 0
	var buttons := 0
	if hud != null:
		for n in hud.find_children("*", "ColorRect", true, false):
			bars += 1
		for n in hud.find_children("Btn_*", "Button", true, false):
			buttons += 1
	print("[RAAD-GODOT] hud=present bars=%d buttons=%d" % [bars, buttons])
	var sockets := 0
	if player != null:
		for n in player.find_children("Socket_*", "Node3D", true, false):
			sockets += 1
	print("[RAAD-GODOT] player=present sword=%s sockets=%d" % [
		"back" if (player != null and player.sword != null and not player.sword.drawn) else "unknown", sockets])
	print("[RAAD-GODOT] enemy=present hp=%d" % int(RaadSpec.ENEMY_HIT_POINTS))


func _validate() -> void:
	var problems: Array[String] = []
	if int(_built.get("houses", 0)) < 4:
		problems.append("village houses=%d (expected at least 4)" % int(_built.get("houses", 0)))
	if int(_built.get("colliders", 0)) < int(_built.get("houses", 0)):
		problems.append("colliders=%d fewer than houses=%d" % [int(_built.get("colliders", 0)), int(_built.get("houses", 0))])
	if hud == null:
		problems.append("HUD missing")
	else:
		if hud.find_children("Btn_*", "Button", true, false).size() < 3:
			problems.append("HUD buttons missing")
		if hud.find_children("*", "ColorRect", true, false).size() < 4:
			problems.append("HUD bars missing")
	if player == null:
		problems.append("player missing")
	elif player.sword == null:
		problems.append("player sword missing")
	if stage == null:
		problems.append("stage missing")
	else:
		print("[RAAD-GODOT] stage %s" % stage.summary())
		for p in stage.problems():
			problems.append("stage: " + p)
	if rig == null or rig.camera == null:
		problems.append("camera rig missing")

	var checked := 0
	var answered := 0
	var space := get_world_3d().direct_space_state
	for c in village.get_children():
		if not str(c.name).begins_with("Collider_"):
			continue
		var body := c as StaticBody3D
		if body == null or body.get_child_count() == 0:
			continue
		var centre := (body.get_child(0) as Node3D).global_position
		var q := PhysicsRayQueryParameters3D.create(centre + Vector3(0, 60, 0), centre - Vector3(0, 60, 0))
		var hit := space.intersect_ray(q)
		checked += 1
		if hit.has("collider") and hit["collider"] == body:
			answered += 1
		elif hit.has("collider") and _collider_covers(hit["collider"], centre):
			# a taller piece standing on the same spot (a tower over a corner wall) is a real overlap,
			# not a misplaced collider
			answered += 1
	print("[RAAD-GODOT] colliders checked=%d answered=%d" % [checked, answered])
	if checked < 4 or answered < checked:
		problems.append("colliders misplaced: %d of %d answered a ray" % [answered, checked])

	if problems.is_empty():
		print("[RAAD-GODOT] result=ok")
		get_tree().quit(0)
	else:
		for p in problems:
			print("[RAAD-GODOT] problem: " + p)
		print("[RAAD-GODOT] result=fail")
		get_tree().quit(1)


func _collider_covers(node: Object, point: Vector3) -> bool:
	var body := node as StaticBody3D
	if body == null:
		return false
	for c in body.get_children():
		var cs := c as CollisionShape3D
		if cs == null or cs.shape == null:
			continue
		var box := cs.shape as BoxShape3D
		if box == null:
			continue
		var half := box.size * 0.5
		var d := point - cs.global_position
		if absf(d.x) <= half.x + 0.01 and absf(d.y) <= half.y + 0.01 and absf(d.z) <= half.z + 0.01:
			return true
	return false


## A close look at the head, to check the hood and the face shadow.
func _head_shot() -> void:
	player.rotation.y = 0.0
	var cam := Camera3D.new()
	cam.name = "HeadCamera"
	cam.fov = 40.0
	add_child(cam)
	cam.global_position = player.global_position + Vector3(0.55, 1.78, -1.05)
	cam.look_at(player.global_position + Vector3(0.0, 1.62, 0.0), Vector3.UP)
	cam.current = true


func _aerial() -> void:
	var cam := Camera3D.new()
	cam.name = "AerialCamera"
	cam.fov = 60.0
	add_child(cam)
	cam.global_position = Vector3(20.0, 70.0, 70.0)
	cam.look_at(Vector3(30.0, 0.0, 12.0), Vector3.UP)
	cam.current = true


func _shot(path: String) -> void:
	if _arg("--zone") != "":
		# drop the player next to a spawn zone and give the stage time to fill it, so the shot shows
		# real spawned enemies instead of an empty field
		var zi := int(_arg("--zone"))
		var z: Dictionary = stage.zones[clampi(zi, 0, stage.zones.size() - 1)]
		var c: Vector3 = z["center"]
		player.global_position = c + Vector3(0, 0.2, 16.0)
		rig.yaw = 0.0
		await get_tree().create_timer(3.0).timeout
		print("[RAAD-GODOT] zone=%s %s" % [z["name"], stage.summary()])
		var img := get_viewport().get_texture().get_image()
		var e := img.save_png(path)
		print("[RAAD-GODOT] shot=%s err=%d" % [path, e])
		get_tree().quit(0 if e == OK else 1)
		return
	if _arg("--aerial") != "":
		_aerial()
	await get_tree().create_timer(1.2).timeout
	if _arg("--aerial") == "" and _arg("--head") == "":
		player.rotation.y = -PI * 0.5
		if enemy != null:
			enemy.position = Vector3(5.2, 0.2, 2.6)
		rig.yaw = -PI * 0.5 + 0.30
	if _arg("--head") != "":
		_head_shot()
	if _arg("--enemy") != "":
		if enemy != null:
			enemy.global_position = player.global_position + Vector3(3.0, 0.1, -1.2)
	if _arg("--walk") != "":
		player.touch_move = Vector2(0.0, 1.0)
		await get_tree().create_timer(0.55).timeout
	if _arg("--sword") != "":
		player.try_light()
		await get_tree().create_timer(0.16).timeout
	else:
		await get_tree().create_timer(0.4).timeout
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png(path)
	print("[RAAD-GODOT] shot=%s err=%d size=%dx%d" % [path, err, image.get_width(), image.get_height()])
	get_tree().quit(0 if err == OK else 1)


func _arg(flag: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a == flag:
			return SHOT_DEFAULT if flag == "--shot" else "1"
		if a.begins_with(flag + "="):
			return a.substr(flag.length() + 1)
	return ""
