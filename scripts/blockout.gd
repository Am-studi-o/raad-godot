class_name RaadBlockout
extends Node3D
## Grey-box blockout of stage 1, version (A) - the fan: the boss arena in the centre, five sectors
## around it, five rock barriers with one gate each. Built only from the spec in
## raad_layout_spec.md (X east, Z north, origin at the south-west corner, 200 x 200 m).
## Nothing here is art: plain grey boxes, coloured sector floors, red enemy markers. It exists to
## test the path, the heights and the crossings before a single texture goes on.

const SIZE := 200.0
const CENTRE := Vector2(100.0, 100.0)
const ARENA_R := 22.0
const ARENA_WALL := 10.0
const PLATEAU := 6.0
const GATE_R := 55.0
const BARRIER_H := 9.0

# sector: name, from angle, to angle (degrees from north, clockwise), colour
const SECTORS := [
	{"name": "village", "a0": 144.0, "a1": 216.0, "color": Color(0.62, 0.58, 0.52)},
	{"name": "ruins", "a0": 216.0, "a1": 288.0, "color": Color(0.45, 0.47, 0.52)},
	{"name": "forest", "a0": 288.0, "a1": 360.0, "color": Color(0.32, 0.44, 0.32)},
	{"name": "corridors", "a0": 0.0, "a1": 72.0, "color": Color(0.52, 0.45, 0.38)},
	{"name": "fort", "a0": 72.0, "a1": 144.0, "color": Color(0.44, 0.34, 0.36)},
]

# the barriers: angle, and whether there is a gate at r = 55 on it
const BARRIERS := [
	{"angle": 216.0, "gate": true, "name": "G1"},
	{"angle": 288.0, "gate": true, "name": "G2"},
	{"angle": 0.0, "gate": true, "name": "G3"},
	{"angle": 72.0, "gate": true, "name": "G4"},
	{"angle": 144.0, "gate": false, "name": "blocked"},
]

const PATH := [
	Vector2(100, 8), Vector2(100, 30), Vector2(88, 45), Vector2(70, 52), Vector2(67.7, 55.5),
	Vector2(52, 66), Vector2(38, 82), Vector2(28, 98), Vector2(38, 110), Vector2(47.7, 117),
	Vector2(52, 132), Vector2(48, 152), Vector2(62, 170), Vector2(84, 176), Vector2(98, 162),
	Vector2(100, 155), Vector2(106, 142), Vector2(120, 152), Vector2(140, 160), Vector2(158, 152),
	Vector2(168, 134), Vector2(152.3, 117), Vector2(168, 112), Vector2(178, 96), Vector2(172, 78),
	Vector2(158, 66), Vector2(140, 80), Vector2(128, 92), Vector2(122, 100), Vector2(112, 100),
]

# enemy groups: angle (deg), radius, count
const GROUPS := [
	{"zone": "village", "angle": 185.0, "r": 84.0, "n": 2},
	{"zone": "village", "angle": 200.0, "r": 60.0, "n": 2},
	{"zone": "village", "angle": 150.0, "r": 44.0, "n": 1},
	{"zone": "ruins", "angle": 250.0, "r": 80.0, "n": 4},
	{"zone": "ruins", "angle": 232.0, "r": 62.0, "n": 3},
	{"zone": "ruins", "angle": 268.0, "r": 46.0, "n": 2},
	{"zone": "ruins", "angle": 283.0, "r": 86.0, "n": 3},
	{"zone": "forest", "angle": 310.0, "r": 80.0, "n": 4},
	{"zone": "forest", "angle": 330.0, "r": 60.0, "n": 4},
	{"zone": "forest", "angle": 350.0, "r": 42.0, "n": 3},
	{"zone": "forest", "angle": 300.0, "r": 55.0, "n": 2},
	{"zone": "forest", "angle": 340.0, "r": 92.0, "n": 2},
	{"zone": "corridors", "angle": 25.0, "r": 72.0, "n": 3},
	{"zone": "corridors", "angle": 45.0, "r": 62.0, "n": 3},
	{"zone": "corridors", "angle": 60.0, "r": 40.0, "n": 2},
	{"zone": "corridors", "angle": 35.0, "r": 92.0, "n": 2},
	{"zone": "corridors", "angle": 55.0, "r": 88.0, "n": 2},
	{"zone": "fort", "angle": 95.0, "r": 80.0, "n": 4},
	{"zone": "fort", "angle": 115.0, "r": 60.0, "n": 4},
	{"zone": "fort", "angle": 130.0, "r": 42.0, "n": 3},
	{"zone": "fort", "angle": 85.0, "r": 58.0, "n": 2},
	{"zone": "fort", "angle": 110.0, "r": 92.0, "n": 3},
	{"zone": "boss_gate", "angle": 270.0, "r": 13.0, "n": 3},
	{"zone": "boss_gate", "angle": 90.0, "r": 13.0, "n": 3},
	{"zone": "boss_gate", "angle": 0.0, "r": 15.0, "n": 3},
	{"zone": "boss_gate", "angle": 0.0, "r": 5.0, "n": 1},
]

var colliders := 0
var markers := 0
var _grey: StandardMaterial3D
var _dark: StandardMaterial3D
var _red: StandardMaterial3D


static func polar(angle_deg: float, r: float) -> Vector2:
	var a := deg_to_rad(angle_deg)
	return Vector2(CENTRE.x + r * sin(a), CENTRE.y + r * cos(a))


func build() -> Dictionary:
	_grey = _mat(Color(0.55, 0.55, 0.55))
	_dark = _mat(Color(0.30, 0.30, 0.32))
	_red = _mat(Color(0.65, 0.15, 0.12))
	_ground()
	_sector_floors()
	_plateau()
	_arena_wall()
	_barriers()
	_gates()
	_path_markers()
	_enemy_markers()
	return {"colliders": colliders, "markers": markers, "sectors": SECTORS.size(), "barriers": BARRIERS.size()}


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	m.metallic = 0.0
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, yaw := 0.0, solid := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = yaw
	add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		body.position = pos
		body.rotation.y = yaw
		add_child(body)
		colliders += 1
	return mi


func _ground() -> void:
	_box(Vector3(SIZE, 0.4, SIZE), Vector3(CENTRE.x, -0.2, CENTRE.y), _grey)


func _sector_floors() -> void:
	# a flat coloured fan per sector, r = arena edge to the map edge, 6 degrees per step
	for s in SECTORS:
		var verts := PackedVector3Array()
		var a0: float = s["a0"]
		var a1: float = s["a1"]
		var steps := 16
		for i in steps:
			var t0 := a0 + (a1 - a0) * float(i) / float(steps)
			var t1 := a0 + (a1 - a0) * float(i + 1) / float(steps)
			var p0 := polar(t0, ARENA_R)
			var p1 := polar(t1, ARENA_R)
			var q0 := polar(t0, 100.0)
			var q1 := polar(t1, 100.0)
			verts.append(Vector3(p0.x, 0.06, p0.y))
			verts.append(Vector3(q0.x, 0.06, q0.y))
			verts.append(Vector3(q1.x, 0.06, q1.y))
			verts.append(Vector3(p0.x, 0.06, p0.y))
			verts.append(Vector3(q1.x, 0.06, q1.y))
			verts.append(Vector3(p1.x, 0.06, p1.y))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var m := _mat(s["color"])
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		add_child(mi)


func _plateau() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = ARENA_R + 4.0
	cyl.bottom_radius = ARENA_R + 20.0
	cyl.height = PLATEAU
	cyl.radial_segments = 32
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.material_override = _dark
	mi.position = Vector3(CENTRE.x, PLATEAU * 0.5, CENTRE.y)
	add_child(mi)
	# the slope itself is the collider, so the plateau can be walked up from any side
	mi.create_trimesh_collision()
	colliders += 1
	# ramps up the plateau where the path crosses it: south for the start, east for the G5 approach
	


func _arena_wall() -> void:
	# 24 segments around r = 22, standing on the plateau
	var seg := 24
	for i in seg:
		var t := 360.0 * float(i) / float(seg)
		# G5: the player's path enters the arena from the east, so that segment is the gate opening
		if absf(angle_diff(t, 90.0)) < 14.0:
			continue
		var p := polar(t, ARENA_R)
		var yaw := deg_to_rad(t)
		var w := 2.0 * PI * ARENA_R / float(seg) + 0.4
		_box(Vector3(w, ARENA_WALL, 1.6), Vector3(p.x, PLATEAU + ARENA_WALL * 0.5, p.y), _dark, yaw)


static func angle_diff(a: float, b: float) -> float:
	var d := fmod(a - b + 540.0, 360.0) - 180.0
	return d


func _barriers() -> void:
	for b in BARRIERS:
		var angle: float = b["angle"]
		var d := Vector2(sin(deg_to_rad(angle)), cos(deg_to_rad(angle)))
		var yaw := atan2(-d.y, d.x)
		var inner := ARENA_R + 6.0
		var outer := 100.0
		if bool(b["gate"]):
			_wall_run(angle, yaw, inner, GATE_R - 6.0)
			_wall_run(angle, yaw, GATE_R + 6.0, outer)
		else:
			_wall_run(angle, yaw, inner, outer)


func _wall_run(angle: float, yaw: float, r0: float, r1: float) -> void:
	if r1 - r0 < 1.0:
		return
	var mid_r := (r0 + r1) * 0.5
	var p := polar(angle, mid_r)
	_box(Vector3(r1 - r0, BARRIER_H, 3.0), Vector3(p.x, BARRIER_H * 0.5, p.y), _dark, yaw)


func _gates() -> void:
	for b in BARRIERS:
		if not bool(b["gate"]):
			continue
		var angle: float = b["angle"]
		var p := polar(angle, GATE_R)
		var d := Vector2(sin(deg_to_rad(angle)), cos(deg_to_rad(angle)))
		var yaw := atan2(-d.y, d.x)
		# two posts and a lintel: the opening itself is empty, so the path can pass through
		var side := Vector2(-d.y, d.x)
		for si in 2:
			var sv := -1.0 if si == 0 else 1.0
			var post: Vector2 = p + side * (6.0 * sv)
			_box(Vector3(1.6, BARRIER_H + 2.0, 1.6), Vector3(post.x, (BARRIER_H + 2.0) * 0.5, post.y), _grey, yaw)
		_box(Vector3(12.0, 1.2, 1.6), Vector3(p.x, BARRIER_H + 1.6, p.y), _grey, yaw)


func _path_markers() -> void:
	for i in PATH.size():
		var p: Vector2 = PATH[i]
		_box(Vector3(2.0, 0.3, 2.0), Vector3(p.x, 0.18, p.y), _mat(Color(0.85, 0.72, 0.20)), 0.0, false)
		markers += 1


func _enemy_markers() -> void:
	for g in GROUPS:
		var p := polar(g["angle"], g["r"])
		for k in int(g["n"]):
			var off := Vector3(cos(float(k) * 2.0) * 2.2, 0.0, sin(float(k) * 2.0) * 2.2)
			_box(Vector3(0.9, 1.8, 0.9), Vector3(p.x + off.x, 0.95, p.y + off.z), _red, 0.0, false)
			markers += 1


## Total length of the player path in metres.
func path_length() -> float:
	var total := 0.0
	for i in PATH.size() - 1:
		total += PATH[i].distance_to(PATH[i + 1])
	return total
