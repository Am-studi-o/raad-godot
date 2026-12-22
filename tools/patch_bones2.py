p = 'scripts/player.gd'
s = open(p).read()

s = s.replace('''	var hand := hero_model.bone("RightHand")
	var spine := hero_model.bone("Spine2")
	if hand == null or spine == null:
		return''', '''	if not hero_model.has_bone("RightHand") or not hero_model.has_bone("Spine2"):
		return''')
s = s.replace('''	var carry := spine.global_transform * BACK_CARRY
	var grip := hand.global_transform * HAND_GRIP''', '''	var carry := hero_model.bone_transform("Spine2") * BACK_CARRY
	var grip := hero_model.bone_transform("RightHand") * HAND_GRIP''')
open(p, 'w').write(s)

p = 'scripts/enemy.gd'
s = open(p).read()
s = s.replace('hero.build(RaadHeroModel.MODEL, Color(0.09, 0.09, 0.11, 1.0), 1.8, true)',
              'hero.build(RaadHeroModel.MODEL, Color(0.11, 0.11, 0.13, 1.0), 1.85)')
open(p, 'w').write(s)
print("patched sword bones + enemy build call")
