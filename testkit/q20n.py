from pl import F
f = F('autotest.gd')
f.rep('''	var kinds := {}; var bob_anims := {}
	for a in m.animals.deer:
''', '''	_check(Season.id() == "winter" and m.world.weather.cover > 0.85, "guest: in the host's season, with its snow (%s, %.2f)" % [Season.id(), m.world.weather.cover])
	if not Reserve.night_only(): _check(m.signs.marks.size() > 5, "guest: the host's rubs are here (%d)" % m.signs.marks.size())
	# a trail camera of his own, read while the hunt goes on around him
	var tc: TrailCams = m.cams; var pq: Vector3 = m.player.global_position; var cam := tc.add([pq.x, pq.z, m.player.yaw], true); var who = m.animals.deer[0]
	tc._note(cam, [tc._look(who, cam.pos + cam.dir * 5.0 - Vector3(0, cam.pos.y - m.world.ground_y(cam.pos.x, cam.pos.z), 0), 1.0, "walk")], 2.0, 0.0); var hour0: float = m.world.time_of_day
	await m._check_cam(cam); await _wait(20)
	_check(m.hud.cam_view.visible and TrailCams.pics_of(cam.key).size() == 1 and absf(m.world.time_of_day - hour0) < 0.3, "guest: reads a camera, and the time is the host's again (%.2f, %.2f)" % [m.world.time_of_day, hour0])
	m.hud.cam_view.close(); tc.take(cam); await _wait(5)
	var kinds := {}; var bob_anims := {}
	for a in m.animals.deer:
''')
f.save()
