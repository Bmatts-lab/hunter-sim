extends SceneTree
## First-person pictures of the hands on every carried item:  godot --path . -s tools/view_hands.gd -- <outdir> [kind,kind]
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var args := OS.get_cmdline_user_args(); var out: String = args[0]
	var W = load("res://scripts/weapons.gd")
	var kinds: Array = Array(args[1].split(",")) if args.size() > 1 else ["rifle", "r700", "shotgun", "lever", "ar15", "muzzle", "revolver", "xbow", "compound", "recurve", "binoculars", "scent_spray", "call_deer", "call_elk", "device", "call_predator"]
	root.size = Vector2i(960, 540)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.55, 0.6, 0.62)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.8, 0.85, 0.95); env.ambient_light_energy = 0.6; env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new(); we.environment = env; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 40, 0); sun.light_energy = 2.0; root.add_child(sun)
	var cam := Camera3D.new(); cam.fov = 70; cam.near = 0.03; root.add_child(cam); cam.current = true
	var t0 := Time.get_ticks_usec()
	var arms := FPArms.new(); root.add_child(arms)
	print("arms built in %.0f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	for k in kinds:
		var m: Node3D
		match k:
			"rifle": m = W.rifle_model({})
			"binoculars": m = ViewModels.build_binoculars()
			"device": m = load("res://scripts/device.gd").new()
			_: m = ViewModels.build(k)
		root.add_child(m); m.visible = true
		for pass_ in 2:
			if W.VIEW.has(k): m.position = W.VIEW[k][pass_ * 2]; m.rotation = W.VIEW[k][pass_ * 2 + 1]
			elif k == "binoculars": m.position = Vector3(0.07, -0.12, -0.3); m.rotation = Vector3(-0.5, 0.12, -0.06)
			elif k == "device": m.position = Vector3(-0.11, -0.15, -0.3); m.rotation = Vector3(0.55, 0.35, 0.12)
			else: m.position = Vector3(0.15, -0.17, -0.34); m.rotation = Vector3(0.3, -0.3, 0)
			var g: Dictionary = FPGrips.GRIPS[k]
			t0 = Time.get_ticks_usec()
			arms.pose(m, k, str(pass_), [[["L", 1.0, Transform3D()]] if g.has("L") else null, [["R", 1.0, Transform3D()]] if g.has("R") else null], 1.0)
			if pass_ == 0: print(k, " solved in %.0f ms " % ((Time.get_ticks_usec() - t0) / 1000.0), arms.arms.map(func(a): return a.curl.map(func(x): return int(x)) if a.on else []))
			if pass_ == 0 or k in ["compound", "recurve", "shotgun"]:
				cam.transform = Transform3D()
				for q in 4: await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join(k + ["_fp", "_fp2"][pass_] + ".png"))
			if pass_ == 0:
				# a look from the right front and from the left
				var c: Vector3 = m.position + Vector3(0, -0.1, -0.2)
				for s in [["_r", Vector3(0.55, 0.15, 0.15)], ["_l", Vector3(-0.6, 0.1, -0.1)]]:
					cam.look_at_from_position(c + s[1], c, Vector3.UP)
					for q in 3: await process_frame
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png(out.path_join(k + s[0] + ".png"))
		for mv in ["cycle", "reload"]:
			if not args.has("moves") or not FPGrips.MOVES.get(k, {}).has(mv): continue
			var move: Dictionary = FPGrips.MOVES[k][mv]
			if move.is_empty(): continue
			cam.transform = Transform3D()
			for i in 8:
				var t := (i + 0.5) / 8.0
				var px := FPGrips.parts_at(k, move, t)
				for n in m.get_meta("parts", {}): ViewModels.set_part(m, n, px.get(n, Transform3D()))
				var b := FPGrips.body_at(move, t)
				m.position = W.VIEW[k][0] + b[0]; m.rotation = W.VIEW[k][1] + b[1] * (PI / 180.0)
				arms.pose(m, k, mv, [FPGrips.hand_at(k, move, "L", t, px), FPGrips.hand_at(k, move, "R", t, px)], 1.0)
				arms.hold_prop("", 0)
				for q in move.get("prop", []): if t >= q[0] and t < q[1]: arms.hold_prop(q[2], q[3])
				for q in 3: await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(out.path_join("%s_%s%d.png" % [k, mv, i]))
		m.queue_free(); await process_frame
	quit()
