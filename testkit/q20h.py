from pl import F
f = F('tracks.gd')
f.rep('''	hole = mix(hole, 1.0 - smoothstep(0.95, 1.25, d), snow);        // punched through the snow, one ragged hole
	float a = max(max(hole * 0.9, rim * mix(0.45, 0.3, snow)), halo) * a0 * fade;
''', '''	if (snow > 0.0) {                                               // punched through the snow: one ragged hole, and a drag mark behind it
		vec2 u = UV * 2.0 - 1.0; float rag = 0.09 * sin(u.x * 13.0 + a1 * 40.0) + 0.07 * sin(u.y * 17.0 + a1 * 70.0);
		float in_ = length(vec2(u.x / 0.5, (u.y - 0.12) / 0.62)) + rag;
		float drag = (1.0 - smoothstep(0.12, 0.3, abs(u.x + rag * 0.5))) * smoothstep(-1.0, -0.55, u.y) * (1.0 - smoothstep(-0.4, 0.0, u.y));
		hole = mix(hole, max(1.0 - smoothstep(0.72, 0.95, in_), drag * 0.45), snow);
		rim = mix(rim, smoothstep(0.85, 1.0, in_) * (1.0 - smoothstep(1.0, 1.5, in_)), snow);
	}
	float a = max(max(hole * 0.92, rim * 0.45), halo) * a0 * fade;
''')
f.rep('''	dirt = mix(dirt, mix(vec3(0.5, 0.54, 0.6), vec3(0.17, 0.2, 0.26), hole), snow);
''', '''	dirt = mix(dirt, mix(vec3(0.55, 0.6, 0.68), vec3(0.12, 0.15, 0.21), hole), snow);
''')
f.rep('''varying float a0;
''', '''varying float a0;
varying float a1;
''')
f.rep('''	hl = COLOR.r; a0 = COLOR.a;
''', '''	hl = COLOR.r; a0 = COLOR.a; a1 = fract(float(INSTANCE_ID) * 0.618);
''')
f.rep('* d.sp.print * (1.0 + 0.5 * maxf(_snow, 0.0))', '* d.sp.print * lerpf(1.25, 2.5, maxf(_snow, 0.0))')
f.rep('''	_snow = s; (material_override as ShaderMaterial).set_shader_parameter("snow", s)
''', '''	if _snow >= 0.0 and (s > 0.5) != (_snow > 0.5):                  # it snowed, or thawed: the prints that are there change size
		var k := 2.0 if s > 0.5 else 0.5
		for i in count: xf[i] = Transform3D(xf[i].basis.scaled(Vector3.ONE * k), xf[i].origin); _put(i, multimesh.get_instance_color(i).r > 0.5)
		highlighted = PackedInt32Array(range(count).filter(func(i): return multimesh.get_instance_color(i).r > 0.5))
	_snow = s; (material_override as ShaderMaterial).set_shader_parameter("snow", s)
''')
f.rep('''* lerpf(1.25, 2.5, maxf(_snow, 0.0))''', '''* (2.5 if _snow > 0.5 else 1.25)''')
f.save()
f = F('autotest.gd')
f.rep('''	for lane in [[7.0, 1.0], [16.0, 1.0], [40.0, 5.0], [70.0, 1.0]]:''', '''	for lane in [[3.5, 1.0], [7.0, 1.0], [16.0, 1.0], [40.0, 5.0], [70.0, 1.0]]:''')
f.rep('''	await _pick_season("fall"); _check(wx.cover == 0.0 and wx.temperature(10.0) == t0, "back in early fall the ground is bare")
''', '''	await _pick_season("fall"); _check(wx.cover == 0.0 and wx.temperature(10.0) == t0, "back in early fall the ground is bare")
	_stand(open, open + Vector3(50, -2, 20)); p.pitch = -0.5; await _wait(60); await _shot("b4_tracks_fall")
''')
f.rep('''await _shot("a1_%s_use2" % id); await _wait(100)''', '''await _shot("a1_%s_use2" % id); await _wait(250)''')
f.save()
