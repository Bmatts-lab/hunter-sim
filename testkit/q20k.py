from pl import F
f = F('guide.gd')
a = f.s.index('	var p: Vector3 = m.player.global_position; var best := INF; deer = null'); b = f.s.index('func _go(to: int)')
f.s = f.s[:a] + '''	var p: Vector3 = m.player.global_position; var list := []; deer = null
	for d in m.animals.deer:
		if d.dead or d.young or d.sp.base != "deer" or not d.state in ["graze", "alert"]: continue
		list.append([absf(d.global_position.distance_to(p) - 260.0) + (0.0 if d.male else 90.0) + m.world.density_at(d.global_position.x, d.global_position.z) * 150.0, d])
	if list.is_empty(): return
	list.sort_custom(func(x, y): return x[0] < y[0])
	# the first one that can be reached from downwind; if none can (hardly ever), the nearest
	for e in list:
		var at = _mark(e[1].global_position)
		if at != null: deer = e[1]; m.waypoint = Vector3(at.x, 0, at.z); return
	deer = list[0][1]; m.waypoint = Vector3(deer.global_position.x, 0, deer.global_position.z)

## Where to come at them from: some 90 m off, on the side the wind blows to, on dry and walkable ground.
func _mark(p: Vector3):
	var down := Vector3(m.wind.dir.x, 0, m.wind.dir.z).normalized()
	for far in [90.0, 75.0, 110.0]:
		for off in [0.0, 0.25, -0.25, 0.5, -0.5, 0.75, -0.75, 0.95, -0.95]:
			var at: Vector3 = p + down.rotated(Vector3.UP, off) * far
			if m.world.in_bounds(at.x, at.z, 60.0) and m.world.height_at(at.x, at.z) > 0.8 and m.world.slope_at(at.x, at.z) < 0.3: return at
	return null

''' + f.s[b:]
f.save()
f = F('autotest.gd')
f.rep('''	_check(up.normalized().dot(Vector3(m.wind.dir.x, 0, m.wind.dir.z).normalized()) > 0.5, "the mark is downwind of them")
''', '''	_check(up.normalized().dot(Vector3(m.wind.dir.x, 0, m.wind.dir.z).normalized()) > 0.5, "the mark is downwind of them")
	var off_wind := 0; var keep_a: float = m.wind.angle                       # and wherever the wind comes from
	for k in 24:
		m.wind.angle = k * TAU / 24.0; m.wind._apply(); g._choose(); var u: Vector3 = Vector3(m.waypoint.x, 0, m.waypoint.z) - g.deer.global_position; u.y = 0.0
		if u.normalized().dot(m.wind.dir) < 0.5: off_wind += 1
	m.wind.angle = keep_a; m.wind._apply(); g._choose(); _check(off_wind == 0, "with the wind from any side (%d of 24 wrong)" % off_wind)
''')
f.rep('''p.camera.fov = 14.0; _look(d.global_position + Vector3(0, 0.8, 0)); await get_tree().process_frame; p.camera.fov = 14.0; await _shot("b3_breath")
''', '''Input.action_press("aim")
	for i in 40:
		await _wait(6); _look(d.global_position + Vector3(0, 1.0, 0))
		if i > 8 and m.breath._puffs.any(func(q): return q[2] > 0.25 and q[2] < 0.6 and q[0].distance_to(d.bone_pos("RigHead_00")) < 1.0): break
	await _shot("b3_breath"); Input.action_release("aim")
''')
f.save()
