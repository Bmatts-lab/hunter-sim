from pl import F
f = F('animals.gd')
f.rep('''func drop_blood(pos: Vector3, rate: float, relay := true) -> void:
''', '''## OpenGL draws no decals: there every stain is also laid down as a small mesh.
var _stains: GroundMark.Stains
func _stain(dec: Decal) -> void:
	if not world.compat: return
	if _stains == null: _stains = GroundMark.Stains.new(); _stains.setup(blood_tex, 502); add_child(_stains)
	var p := dec.global_position; _stains.put(int(dec.get_meta("slot")), p, world.normal_at(p.x, p.z), dec.rotation.y, Vector2(dec.size.x, dec.size.z))

func drop_blood(pos: Vector3, rate: float, relay := true) -> void:
''')
f.rep('''		dec.upper_fade = 0.3; dec.lower_fade = 0.3
		add_child(dec)
''', '''		dec.upper_fade = 0.3; dec.lower_fade = 0.3; dec.set_meta("slot", blood_pool.size())
		add_child(dec)
''')
f.rep('''	dec.rotation.y = rng.randf() * TAU
	blood_pool.append(dec)
''', '''	dec.rotation.y = rng.randf() * TAU
	blood_pool.append(dec); _stain(dec)
''')
f.rep('dec.size = Vector3(b[3], 0.6, b[4]); dec.rotation.y = b[5]\n', 'dec.size = Vector3(b[3], 0.6, b[4]); dec.rotation.y = b[5]; _stain(dec)\n')
f.save()

f = F('buck_sign.gd')
f.rep('''	marks.append(e)
	var dec := Decal.new()''', '''	marks.append(e)
	if world.compat:                               # (OpenGL draws no decals)
		var k := 1.12 if big else 0.9
		var mi := GroundMark.bark(p, Vector3(sin(yaw), 0, cos(yaw)), r, 0.72 if big else 0.5, 0.78 if big else 0.62, _rub_tex[marks.size() % _rub_tex.size()]) if kind == "rub" else GroundMark.patch(world, p, Vector2(1.15, 1.5) * k, yaw, _scrape_tex)
		add_child(mi); _nodes.append(mi); _tint(marks.size() - 1); return
	var dec := Decal.new()''')
f.rep('''	_nodes[i].modulate = Color.WHITE.lerp(Color(0.62, 0.6, 0.58), k); _nodes[i].albedo_mix = lerpf(1.0, 0.8, k)
''', '''	var c := Color.WHITE.lerp(Color(0.62, 0.6, 0.58), k)
	if _nodes[i] is Decal: _nodes[i].modulate = c; _nodes[i].albedo_mix = lerpf(1.0, 0.8, k)
	else: _nodes[i].material_override.set_shader_parameter("tint", Color(c.r, c.g, c.b, lerpf(1.0, 0.8, k)))
''')
f.save()

f = F('trailcam.gd')
f.rep('''				var need := AnimalManager.need_at(fposmod(hr + t, 24.0))
''', '''				var then := fposmod(hr + t, 24.0); var need := AnimalManager.need_at(then)
				if Reserve.night_only() and then > Reserve.NIGHT_END and then < Reserve.NIGHT_START: continue          # (it is always night there)
''')
f.save()
f = F('autotest.gd')
f.rep('''		m._interact(); await _wait(10); await _shot("97_blood")''', '''		m._interact(); await _wait(10); await _shot("97_blood")
		if w.compat: _check(m.animals._stains != null and m.animals._stains.multimesh.visible_instance_count == m.animals.blood_pool.size(), "OpenGL: the blood is drawn too")''')
f.save()
