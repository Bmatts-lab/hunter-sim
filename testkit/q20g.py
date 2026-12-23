from pl import F
f = F('autotest.gd')
i=f.s.index('	p.pitch = -0.5; tk_dbg(open, f)'); j=f.s.index('\n	p.pitch = -0.5; await _wait(10); await _shot("b2_tracks_near")',i); f.s=f.s[:i].rstrip('\t')+f.s[j+1:]
i=f.s.index('\nfunc tk_dbg('); f.s=f.s[:i]
f.rep('''	var open: Vector3 = w.find_spawn(m.start_pos.x, m.start_pos.z, 300.0, true); w.time_of_day = 9.5
''', '''	var open: Vector3 = w.find_spawn(m.start_pos.x, m.start_pos.z, 300.0, true); w.time_of_day = 9.5; w.update_sun(1.0)
	for i in 200:                                                       # somewhere level enough to see across
		if range(1, 9).all(func(k): return absf(w.height_at(open.x + k * 5.6, open.z + k * 2.2) - open.y) < 0.4 + k * 0.25): break
		open = w.find_spawn(m.start_pos.x, m.start_pos.z, 600.0, true)
''')
f.save()

f = F('tracks.gd')
f.rep('''void vertex() { hl = COLOR.r; a0 = COLOR.a; }
''', '''void vertex() {
	hl = COLOR.r; a0 = COLOR.a;
	// a hair nearer to the eye than it is, so that uneven ground doesn't swallow it (it stays where it is on the screen)
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.006 - min(0.05 / max(length(v.xyz), 0.1), 0.05);
	POSITION = PROJECTION_MATRIX * v;
}
''')
f.save()

# the antlers in his hands: smaller, lower grip in view
f = F('viewmodels.gd')
f.rep('''		mi.transform = Transform3D(Basis(Vector3.UP, s * 0.5) * Basis(Vector3(0, 0, 1), s * 0.55), Vector3(s * 0.13, -0.09, 0.03)).scaled_local(Vector3.ONE * 0.85)
''', '''		mi.transform = Transform3D(Basis(Vector3.UP, s * 0.5) * Basis(Vector3(0, 0, 1), s * 0.55), Vector3(s * 0.1, -0.05, 0.0)).scaled_local(Vector3.ONE * 0.62)
''')
f.save()
f = F('fp_grips.gd')
f.rep('"R": {"p": Vector3(0.13, -0.075, 0.03), "f": Vector3(-0.35, 0.25, -0.9)', '"R": {"p": Vector3(0.1, -0.045, 0.0), "f": Vector3(-0.35, 0.25, -0.9)')
f.rep('"L": {"p": Vector3(-0.13, -0.075, 0.03), "f": Vector3(0.35, 0.25, -0.9)', '"L": {"p": Vector3(-0.1, -0.045, 0.0), "f": Vector3(0.35, 0.25, -0.9)')
f.save()
f = F('weapons.gd')
f.rep('lerpf(-0.2, -0.13, lift) + bob, lerpf(-0.42, -0.4, lift)) + low; m.rotation = Vector3(0.25, 0, 0)', 'lerpf(-0.17, -0.1, lift) + bob, lerpf(-0.46, -0.44, lift)) + low; m.rotation = Vector3(0.1, 0, 0)')
f.save()

# snow on the needles: less blue
f = F('weather.gd')
f.rep('_frost_img.fill(Color(0.83, 0.84, 0.86, s * 0.5))', '_frost_img.fill(Color(0.88, 0.85, 0.78, s * 0.42))')
f.save()
