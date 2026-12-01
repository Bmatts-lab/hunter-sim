extends SceneTree
## Parts of every first-person model with their boxes in view-model space, plus side / top / rear pictures.
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1500, 1100)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.6, 0.65, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color.WHITE; env.ambient_light_energy = 0.9
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 35, 0); root.add_child(sun)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; root.add_child(cam); cam.current = true; cam.cull_mask = 0xfffff
	for k in ["rifle", "shotgun", "revolver", "compound", "recurve", "ar15", "r700", "lever", "muzzle", "xbow"]:
		var m: Node3D = load("res://scripts/weapons.gd").rifle_model({}) if k == "rifle" else ViewModels.build(k)
		root.add_child(m); await process_frame
		print("== ", k); var tot := AABB(); var first := true
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = mi.global_transform * mi.get_aabb()
			if mi.is_visible_in_tree():
				tot = b if first else tot.merge(b); first = false
			var n := 0
			for si in mi.mesh.get_surface_count(): n += mi.mesh.surface_get_array_len(si) if mi.mesh is ArrayMesh else 0
			print("  %s  surf %d v %d  x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f%s" % [mi.name, mi.mesh.get_surface_count(), n, b.position.x, b.end.x, b.position.y, b.end.y, b.position.z, b.end.z, "" if mi.visible else " hidden"])
		print("  TOTAL ", tot.position, " ", tot.end)
		# a 10 cm grid to read positions from
		var im := ImmediateMesh.new(); im.surface_begin(Mesh.PRIMITIVE_LINES)
		for i in range(-12, 13):
			im.surface_add_vertex(Vector3(-0.3, i * 0.05, -1.2)); im.surface_add_vertex(Vector3(-0.3, i * 0.05, 1.2))
			im.surface_add_vertex(Vector3(-0.3, -0.6, i * 0.1)); im.surface_add_vertex(Vector3(-0.3, 0.6, i * 0.1))
		im.surface_end()
		var g := MeshInstance3D.new(); g.mesh = im; root.add_child(g)
		var c := tot.get_center(); cam.size = maxf(tot.size.y * 1.15, tot.size.z * 1.05 * 1100.0 / 1500.0)
		cam.look_at_from_position(c + Vector3(2, 0, 0), c, Vector3.UP); cam.position.x = 2.0
		for q in 4: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(k + "_side.png"))
		m.queue_free(); g.queue_free(); await process_frame
	quit()
