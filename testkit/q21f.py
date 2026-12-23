exec(open("E:/Claude/hunter-godot/testkit/q21a.py", encoding="utf-8").read().split("# ---- partner:")[0])
sub("birds.gd", "render_mode cull_disabled, shadows_disabled;\n", "render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;          // dark shapes against the sky\nuniform float light = 1.0;\n")
sub("birds.gd", "void fragment() { ALBEDO = COLOR.rgb; ROUGHNESS = 1.0; SPECULAR = 0.05; if (!FRONT_FACING) NORMAL = -NORMAL; }", "void fragment() { ALBEDO = COLOR.rgb * COLOR.rgb * light; }")
sub("birds.gd", "	_fly_geese(dt, p); _circle(dt, p)\n", "	(geese.material_override as ShaderMaterial).set_shader_parameter(\"light\", lerpf(0.04, 1.0, world.daylight))\n	_fly_geese(dt, p); _circle(dt, p)\n")
sub("birds.gd", '''	var top := 0.0
	for k in 12: top = maxf(top, world.height_at(over.x + dir.x * (k - 6) * 120.0, over.z + dir.z * (k - 6) * 120.0))
	var at := over - dir * 950.0; at.y = top + randf_range(70.0, 120.0)
''', '''	var high := p.y + randf_range(65.0, 105.0); var at := over - dir * 950.0; at.y = maxf(high, _ground(at) + 45.0)
''')
sub("birds.gd", '"n": randi_range(9, 23), "left"', '"n": randi_range(9, 23), "high": high, "left"')
sub("birds.gd", "	flock.left -= flock.speed * dt; flock.pos += flock.dir * flock.speed * dt\n", '''	flock.left -= flock.speed * dt; flock.pos += flock.dir * flock.speed * dt
	flock.pos.y = move_toward(flock.pos.y, maxf(flock.high, maxf(_ground(flock.pos), _ground(flock.pos + flock.dir * 160.0)) + 45.0), dt * 6.0)          # over the ridges, not through them
''')
sub("birds.gd", "func _fly_geese(dt: float, p: Vector3) -> void:\n", '''func _ground(q: Vector3) -> float: return world.height_at(clampf(q.x, -1000.0, 1000.0), clampf(q.z, -1000.0, 1000.0))

func _fly_geese(dt: float, p: Vector3) -> void:
''')
sub("birds.gd", "Transform3D(face, q))", "Transform3D(face.scaled(Vector3.ONE * 1.2), q))")
sub("birds.gd", 'maxf(grow, 0.001) * 1.15)', 'maxf(grow, 0.001) * 1.4)')
sub("birds.gd", '"h": randf_range(24.0, 32.0)', '"h": randf_range(32.0, 42.0)')
sub("autotest.gd", "_look(dead.global_position + Vector3(0, 32, 0)); await _wait(5)", "_look(dead.global_position + Vector3(0, 44, 0)); await _wait(5)")
for f, s in files.items(): open(R + f, "w", encoding="utf-8", newline="\n").write(s)
