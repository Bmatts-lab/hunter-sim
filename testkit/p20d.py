import sys, re; sys.path.insert(0, r'E:\Claude\hunter-godot\testkit')
from pl import F
a = F('animals.gd')
a.rep('''		if d.body_blocked(p, d.heading, p.y, p.y): d.global_position = world.find_spawn(p.x, p.z, 25.0, false, SPAWN_CLEAR[d.sp.base])
''', '''		if d.body_blocked(p, d.heading, p.y, p.y):
			var q: Vector3 = world.collide_trees(p, d.body_r + 0.2); q.y = world.ground_y(q.x, q.z)          # a step aside is enough if it only leans on something
			if q.distance_to(p) > 5.0 or d.body_blocked(q, d.heading, q.y, q.y): q = world.find_spawn(p.x, p.z, 3.5, false, 1.0)
			d.global_position = q
''')
a.rep('rng.randf() > (0.5 if m.sp.base != "elk" else 0.35)', 'rng.randf() > (0.35 if m.sp.base == "deer" else (0.5 if m.sp.base == "bear" else 0.3))')
a.save()
g = F('game.gd')
g.rep('''	var text := JSON.stringify(w)
''', '')
g.rep('''	if now: _write_safely(p, text)
	else: _writer = WorkerThreadPool.add_task(_write_safely.bind(p, text))
''', '''	if now: _write_safely(p, JSON.stringify(w))
	else: _writer = WorkerThreadPool.add_task(func(): _write_safely(p, JSON.stringify(w)))          # turning it into text takes longer than writing it
''')
g.save()
l = F('lessons.gd'); l.rep('150000 if kind == "house" else 30000', '150000 if kind in ["house", "sky"] else 30000'); l.save()
t = F('autotest.gd'); L = t.s.split('\n')
for i, x in enumerate(L):
    if any(k in x for k in ['"a new reserve is full"', 'the reserve is full again', '"with a full reserve"']): L[i] = x.replace('an.deer.size()', 'an.alive()')
    if 'var full' in x: print(i + 1, x.strip()[:160]); L[i] = x.replace('an.deer.size()', 'an.alive()')
t.s = '\n'.join(L); t.save()
p = r'E:\Claude\hunter-godot\CHANGELOG.md'
c = open(p, encoding='utf-8', newline='').read(); k = 'About half the does and sows, and some cow elk,'
assert c.count(k) == 1; open(p, 'w', encoding='utf-8', newline='').write(c.replace(k, 'Some does and cow elk, and about half the sows,'))
# the test scripts use a new folder each time instead of emptying an old one
for f in ['s3.sh', 'build_release.sh']:
    q = r'E:\Claude\hunter-godot\testkit' + '\\' + f; s = open(q, encoding='utf-8').read()
    s = re.sub(r'rm -f \$[KS]/worlds/\*;? ?', '', s)
    s = re.sub(r'\$\(cygpath -m \$([KS])/worlds\)', r'$(cygpath -m $(mktemp -d /e/Claude/hunter-godot/testkit/at/world.XXXX))', s)
    s = s.replace('rm -rf $S/n19 $S/n19real; mkdir -p $S/n19 $S/n19real; cp "/e/Hunter Sim/HunterSim/Saved/"*.json $S/n19real/', 'N=$(mktemp -d /e/Claude/hunter-godot/testkit/at/start.XXXX); mkdir -p $N/new $N/real; cp "/e/Hunter Sim/HunterSim/Saved/"*.json $N/real/')
    s = s.replace('for d in n19 n19real; do', 'for d in new real; do').replace('$S/$d.log', '$N/$d.log').replace('cygpath -m $S/$d', 'cygpath -m $N/$d').replace('ls $S/$d ', 'ls $N/$d ')
    open(q, 'w', encoding='utf-8', newline='\n').write(s); print(f, 'rm lines left:', [x[:90] for x in s.split('\n') if 'rm -' in x])
