class_name RaadZones
extends Node3D
## Dresses the five far zones of stage 1 so the 200 x 200 m map is a place, not an empty field.
## Everything here is our own geometry painted with the Poly Haven CC0 sets (RaadBuildings.pbr):
## trees, boulders, broken walls, a corridor of cliff walls, and the fort gate in front of the boss.
## Every solid piece gets a static box collider, per Docs/BUILD-RULES.md.

var trees := 0
var rocks := 0
var walls := 0
var props := 0
var colliders := 0

var _m_stone: StandardMaterial3D
var _m_stone2: StandardMaterial3D
var _m_wood: StandardMaterial3D
var _m_bark: StandardMaterial3D
var _m_leaf: StandardMaterial3D
var _m_cloth: StandardMaterial3D
var _rng := RandomNumberGenerator.new()


func build() -> Dictionary:
	_rng.seed = 20260321
	_m_stone = RaadBuildings.pbr("old_stone_wall", Vector2(1.5, 1.5))
	_m_stone2 = RaadBuildings.pbr("beige_wall_001", Vector2(1.2, 1.2))
	_m_wood = RaadBuildings.pbr("wood_planks_dirt", Vector2(2.0, 2.0))
	_m_bark = RaadBuildings.pbr("wood_planks_dirt", Vector2(0.6, 2.0))
	_m_leaf = _plain(Color(0.17, 0.26, 0.13), 0.9)
	_m_cloth = _plain(Color(0.45, 0.11, 0.10), 0.85)
	_field(Vector3(96, 0, 18), 34.0, 16, 8, 2)
	_forest(Vector3(96, 0, -46), 40.0, 46, 22, 3)
	_corridor(Vector3(-16, 0, -46), 34.0)
	_ruined_fort(Vector3(-16, 0, 88), 36.0)
	_gate(Vector3(40, 0, 106))
	return {"trees": trees, "rocks": rocks, "walls": walls, "props": props, "colliders": colliders}


func _plain(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


# ------------------------------------------------------------------ pieces

func _tree(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = _rng.randf() * TAU
	add_child(root)
	var h := _rng.randf_range(4.2, 7.4)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16
	trunk.bottom_radius = 0.30
	trunk.height = h
	var tm := MeshInstance3D.new()
	tm.mesh = trunk
	tm.material_override = _m_bark
	tm.position = Vector3(0, h * 0.5, 0)
	root.add_child(tm)
	# bare limbs rather than a green ball: the dead trees of the ruins, built from cylinders
	for i in _rng.randi_range(3, 5):
		var limb := CylinderMesh.new()
		limb.top_radius = 0.04
		limb.bottom_radius = 0.13
		limb.height = _rng.randf_range(1.6, 3.0)
		var lm := MeshInstance3D.new()
		lm.mesh = limb
		lm.material_override = _m_bark
		var a := _rng.randf() * TAU
		var tilt := _rng.randf_range(0.5, 1.1)
		lm.position = Vector3(cos(a) * 0.4, h * _rng.randf_range(0.55, 0.92), sin(a) * 0.4)
		lm.rotation = Vector3(sin(a) * tilt, 0.0, cos(a) * tilt)
		root.add_child(lm)
	_collider(root, Vector3(0, h * 0.5, 0), Vector3(0.6, h, 0.6))
	trees += 1


func _rock(pos: Vector3) -> void:
	var s := _rng.randf_range(0.7, 2.3)
	var sphere := SphereMesh.new()
	sphere.radius = s
	sphere.height = s * 1.5
	var mi := MeshInstance3D.new()
	mi.mesh = sphere
	mi.material_override = _m_stone
	mi.position = pos + Vector3(0, s * 0.55, 0)
	mi.rotation = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))
	mi.scale = Vector3(_rng.randf_range(0.9, 1.5), _rng.randf_range(0.6, 1.0), _rng.randf_range(0.9, 1.5))
	add_child(mi)
	_collider(mi, Vector3.ZERO, Vector3(s * 1.6, s * 1.2, s * 1.6))
	rocks += 1


## A wall of stone that has already fallen apart: 3-5 chunks with gaps and uneven tops.
func _ruin_wall(pos: Vector3, yaw: float, length: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	var x := -length * 0.5
	while x < length * 0.5:
		var w := _rng.randf_range(1.1, 2.4)
		var h := _rng.randf_range(0.6, 2.6)
		RaadBuildings.box(root, Vector3(w, h, 0.55), Vector3(x + w * 0.5, h * 0.5, 0), _m_stone, 0.0)
		_collider(root, Vector3(x + w * 0.5, h * 0.5, 0), Vector3(w, h, 0.55))
		x += w + _rng.randf_range(0.2, 1.1)
	walls += 1


func _brazier(pos: Vector3) -> void:
	var post := CylinderMesh.new()
	post.top_radius = 0.09
	post.bottom_radius = 0.14
	post.height = 1.1
	var pm := MeshInstance3D.new()
	pm.mesh = post
	pm.material_override = _m_wood
	pm.position = pos + Vector3(0, 0.55, 0)
	add_child(pm)
	var bowl := CylinderMesh.new()
	bowl.top_radius = 0.42
	bowl.bottom_radius = 0.26
	bowl.height = 0.3
	var bm := MeshInstance3D.new()
	bm.mesh = bowl
	bm.material_override = _m_stone
	bm.position = pos + Vector3(0, 1.18, 0)
	add_child(bm)
	var flame := SphereMesh.new()
	flame.radius = 0.26
	flame.height = 0.6
	var fm := MeshInstance3D.new()
	fm.mesh = flame
	var fire := StandardMaterial3D.new()
	fire.albedo_color = Color(1.0, 0.62, 0.18)
	fire.emission_enabled = true
	fire.emission = Color(1.0, 0.55, 0.15)
	fire.emission_energy_multiplier = 3.0
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.material_override = fire
	fm.position = pos + Vector3(0, 1.45, 0)
	add_child(fm)
	var light := OmniLight3D.new()
	light.position = pos + Vector3(0, 1.6, 0)
	light.light_color = Color(1.0, 0.68, 0.36)
	light.light_energy = 2.2
	light.omni_range = 9.0
	add_child(light)
	_collider(pm, Vector3(0, 0.55, 0), Vector3(0.3, 1.1, 0.3))
	props += 1


func _fence(pos: Vector3, yaw: float, length: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	var x := 0.0
	while x < length:
		var post := CylinderMesh.new()
		post.top_radius = 0.08
		post.bottom_radius = 0.10
		post.height = 1.25
		var pm := MeshInstance3D.new()
		pm.mesh = post
		pm.material_override = _m_wood
		pm.position = Vector3(x, 0.62, 0)
		root.add_child(pm)
		x += 1.6
	for row in 2:
		RaadBuildings.box(root, Vector3(length, 0.10, 0.06), Vector3(length * 0.5, 0.55 + row * 0.42, 0), _m_wood, 0.0)
	_collider(root, Vector3(length * 0.5, 0.62, 0), Vector3(length, 1.25, 0.2))
	props += 1


func _haystack(pos: Vector3) -> void:
	var m := CylinderMesh.new()
	m.top_radius = 0.2
	m.bottom_radius = 1.0
	m.height = 1.6
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = RaadBuildings.pbr("reed_roof_03", Vector2(1.5, 1.5))
	mi.position = pos + Vector3(0, 0.8, 0)
	add_child(mi)
	_collider(mi, Vector3.ZERO, Vector3(1.8, 1.6, 1.8))
	props += 1


func _banner(pos: Vector3, yaw: float, height: float) -> void:
	var pole := CylinderMesh.new()
	pole.top_radius = 0.07
	pole.bottom_radius = 0.09
	pole.height = height
	var pm := MeshInstance3D.new()
	pm.mesh = pole
	pm.material_override = _m_wood
	pm.position = pos + Vector3(0, height * 0.5, 0)
	add_child(pm)
	RaadBuildings.box(self, Vector3(0.9, 1.9, 0.04), pos + Vector3(0.45, height - 1.2, 0), _m_cloth, yaw)
	props += 1


func _collider(parent: Node3D, centre: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = centre
	body.add_child(cs)
	parent.add_child(body)
	colliders += 1


# ------------------------------------------------------------------ zones

func _field(centre: Vector3, radius: float, trees_n: int, rocks_n: int, ruins_n: int) -> void:
	for i in trees_n:
		_tree(_spot_clear(centre, radius, 11.0))
	for i in rocks_n:
		_rock(_spot(centre, radius))
	for i in ruins_n:
		_ruin_wall(_spot(centre, radius * 0.7), _rng.randf() * TAU, _rng.randf_range(4.0, 8.0))
	for i in 3:
		_fence(_spot(centre, radius * 0.6), _rng.randf() * TAU, _rng.randf_range(6.0, 12.0))
	for i in 4:
		_haystack(_spot(centre, radius * 0.5))
	for i in 2:
		_brazier(_spot(centre, radius * 0.4))


func _forest(centre: Vector3, radius: float, trees_n: int, rocks_n: int, ruins_n: int) -> void:
	for i in trees_n:
		_tree(_spot_clear(centre, radius, 11.0))
	for i in rocks_n:
		_rock(_spot(centre, radius))
	for i in ruins_n:
		_ruin_wall(_spot(centre, radius * 0.8), _rng.randf() * TAU, _rng.randf_range(6.0, 11.0))
	for i in 2:
		_brazier(_spot(centre, radius * 0.5))


## A run of cliff-like stone walls on both sides, so the player fights down a corridor, not a field.
func _corridor(centre: Vector3, length: float) -> void:
	var half := length * 0.5
	for side in 2:
		var z_off := -2.6 if side == 0 else 2.6
		var x := -half
		while x < half:
			var w := _rng.randf_range(2.0, 3.4)
			var h := _rng.randf_range(2.4, 4.6)
			var pos := centre + Vector3(x + w * 0.5, h * 0.5, z_off + (0.0 if side == 0 else 0.0))
			RaadBuildings.box(self, Vector3(w, h, 1.4), pos, _m_stone, 0.0)
			_collider(self, pos, Vector3(w, h, 1.4))
			walls += 1
			x += w + _rng.randf_range(0.0, 0.5)
	for i in 10:
		_rock(_spot(centre, length * 0.5) + Vector3(0, 0, _rng.randf_range(-6.0, 6.0)))
	for i in 3:
		_brazier(centre + Vector3(-half + 4.0 + i * (length * 0.35), 0, 2.2))


func _ruined_fort(centre: Vector3, radius: float) -> void:
	for i in 5:
		_ruin_wall(centre + Vector3(_rng.randf_range(-radius, radius), 0, _rng.randf_range(-radius * 0.5, radius * 0.5)), _rng.randf() * TAU, _rng.randf_range(7.0, 14.0))
	for i in 6:
		_brazier(centre + Vector3(-radius + 6.0 + i * (radius * 0.3), 0, _rng.randf_range(-6.0, 6.0)))
	for i in 4:
		_banner(centre + Vector3(_rng.randf_range(-radius, radius), 0, _rng.randf_range(-radius * 0.4, radius * 0.4)), _rng.randf() * TAU, 4.2)
	for i in 8:
		_rock(_spot(centre, radius))


## The boss gate: two towers, a lintel over the road and banners either side.
func _gate(centre: Vector3) -> void:
	for side in 2:
		var x := -5.5 if side == 0 else 5.5
		var tower_h := 9.0
		RaadBuildings.box(self, Vector3(4.0, tower_h, 4.0), centre + Vector3(x, tower_h * 0.5, 0), _m_stone2, 0.0)
		_collider(self, centre + Vector3(x, tower_h * 0.5, 0), Vector3(4.0, tower_h, 4.0))
		RaadBuildings.box(self, Vector3(4.6, 0.5, 4.6), centre + Vector3(x, tower_h + 0.25, 0), _m_stone, 0.0)
		for i in 3:
			var merlon := 0.9
			RaadBuildings.box(self, Vector3(merlon, 0.9, 4.6), centre + Vector3(x - 1.4 + i * 1.4, tower_h + 0.95, 0), _m_stone2, 0.0)
		walls += 1
	RaadBuildings.box(self, Vector3(11.0, 1.4, 2.4), centre + Vector3(0, 7.4, 0), _m_stone2, 0.0)
	_collider(self, centre + Vector3(0, 7.4, 0), Vector3(11.0, 1.4, 2.4))
	_banner(centre + Vector3(-3.2, 0, 2.2), 0.0, 6.0)
	_banner(centre + Vector3(3.2, 0, 2.2), PI, 6.0)
	for i in 4:
		_brazier(centre + Vector3(-6.0 + i * 4.0, 0, 3.4))


func _spot(centre: Vector3, radius: float) -> Vector3:
	var a := _rng.randf() * TAU
	var r := sqrt(_rng.randf()) * radius
	return centre + Vector3(cos(a) * r, 0.0, sin(a) * r)


func _spot_clear(centre: Vector3, radius: float, clear: float) -> Vector3:
	for _i in 20:
		var p := _spot(centre, radius)
		if Vector2(p.x - centre.x, p.z - centre.z).length() >= clear:
			return p
	return centre + Vector3(clear, 0.0, 0.0)
