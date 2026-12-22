import sys; sys.path.insert(0, r'E:\Claude\hunter-godot\testkit')
from pl import F
m = F('main.gd')
m.rep('''	Game.save_world(Reserve.id, animals.save_world(), now)
''', '''	var t0 := Time.get_ticks_usec(); var w: Dictionary = animals.save_world(); var t1 := Time.get_ticks_usec()
	Game.save_world(Reserve.id, w, now)
	if Game.testing: print("   save: gather %.1f ms, hand over %.1f ms" % [(t1 - t0) / 1000.0, (Time.get_ticks_usec() - t1) / 1000.0])
''')
m.save()
