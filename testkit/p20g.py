import sys; sys.path.insert(0, r'E:\Claude\hunter-godot\testkit')
from pl import F
m = F('main.gd')
m.rep('''	var t0 := Time.get_ticks_usec(); var w: Dictionary = animals.save_world(); var t1 := Time.get_ticks_usec()
	Game.save_world(Reserve.id, w, now)
	if Game.testing: print("   save: gather %.1f ms, hand over %.1f ms" % [(t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0])
''', '''	Game.save_world(Reserve.id, animals.save_world(), now)
''')
m.save()
a = F('animals.gd')
a.rep('(ha < world.WATER_LEVEL - 0.2 and state == "graze")', '(ha < world.WATER_LEVEL - (1.1 if lure != null else 0.2) and state == "graze")')          # a creek doesn't stop one that is coming to a call
a.save()
t = F('autotest.gd')
t.rep('''m._save_world(); print("saving takes %.1f ms of the game's time" % ((Time.get_ticks_usec() - t0) / 1000.0))
			var took := (Time.get_ticks_usec() - t0) / 1000.0; var t1''', '''m._save_world(); var took := (Time.get_ticks_usec() - t0) / 1000.0          # (before any printing: that is slow)
			var t1''')
t.save()
p = r'E:\Claude\hunter-godot\CHANGELOG.md'
c = open(p, encoding='utf-8', newline='').read(); k = '- Long messages wrap instead of running off the screen, and the map has a Close button.\n'
assert c.count(k) == 1; open(p, 'w', encoding='utf-8', newline='').write(c.replace(k, k + '- An animal that answers your call wades across a shallow creek to get to you, instead of giving up at the bank.\n'))
s = open(r'E:\Claude\hunter-godot\testkit\finish19.sh', encoding='utf-8').read()
i = s.index('python - <<'); j = s.index('git add -A'); s = s[:i] + s[j:]                       # the patch in it is already in
s = s.replace('Saving never waits for the save before it; loading leaves every animal where it was', 'Called animals wade shallow water; the save test times the save, not its own printing')
s = s.replace('bash $K/s3.sh > $K/s3.txt 2>&1', '''W() { cygpath -m $(mktemp -d $K/at/world.XXXX); }
(for r in 1 2 3; do bash $K/suite.sh "predators reserve=prairie"; done; bash $K/suite.sh "keep reserve=granite world_dir=$(W)" "keep reserve=northwoods world_dir=$(W)" "lake reserve=cascade" "herd reserve=northwoods" "hunt reserve=cascade" "gear reserve=cascade"; echo ALLDONE) > $K/s3.txt 2>&1''')
s = s[:s.index('# the report waits')] + 'echo READY\n'
open(r'E:\Claude\hunter-godot\testkit\finish19.sh', 'w', encoding='utf-8', newline='\n').write(s)
