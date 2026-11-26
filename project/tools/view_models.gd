extends SceneTree
# Renders three views (from +Z, from +X, from above) of each model given on the command line, with axis bars
# (X red, Y green, Z blue, each pointing to the positive side). Run without --headless:
#   godot --path . -s tools/view_models.gd -- out=<dir> res://a.glb res://b.glb

func _initialize() -> void:
	_run.call_deferred()

func _bar(parent: Node3D, dir: Vector3, col: Color, len: float) -> void:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new()
	bm.size = Vector3(len * 0.02, len * 0.02, len * 0.02) + dir.abs() * len
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.mesh = bm; mi.material_override = m; mi.position = dir * len * 0.5; parent.add_child(mi)

func _run() -> void:
	var out := "user://"
	var paths := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		else: paths.append(a)
	root.size = Vector2i(1500, 500)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.55, 0.6, 0.66)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(1, 1, 1); env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 35, 0); root.add_child(sun)
	var cams: Array[Camera3D] = []
	var views: Array[SubViewport] = []
	var hb := HBoxContainer.new(); root.add_child(hb)
	for i in 3:
		var svc := SubViewportContainer.new(); var sv := SubViewport.new(); sv.size = Vector2i(500, 500); sv.own_world_3d = false
		svc.add_child(sv); hb.add_child(svc)
		var c := Camera3D.new(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; sv.add_child(c); cams.append(c); views.append(sv)
	for p in paths:
		var s: Node3D = load(p).instantiate()
		root.add_child(s)
		for ap in s.find_children("*", "AnimationPlayer", true, false):
			if ap.get_animation_list().size(): ap.play(ap.get_animation_list()[0]); ap.seek(0.0, true); ap.pause()
		await process_frame; await process_frame
		var box := AABB(); var first := true
		for mi in s.find_children("*", "MeshInstance3D", true, false):
			if mi.name.contains("Background") or mi.name.contains("Fence") or mi.name.contains("Ground"): mi.visible = false; continue
			mi.custom_aabb = AABB()
			var b: AABB = mi.global_transform * mi.get_aabb()
			box = b if first else box.merge(b); first = false
		var c0 := box.get_center(); var r := box.size.length() * 0.55
		var axes := Node3D.new(); root.add_child(axes)
		_bar(axes, Vector3.RIGHT, Color(1, 0, 0), r * 0.5); _bar(axes, Vector3.UP, Color(0, 1, 0), r * 0.5); _bar(axes, Vector3.BACK, Color(0, 0, 1), r * 0.5)
		var dirs := [Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)]
		for i in 3:
			cams[i].size = r * 2.0; cams[i].far = r * 10.0 + 10.0; cams[i].near = 0.001
			cams[i].look_at_from_position(c0 + dirs[i] * r * 3.0, c0, Vector3.UP if i < 2 else Vector3(0, 0, -1))
		for k in 6: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join(p.get_file().get_basename() + ".png"))
		print("viewed ", p.get_file(), " aabb ", box.position, " ", box.size)
		s.queue_free(); axes.queue_free()
		await process_frame
	quit()
