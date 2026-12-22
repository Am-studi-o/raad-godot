p = 'scripts/hero_model.gd'
s = open(p).read()

s = s.replace('''	_collect_bones()
	_collect_clips()
	return true''', '''	_collect_bones()
	_collect_clips()
	fix_absolute_rig(skel)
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
	return true''')
open(p, 'w').write(s)
print("absolute-rig fix added")
