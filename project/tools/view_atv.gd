extends SceneTree
## Pictures of the quad from a few sides:  godot --path . -s tools/view_atv.gd -- <outdir>
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1100, 700)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.58, 0.63, 0.66)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.8, 0.86, 1.0); env.ambient_light_energy = 0.55; env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-42, 125, 0); sun.light_energy = 2.4; sun.shadow_enabled = true; root.add_child(sun)
	var ground := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(40, 40)
	ground.mesh = pm; ground.material_override = StandardMaterial3D.new()
	(ground.material_override as StandardMaterial3D).albedo_color = Color(0.3, 0.33, 0.24)
	root.add_child(ground)
	var cam := Camera3D.new(); cam.fov = 48; root.add_child(cam); cam.current = true
	var a := ATV.new(); root.add_child(a)
	for q in 3: await process_frame
	var c := Vector3(0, 0.6, 0)
	for s in [["side", Vector3(4.2, 1.1, 0)], ["front", Vector3(0, 1.2, -4.2)], ["quarter", Vector3(3.0, 1.9, -3.2)], ["rider", Vector3(0, 1.45, 1.1)]]:
		if s[0] == "rider": cam.look_at_from_position(ATV.SEAT + Vector3(0, 0.78, 0), ATV.SEAT + Vector3(0, 0.3, -6.0), Vector3.UP)
		else: cam.look_at_from_position(c + s[1], c, Vector3.UP)
		for q in 3: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("atv_%s.png" % s[0]))
	print("done")
	quit()
