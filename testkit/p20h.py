import sys; sys.path.insert(0, r'E:\Claude\hunter-godot\testkit')
from pl import F
a = F('animals.gd')
a.rep('''			var q: Vector3 = world.collide_trees(p, d.body_r + 0.2); q.y = world.ground_y(q.x, q.z)          # a step aside is enough if it only leans on something
			if q.distance_to(p) > 5.0 or d.body_blocked(q, d.heading, q.y, q.y): q = world.find_spawn(p.x, p.z, 3.5, false, 1.0)
			d.global_position = q
''', '''			d.global_position = _room_near(d, p)
''')
a.rep('''## The rest of a saved world: the clock,''', '''## The nearest place its body fits, a step or two away; where it is if there is none (it works its own way out).
func _room_near(d, p: Vector3) -> Vector3:
	for ring in range(1, 28):
		for k in 12:
			var ang := k * TAU / 12.0 + ring * 0.4; var q := p + Vector3(sin(ang), 0, cos(ang)) * ring * 0.4
			q.y = world.ground_y(q.x, q.z)
			if world.in_bounds(q.x, q.z, 40.0) and not d.body_blocked(q, d.heading, q.y, q.y): return q
	return p

## The rest of a saved world: the clock,''')
a.save()
p = r'E:\Claude\hunter-godot\testkit\finish19.sh'; s = open(p, encoding='utf-8').read()
i = s.index('(for r in 1 2 3;'); j = s.index('echo ALLDONE)')
s = s[:i] + '(for r in northwoods granite cascade prairie northwoods northwoods; do bash $K/suite.sh "keep reserve=$r world_dir=$(W)"; done; bash $K/suite.sh "predators reserve=prairie" "bucks reserve=cascade" "hunt reserve=northwoods"; ' + s[j:]
s = s.replace('Called animals wade shallow water; the save test times the save, not its own printing', 'Loading a world never moves an animal more than a few steps')
open(p, 'w', encoding='utf-8', newline='\n').write(s)
