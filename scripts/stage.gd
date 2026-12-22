class_name RaadStage
extends Node3D
## Stage 1 spawning: 200 x 200 m (40,000 m2), 70 enemies spread over six zones, never all alive at once.
##
## Why a cap: each enemy is the 120k-triangle rigged knight, so twelve of them is ~1.4 M triangles on
## screen next to the village and the hero. That is the budget a WebGL2 build holds at 60 fps on a
## mid-range laptop; it is also more bodies than one fight needs (a zone peaks at six). So the stage
## keeps MAX_ACTIVE enemies alive, gives each zone at most MAX_PER_ZONE, spawns a zone only when the
## player walks up to it, and recycles the bodies back into a pool when he walks away.

const MAP_SIZE := 200.0
const MAX_ACTIVE := 12
const MAX_PER_ZONE := 6
const ACTIVATE_RADIUS := 36.0
const DESPAWN_RADIUS := 62.0
const MIN_SPAWN_DISTANCE := 9.0
const TICK := 0.5

var player: RaadPlayer
var zones: Array = []
var live: Array = []
var pool: Array = []
var spawned_total := 0
var despawned_total := 0
var _tick := 0.0
var _focus: RaadEnemy


func setup(p: RaadPlayer) -> void:
	player = p
	_define_zones()


func _define_zones() -> void:
	zones = [
		{"name": "start", "center": Vector3(40, 0, 20), "count": 5, "radius": 12.0, "spawned": 0},
		{"name": "exploration", "center": Vector3(96, 0, 18), "count": 12, "radius": 15.0, "spawned": 0},
		{"name": "forest_ruins", "center": Vector3(96, 0, -46), "count": 15, "radius": 16.0, "spawned": 0},
		{"name": "corridors", "center": Vector3(-16, 0, -46), "count": 12, "radius": 14.0, "spawned": 0},
		{"name": "pre_boss", "center": Vector3(-16, 0, 88), "count": 16, "radius": 16.0, "spawned": 0},
		{"name": "boss_guards", "center": Vector3(40, 0, 106), "count": 10, "radius": 12.0, "spawned": 0},
	]


func target_total() -> int:
	var n := 0
	for z in zones:
		n += int(z["count"])
	return n


func _process(delta: float) -> void:
	if player == null:
		return
	_tick += delta
	if _tick < TICK:
		return
	_tick = 0.0
	_update()


func _update() -> void:
	for i in zones.size():
		var z: Dictionary = zones[i]
		var d := _flat(player.global_position, z["center"])
		if d > DESPAWN_RADIUS:
			_release_zone(i)
			continue
		if d <= ACTIVATE_RADIUS and int(z["spawned"]) < int(z["count"]):
			# fill a zone in about a second, not one body per half second
			for _n in 3:
				if int(z["spawned"]) >= int(z["count"]):
					break
				if _alive_in(i) >= MAX_PER_ZONE or live.size() >= MAX_ACTIVE:
					break
				_spawn(i)


func _alive_in(zone_index: int) -> int:
	var n := 0
	for e in live:
		if is_instance_valid(e) and int(e.get_meta("zone", -1)) == zone_index:
			n += 1
	return n


func _spawn(zone_index: int) -> void:
	var z: Dictionary = zones[zone_index]
	var centre: Vector3 = z["center"]
	var spot := centre
	for attempt in 12:
		var a := randf() * TAU
		var r := sqrt(randf()) * float(z["radius"])
		var cand := centre + Vector3(cos(a) * r, 0.2, sin(a) * r)
		if _flat(cand, player.global_position) >= MIN_SPAWN_DISTANCE:
			spot = cand
			break
	var e: RaadEnemy = null
	if not pool.is_empty():
		e = pool.pop_back()
		e.set_physics_process(true)
	else:
		e = RaadEnemy.new()
		e.name = "Enemy%d" % (spawned_total + 1)
		e.player = player
		add_child(e)
	e.set_meta("zone", zone_index)
	e.reset_for_spawn(spot)
	live.append(e)
	z["spawned"] = int(z["spawned"]) + 1
	spawned_total += 1


func _release_zone(zone_index: int) -> void:
	for e in live.duplicate():
		if not is_instance_valid(e) or int(e.get_meta("zone", -1)) != zone_index:
			continue
		live.erase(e)
		e.global_position = Vector3(0, -60, 0)
		e.set_physics_process(false)
		e.visible = false
		pool.append(e)
		despawned_total += 1


## The enemy the HUD talks about: the closest one that is alive and visible.
func focus_enemy() -> RaadEnemy:
	var best: RaadEnemy = null
	var best_d := INF
	for e in live:
		if not is_instance_valid(e) or not e.visible or e.is_dead():
			continue
		var d := _flat(e.global_position, player.global_position)
		if d < best_d:
			best_d = d
			best = e
	_focus = best
	return best


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Validation: the stage must own the full 70, the cap must be lower than the total, and every zone
## must sit inside the 200 x 200 map.
func problems() -> Array:
	var out := []
	if zones.size() != 6:
		out.append("zones=%d (expected 6)" % zones.size())
	if target_total() != 70:
		out.append("target enemies=%d (expected 70)" % target_total())
	if MAX_ACTIVE >= target_total():
		out.append("active cap %d is not below the target %d" % [MAX_ACTIVE, target_total()])
	var half := MAP_SIZE * 0.5
	var centre := RaadSpec.GROUND_CENTER
	for z in zones:
		var c: Vector3 = z["center"]
		if absf(c.x - centre.x) > half or absf(c.z - centre.z) > half:
			out.append("zone %s is outside the %.0f m map" % [z["name"], MAP_SIZE])
	return out


func summary() -> String:
	var names := []
	for z in zones:
		names.append("%s=%d" % [z["name"], int(z["count"])])
	return "map=%.0fm2 zones=%d target=%d active_cap=%d per_zone=%d spawned=%d live=%d pool=%d [%s]" % [
		MAP_SIZE * MAP_SIZE, zones.size(), target_total(), MAX_ACTIVE, MAX_PER_ZONE,
		spawned_total, live.size(), pool.size(), ", ".join(names)]
