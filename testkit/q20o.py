from pl import F
f = F('trailcam.gd')
f.rep('''	return [at, stake]

func add(''', '''	var aim := lens + f * 9.0; aim.y = clampf(world.height_at(aim.x, aim.z) + 0.65, lens.y - 3.0, lens.y + 3.0)
	if clear_view({"pos": lens, "dir": (aim - lens).normalized()}) < 0.35: return "From here the camera would see hardly any ground: a bank, a trunk or water is in the way. Try another side."
	return [at, stake]

## How much of the ground in front of the lens an animal could be seen on: 0 to 1.
func clear_view(c: Dictionary) -> float:
	var flat := Vector3(c.dir.x, 0, c.dir.z).normalized(); var n := 0
	for i in 8:
		for j in 5:
			var p: Vector3 = c.pos + flat.rotated(Vector3.UP, (j - 2) * 0.13) * (3.2 + i * 0.9); p.y = world.ground_y(p.x, p.z)
			if p.y > World.WATER_LEVEL - 0.2 and _sees(c, p) and not world.obs.overlaps(p, 0.3): n += 1
	return n / 40.0

func add(''')
f.save()
f = F('autotest.gd')
f.rep('''	print("pictures a night (18:00 to 06:00)''', '''	print("the ground they see: %.0f%% and %.0f%%" % [tc.clear_view(c) * 100.0, tc.clear_view(c2) * 100.0])
	_check(a1 > 0.3 and a2 > 0.3, "both of them get pictures (%.1f, %.1f)" % [a1, a2])
	print("pictures a night (18:00 to 06:00)''')
f.rep('''p.spawn(open + Vector3(12, 0, 0)); await _wait(20); await _press("set_up"); await _wait(5)
''', '''
	var flat_at: Vector3 = open + Vector3(12, 0, 0)
	for i in 200:
		if m.stands.blind_spot(flat_at, p.yaw) is Array and tc.near(flat_at) == null and not (m.stands.tree_spot(flat_at) is Array): break
		flat_at = w.find_spawn(open.x, open.z, 120.0, true, 5.0)
	var yaw0: float = p.yaw; p.spawn(flat_at, yaw0); await _wait(20); await _press("set_up"); await _wait(5)
''')
f.rep('''		var quarter := n % 2 == 1
		var side := Vector3(cos(a.heading), 0, -sin(a.heading)); var fwd := Vector3(sin(a.heading), 0, cos(a.heading))
''', '''		var quarter := n % 2 == 1
		var side := Vector3(cos(a.heading), 0, -sin(a.heading)); var fwd := Vector3(sin(a.heading), 0, cos(a.heading))
		for i in 60:                                              # nothing between him and the animal
			var stand: Vector3 = at + (side * 12.0 - (fwd * 9.0 if quarter else Vector3.ZERO)); stand.y = w.height_at(stand.x, stand.z)
			if _lane_clear(w, stand + Vector3(0, 1.6, 0), at + Vector3(0, 0.8 * a.scale_f, 0)): break
			at = w.find_spawn(at.x, at.z, 60.0, true, 4.0); a.global_position = at; a.home = at
''')
f.rep('''		var other := {}
		for aid in Catalog.AMMO:
''', '''		var other := {}
		print("%s: %.0f kg, size %.2f" % [key, a.weight_kg, a.scale_f])
		for aid in Catalog.AMMO:
''')
f.save()
