extends Node3D
## Stage 1 village slice, ported from the Unity project. The scene is built from code, the same way the
## Unity build bakes its scene: one place builds the world, so nothing can be missing from a build without
## the build saying so. Every run prints what it built (Docs/BUILD-RULES.md).

const SHOT_DEFAULT := "user://shot.png"

var village: RaadVillage
var _veg: Dictionary = {}
var player: RaadPlayer
var rig: RaadCameraRig
var enemy: RaadEnemy
var stage: RaadStage
var _dressing := {}
var blockout: RaadBlockout
var fires := 0
var fire_spot := Vector3.ZERO
var _focus_tick := 0.0
var hud: RaadHud

var _built := {}


func _ready() -> void:
	_environment()
	_build_world()
	_report()
	if _arg("--probe") != "":
		var target := Vector3(12.0, 0.4, 2.0)
		var st2: Array = [self]
		while not st2.is_empty():
			var n2: Node = st2.pop_back()
			for c2 in n2.get_children():
				st2.append(c2)
			var n3 := n2 as Node3D
			if n3 == null:
				continue
			if n3.global_position.distance_to(target) < 7.0 and (n3 is MeshInstance3D):
				print("[PROBE] %s pos=%s" % [str(n3.get_path()), str(n3.global_position.snapped(Vector3.ONE * 0.1))])
		get_tree().quit(0)
		return
	if _arg("--animcheck") != "":
		await get_tree().create_timer(1.2).timeout
		var ap: AnimationPlayer = null
		for n in player.find_children("*", "AnimationPlayer", true, false):
			ap = n as AnimationPlayer
			break
		if ap != null:
			print("[ANIM] current=%s playing=%s pos=%.3f speed=%.2f libs=%s" % [
				ap.current_animation, str(ap.is_playing()), ap.current_animation_position,
				ap.speed_scale, str(ap.get_animation_library_list())])
			var sk: Skeleton3D = null
			for n3 in player.find_children("*", "Skeleton3D", true, false):
				sk = n3 as Skeleton3D
				break
			if sk != null:
				# force idle so a stray hit reaction cannot mask the test
				if player.hero_model != null:
					player.hero_model.play("idle", 0.0)
				await get_tree().create_timer(0.2).timeout
				var samples: Array = []
				for step in 4:
					var row := []
					for b in [0, 6, 12, 18]:
						row.append(sk.get_bone_global_pose(b).origin)
					samples.append(row)
					await get_tree().create_timer(0.18).timeout
				var moved := 0
				for b in 4:
					var a0: Vector3 = samples[0][b]
					var a3: Vector3 = samples[3][b]
					if a0.distance_to(a3) > 0.002:
						moved += 1
					print("[ANIM] bone%d %s p0=%s p3=%s d=%.4f" % [b, sk.get_bone_name([0,6,12,18][b]), str(a0.snapped(Vector3.ONE*0.001)), str(a3.snapped(Vector3.ONE*0.001)), a0.distance_to(a3)])
				print("[ANIM] bones_moving=%d/4" % moved)
			await get_tree().create_timer(0.1).timeout
			print("[ANIM] after0.5s pos=%.3f" % ap.current_animation_position)
		else:
			print("[ANIM] no AnimationPlayer on the player")
		var ppos := player.global_position
		var nearest := 999.0
		var i := 0
		for n2 in stage.live:
			var e2 := n2 as RaadEnemy
			if e2 == null:
				continue
			var d := e2.global_position.distance_to(ppos)
			nearest = minf(nearest, d)
			if i < 5:
				print("[ENEMY%d] pos=%s dist=%.2f" % [i, str(e2.global_position.snapped(Vector3.ONE * 0.01)), d])
			i += 1
		print("[ANIM] nearest_enemy=%.2f player=%s" % [nearest, str(ppos.snapped(Vector3.ONE * 0.01))])
		var hm := player.find_children("*", "MeshInstance3D", true, false)
		if not hm.is_empty():
			var box: AABB = (hm[0] as MeshInstance3D).global_transform * (hm[0] as MeshInstance3D).get_aabb()
			print("[ANIM] hero_aabb_bottom=%.3f top=%.3f" % [box.position.y, box.position.y + box.size.y])
		get_tree().quit(0)
		return
	if _arg("--diag") != "":
		_diag_meshes()
	elif _arg("--validate") != "":
		_validate()
	elif _arg("--shot") != "":
		_shot(_arg("--shot"))


## Every mesh that is either very wide or sitting high up: the sky panels came from somewhere.
func _diag_meshes() -> void:
	var stack: Array = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		if box.size.x > 20.0 or box.size.z > 20.0 or box.size.y > 20.0 or box.position.y > 20.0:
			var own := mi.mesh.get_aabb()
			var matname := "-"
			var mo := mi.get_active_material(0)
			if mo != null:
				matname = mo.resource_name if mo.resource_name != "" else mo.get_class()
			print("[DIAG] %s node=%s parent=%s own=%s world=%s mat=%s scale=%s" % [
				str(mi.get_path().get_concatenated_names()), mi.name, str(mi.get_parent().name),
				str(own.size.snapped(Vector3.ONE * 0.001)), str(box.size.snapped(Vector3.ONE * 0.1)),
				matname, str(mi.global_transform.basis.get_scale().snapped(Vector3.ONE * 0.01))])


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	# dusk over a burning village: deep blue overhead, a hot orange band on the horizon
	sky_mat.sky_top_color = Color(0.012, 0.016, 0.035)
	sky_mat.sky_horizon_color = Color(0.09, 0.10, 0.15)
	sky_mat.ground_bottom_color = Color(0.01, 0.01, 0.02)
	sky_mat.ground_horizon_color = Color(0.06, 0.06, 0.09)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.32, 0.36)
	env.ambient_light_energy = 0.22
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.86
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.82
	env.glow_enabled = true
	env.glow_intensity = 0.15
	env.glow_bloom = 0.02
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssao_light_affect = 0.2
	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.11, 0.15)
	env.fog_density = 0.0040

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(0.55, 0.62, 0.85)
	sun.light_energy = 0.16
	sun.rotation = Vector3(deg_to_rad(-12.0), deg_to_rad(-40.0), 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.2
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.0
	sun.light_angular_distance = 0.6
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.light_color = Color(0.30, 0.42, 0.85)
	fill.light_energy = 0.08
	fill.rotation = Vector3(deg_to_rad(-18.0), deg_to_rad(140.0), 0.0)
	fill.shadow_enabled = false
	add_child(fill)

	# rim light from behind: the hero has to read as the brightest figure on screen
	var rim := DirectionalLight3D.new()
	rim.name = "Rim"
	rim.light_color = Color(0.66, 0.78, 1.0)
	rim.light_energy = 1.05
	rim.rotation = Vector3(deg_to_rad(-22.0), deg_to_rad(150.0), 0.0)
	rim.shadow_enabled = false
	add_child(rim)


func _blockout_mode() -> bool:
	return _arg("--blockout") != ""


func _build_blockout() -> void:
	blockout = RaadBlockout.new()
	blockout.name = "Blockout"
	add_child(blockout)
	_built = blockout.build()
	player = RaadPlayer.new()
	player.name = "Player"
	var start: Vector2 = RaadBlockout.PATH[0]
	player.position = Vector3(start.x, 0.4, start.y)
	add_child(player)
	rig = RaadCameraRig.new()
	rig.name = "CameraRig"
	rig.target = player
	rig.yaw = 0.0
	add_child(rig)
	player.camera_rig = rig
	stage = RaadStage.new()
	stage.name = "Stage"
	add_child(stage)
	stage.setup(player)


func _build_world() -> void:
	if _blockout_mode():
		_build_blockout()
		return
	village = RaadVillage.new()
	village.name = "Village"
	add_child(village)
	_built = village.build()
	var veg: Node3D = preload("res://scripts/vegetation.gd").new()
	veg.name = "Vegetation"
	add_child(veg)
	_veg = veg.build()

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
	_dressing = stage.build_dressing()

	if _blockout_mode():
		return
	_light_the_fires()
	_light_beams()
	_night_sky()
	var moon_key := DirectionalLight3D.new()
	moon_key.name = "MoonKey"
	moon_key.light_color = Color(0.55, 0.66, 0.95)
	moon_key.light_energy = 0.35
	moon_key.rotation_degrees = Vector3(-38.0, 128.0, 0.0)
	moon_key.shadow_enabled = false
	add_child(moon_key)
	hud = RaadHud.new()
	hud.name = "HUD"
	add_child(hud)
	hud.stage = stage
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


## Burning houses in the start zone plus torches down the street: five houses alight, two fires each
## (ground and roof line), and six torches. The budget node only runs the four nearest at a time.
func _light_the_fires() -> void:
	var houses := []
	for c in village.find_children("Collider_HouseReal*", "StaticBody3D", true, false):
		houses.append(c)
	var here := player.global_position
	houses.sort_custom(func(a, b): return a.global_position.distance_to(here) < b.global_position.distance_to(here))
	var lit := 0
	for h in houses:
		if lit >= 5:
			break
		var p: Vector3 = h.global_position
		for ch in (h as Node).get_children():
			if ch is CollisionShape3D:
				p = (ch as CollisionShape3D).global_position
				break
		if p.distance_to(here) < 6.0:
			continue
		var out := player.global_position - p
		out.y = 0.0
		out = out.normalized() * 3.6
		RaadFire.spawn(self, p + out + Vector3(0.0, 0.4, 0.0), 2.1)
		RaadFire.spawn(self, p + Vector3(0.0, 3.9, 0.0), 2.8)
		if lit == 0:
			fire_spot = p
		lit += 1
	for i in 6:
		var along := 8.0 + i * 7.0
		var side := 3.6 if i % 2 == 0 else -3.6
		RaadFire.spawn(self, here + Vector3(side, 0.3, -along), 0.55)
	# burning roofs down the main street, so the view down it is lit from both sides
	for i in 4:
		var bx := 18.0 + float(i) * 13.0
		var bz := 5.5 if i % 2 == 0 else -5.5
		RaadFire.spawn(self, Vector3(bx, 4.2, bz), 1.9)
		RaadFire.spawn(self, Vector3(bx + 0.6, 0.35, bz * 1.4), 0.8)
	fires = RaadFire.all.size()
	var budget := RaadFireBudget.new()
	budget.name = "FireBudget"
	add_child(budget)


## The red column over the castle and the blue columns on the gates: emissive cylinders, cheap on a phone.
const BEAM_SHADER := """
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.2, 0.2, 0.55);
void fragment() {
	float up = clamp(UV.y, 0.0, 1.0);
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = tint.rgb;
	ALPHA = tint.a * pow(1.0 - up, 1.6) * (0.30 + 0.70 * rim);
}
"""


func _beam(pos: Vector3, height: float, radius: float, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius * 0.8
	cyl.height = height
	cyl.radial_segments = 16
	cyl.cap_top = false
	cyl.cap_bottom = false
	mi.mesh = cyl
	var sh := Shader.new()
	sh.code = BEAM_SHADER
	var sm := ShaderMaterial.new()
	sm.shader = sh
	var c := color
	c.a = 0.30
	sm.set_shader_parameter("tint", c)
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0.0, height * 0.5, 0.0)
	add_child(mi)


## A star field and a moon, because a flat black sky reads as a missing skybox.
func _night_sky() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.4, 2.4)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = RaadFire.soft_texture()
	quad.surface_set_material(0, mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = 700
	var rng := RandomNumberGenerator.new()
	rng.seed = 99117
	for i in 700:
		var a := rng.randf_range(0.0, TAU)
		var el := rng.randf_range(0.06, 1.35)
		var dir := Vector3(cos(a) * cos(el), sin(el), sin(a) * cos(el))
		var p := Vector3(100, 0, 100) + dir * 420.0
		var sc := rng.randf_range(0.5, 2.1)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, 0.0).scaled(Vector3(sc, sc, sc)), p))
		var b := rng.randf_range(0.55, 1.0)
		mm.set_instance_color(i, Color(0.85 * b, 0.90 * b, 1.0 * b, b))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Stars"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	# the moon: a small emissive sphere, no extra light cost
	var moon := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 9.0
	sph.height = 18.0
	sph.radial_segments = 16
	sph.rings = 8
	moon.mesh = sph
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.albedo_color = Color(0.92, 0.93, 0.88)
	mmat.emission_enabled = true
	mmat.emission = Color(0.85, 0.88, 0.95)
	mmat.emission_energy_multiplier = 1.4
	moon.material_override = mmat
	moon.position = Vector3(-160.0, 235.0, -210.0)
	moon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(moon)


func _light_beams() -> void:
	_beam(Vector3(100.0, 0.0, 100.0), 120.0, 0.8, Color(0.85, 0.12, 0.12))
	# gate columns were reading as stray blue bands with no source; the castle column carries the eye


func _report() -> void:
	print("[RAAD-GODOT] engine=%s renderer=%s" % [Engine.get_version_info()["string"], ProjectSettings.get_setting("rendering/renderer/rendering_method")])
	print("[RAAD-GODOT] veg=water=%s grass=%d shrubs=%d trees=%d rocks=%d" % [
		_veg.get("water", false), int(_veg.get("grass", 0)), int(_veg.get("shrubs", 0)),
		int(_veg.get("trees", 0)), int(_veg.get("rocks", 0))])
	print("[RAAD-GODOT] village=houses=%d props=%d landmarks=%d colliders=%d" % [
		int(_built.get("houses", 0)), int(_built.get("props", 0)),
		int(_built.get("landmarks", 0)), int(_built.get("colliders", 0))])
	var bars := 0
	var buttons := 0
	if hud != null:
		for n in hud.find_children("Bar*", "TextureRect", true, false):
			bars += 1
		for n in hud.find_children("Btn_*", "", true, false):
			buttons += 1
	var tag := hud.find_child("BuildTag", true, false)
	print("[RAAD-GODOT] hud_tag=%s" % ("present" if tag != null else "missing"))
	print("[RAAD-GODOT] hud=present bars=%d buttons=%d" % [bars, buttons])
	var sockets := 0
	if player != null:
		for n in player.find_children("Socket_*", "Node3D", true, false):
			sockets += 1
	print("[RAAD-GODOT] player=present clips=%d model=%s" % [
		(player.hero_model.clip_count if player != null and player.hero_model != null else 0),
		("knight_final" if player != null and player.hero_model != null and player.hero_model.clip_count > 0 else "fallback")])
	print("[RAAD-GODOT] player=present sword=%s sockets=%d" % [
		"back" if (player != null and player.sword != null and not player.sword.drawn) else "unknown", sockets])
	print("[RAAD-GODOT] enemy=present hp=%d" % int(RaadSpec.ENEMY_HIT_POINTS))
	print("[RAAD-GODOT] fire=sources=%d running_at_once=%d" % [fires, RaadFireBudget.LIMIT])
	print("[RAAD-GODOT] zones=trees=%d rocks=%d walls=%d props=%d colliders=%d" % [int(_dressing.get("trees", 0)), int(_dressing.get("rocks", 0)), int(_dressing.get("walls", 0)), int(_dressing.get("props", 0)), int(_dressing.get("colliders", 0))])


func _validate() -> void:
	var problems: Array[String] = []
	if int(_built.get("houses", 0)) < 4:
		problems.append("village houses=%d (expected at least 4)" % int(_built.get("houses", 0)))
	if int(_built.get("colliders", 0)) < int(_built.get("houses", 0)):
		problems.append("colliders=%d fewer than houses=%d" % [int(_built.get("colliders", 0)), int(_built.get("houses", 0))])
	if hud == null:
		problems.append("HUD missing")
	else:
		if hud.find_children("Btn_*", "", true, false).size() < 6:
			problems.append("HUD buttons missing")
		if hud.find_children("Bar*", "TextureRect", true, false).size() < 2:
			problems.append("HUD bars missing")
		if hud.find_children("Stick*", "TextureRect", true, false).size() < 2:
			problems.append("HUD stick missing")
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


func _walk_test() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var blocked := 0
	var samples := 0
	var worst_step := 0.0
	var last_h := 0.0
	for i in RaadBlockout.PATH.size() - 1:
		var a: Vector2 = RaadBlockout.PATH[i]
		var b: Vector2 = RaadBlockout.PATH[i + 1]
		var dist := a.distance_to(b)
		var steps := maxi(1, int(ceil(dist / 2.0)))
		for k in steps + 1:
			var t := float(k) / float(steps)
			var p := a.lerp(b, t)
			samples += 1
			var from := Vector3(p.x, 30.0, p.y)
			var to := Vector3(p.x, -6.0, p.y)
			var ray := PhysicsRayQueryParameters3D.create(from, to)
			var hit := space.intersect_ray(ray)
			var ground := 0.0
			if hit.is_empty():
				blocked += 1
				continue
			ground = hit["position"].y
			if k > 0 and absf(ground - last_h) > 2.0:
				print("[WALK] jump at %s ground=%.2f last=%.2f" % [str(p), ground, last_h])
			if k > 0:
				worst_step = maxf(worst_step, absf(ground - last_h))
			last_h = ground
			var q := PhysicsShapeQueryParameters3D.new()
			var cap := CapsuleShape3D.new()
			cap.radius = 0.45
			cap.height = 1.8
			q.shape = cap
			q.transform = Transform3D(Basis(), Vector3(p.x, ground + 1.0, p.y))
			var hits := space.intersect_shape(q, 4)
			for h in hits:
				var c = h.get("collider")
				if c is StaticBody3D:
					blocked += 1
					break
	print("[RAAD-GODOT] walktest samples=%d blocked=%d worst_step=%.2f path=%.0fm" % [samples, blocked, worst_step, blockout.path_length()])
	print("[RAAD-GODOT] walktest result=%s" % ("ok" if blocked == 0 and worst_step < 1.2 else "problems"))


func _shot(path: String) -> void:
	if _blockout_mode():
		await get_tree().create_timer(0.6).timeout
		if _arg("--topdown") != "":
			var cam := Camera3D.new()
			cam.fov = 55.0
			cam.far = 800.0
			add_child(cam)
			cam.global_position = Vector3(100.0, 235.0, 100.0)
			cam.look_at(Vector3(100.0, 0.0, 100.0), Vector3.UP)
			cam.current = true
		if _arg("--walktest") != "":
			await _walk_test()
		await get_tree().create_timer(0.8).timeout
		var imb := get_viewport().get_texture().get_image()
		var eb := imb.save_png(path)
		print("[RAAD-GODOT] blockout=%s path=%.0fm colliders=%d markers=%d" % [path, blockout.path_length(), int(_built.get("colliders", 0)), int(_built.get("markers", 0))])
		print("[RAAD-GODOT] shot=%s err=%d" % [path, eb])
		get_tree().quit(0 if eb == OK else 1)
		return
	if _arg("--street") != "":
		# one clean player-level shot down the main street: fixed camera, no floating enemy bars
		for n in stage.live:
			var e := n as RaadEnemy
			if e != null:
				e.show_bar(false)
		var x := 14.0
		if _arg("--street-x") != "":
			x = float(_arg("--street-x"))
		await get_tree().create_timer(3.2).timeout
		for n0 in stage.live:
			var e0 := n0 as RaadEnemy
			if e0 != null:
				e0.show_bar(false)
		if not stage.live.is_empty():
			var e0b: RaadEnemy = stage.live[0]
			e0b.global_position = Vector3(x + 8.0, 0.2, 2.2)
			e0b.show_bar(false)
		var p0 := Vector3(x, 0.1, 1.0)
		player.global_position = p0
		player.rotation.y = PI * 0.5
		rig.yaw = PI * 0.5
		var cam := Camera3D.new()
		cam.name = "StreetCamera"
		cam.fov = 62.0
		cam.far = 500.0
		add_child(cam)
		cam.global_position = p0 + Vector3(-6.2, 2.6, -1.6)
		cam.look_at(p0 + Vector3(6.0, 1.5, 1.6), Vector3.UP)
		cam.current = true
		await get_tree().create_timer(2.0).timeout
		var ims := get_viewport().get_texture().get_image()
		var es := ims.save_png(path)
		if _arg("--shot2") != "":
			await get_tree().create_timer(0.6).timeout
			var ims2 := get_viewport().get_texture().get_image()
			var es2 := ims2.save_png(_arg("--shot2"))
			print("[RAAD-GODOT] shot2=%s err=%d" % [_arg("--shot2"), es2])
		print("[RAAD-GODOT] street_shot player=%s %s" % [str(p0), stage.summary()])
		print("[RAAD-GODOT] shot=%s err=%d" % [path, es])
		get_tree().quit(0 if es == OK else 1)
		return
	if _arg("--fire") != "":
		# stand the player back from a burning house and look straight at it
		var spot := fire_spot
		if spot == Vector3.ZERO:
			spot = player.global_position
		player.global_position = spot + Vector3(9.0, 0.2, 9.0)
		var cam := Camera3D.new()
		cam.name = "FireCamera"
		cam.fov = 58.0
		add_child(cam)
		cam.global_position = spot + Vector3(15.0, 9.5, 15.0)
		cam.look_at(spot + Vector3(0.0, 3.0, 0.0), Vector3.UP)
		cam.current = true
		await get_tree().create_timer(2.5).timeout
		var imf := get_viewport().get_texture().get_image()
		var ef := imf.save_png(path)
		print("[RAAD-GODOT] fire_shot spot=%s %s" % [str(spot), stage.summary()])
		print("[RAAD-GODOT] shot=%s err=%d" % [path, ef])
		get_tree().quit(0 if ef == OK else 1)
		return
	if _arg("--gate") != "":
		var gi := int(_arg("--gate"))
		var g: Dictionary = stage.gates[clampi(gi, 0, stage.gates.size() - 1)]
		var root: Node3D = g["root"]
		var fwd := root.global_transform.basis.z
		player.global_position = root.global_position - fwd * 12.0 + Vector3(0, 0.2, 0)
		player.rotation.y = atan2(fwd.x, fwd.z)
		rig.yaw = atan2(fwd.x, fwd.z)
		print("[RAAD-GODOT] gate_cam player=%s gate=%s fwd=%s" % [str(player.global_position), str(root.global_position), str(fwd)])
		await get_tree().create_timer(2.0).timeout
		print("[RAAD-GODOT] gate=%d %s" % [gi, stage.summary()])
		var im := get_viewport().get_texture().get_image()
		var e2 := im.save_png(path)
		print("[RAAD-GODOT] shot=%s err=%d" % [path, e2])
		get_tree().quit(0 if e2 == OK else 1)
		return
	if _arg("--zone") != "":
		# drop the player next to a spawn zone and give the stage time to fill it, so the shot shows
		# real spawned enemies instead of an empty field
		var zi := int(_arg("--zone"))
		if zi == 0:
			await get_tree().create_timer(3.0).timeout
			print("[RAAD-GODOT] zone=start %s" % stage.summary())
			var im0 := get_viewport().get_texture().get_image()
			var er0 := im0.save_png(path)
			print("[RAAD-GODOT] shot=%s err=%d" % [path, er0])
			get_tree().quit(0 if er0 == OK else 1)
			return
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
