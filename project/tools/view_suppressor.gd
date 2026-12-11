extends SceneTree
## Side-on pictures of each rifle with the suppressor fitted:
##   godot --path . -s tools/view_suppressor.gd -- <outdir>
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var W = load("res://scripts/weapons.gd")
	root.size = Vector2i(1200, 520)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.62, 0.66, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.85, 0.9, 1.0); env.ambient_light_energy = 0.7; env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 35, 0); sun.light_energy = 2.2; root.add_child(sun)
	var cam := Camera3D.new(); cam.fov = 45; cam.near = 0.01; root.add_child(cam); cam.current = true
	for k in ["rifle", "r700", "ar15", "lever"]:
		var m: Node3D = W.rifle_model(Catalog.WEAPONS["rifle243"]) if k == "rifle" else ViewModels.build(k)
		root.add_child(m)
		ViewModels.add_suppressor(m)
		for mi in m.find_children("*", "MeshInstance3D", true, false): mi.layers = 1
		var can: Node3D = m.find_child("suppressor", false, false)
		print("%s: can at (%.3f, %.3f, %.3f), %.1f deg off straight" % [k, can.position.x, can.position.y, can.position.z,
			rad_to_deg((-can.transform.basis.z).angle_to(Vector3(0, 0, -1)))])
		# the muzzle end, from the side and from above
		var c: Vector3 = can.position + (-can.transform.basis.z) * 0.09
		for s in [["_side", Vector3(0.42, 0.02, 0.0)], ["_top", Vector3(0.0, 0.42, 0.0)], ["_far", Vector3(0.9, 0.35, 0.75)]]:
			cam.look_at_from_position(c + s[1], c, Vector3.UP if s[0] != "_top" else Vector3(0, 0, -1))
			for q in 3: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(out.path_join(k + s[0] + ".png"))
		m.queue_free(); await process_frame
	quit()
