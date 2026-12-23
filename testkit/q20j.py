from pl import F
f = F('animals.gd')
f.rep('''	blood_tex.set_image(img)
''', '''	img.generate_mipmaps(); blood_tex.set_image(img)
''')
f.save()
f = F('main.gd')
f.rep('''var signs: BuckSign         # rubs and scrapes
''', '''var signs: BuckSign         # rubs and scrapes
var breath: Breath
''')
f.rep('''	weapons = WeaponSystem.new()
	weapons.player = player;''', '''	breath = Breath.new(); add_child(breath); breath.setup(self)
	weapons = WeaponSystem.new()
	weapons.player = player;''')
f.rep('''		animals.tracks.set_snow(world.weather.cover)
''', '''		animals.tracks.set_snow(world.weather.cover)
		breath.update(dt, world.weather.temperature(world.time_of_day), world.thermal)
''')
f.save()
f = F('autotest.gd')
f.rep('''	_look(d.global_position + Vector3(0, 0.7, 0)); await _wait(60); await _shot("b3_deer")
''', '''	_look(d.global_position + Vector3(0, 0.7, 0)); await _wait(60); await _shot("b3_deer")
	for i in 60:                                                        # its breath
		await _wait(4)
		if m.breath._puffs.any(func(q): return q[2] > 0.3 and q[2] < 0.7 and q[0].distance_to(d.bone_pos("RigHead_00")) < 1.2): break
	_check(m.breath._puffs.size() > 0, "you see them breathe"); p.camera.fov = 14.0; _look(d.global_position + Vector3(0, 0.8, 0)); await get_tree().process_frame; p.camera.fov = 14.0; await _shot("b3_breath")
''')
f.save()
