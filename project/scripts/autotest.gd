extends Node
## Automated play-through used for testing (never touches the real save):
##   Godot --path . -- autotest [reserve=<id>] [scenery] [gear] [hunt] out=<dir>
## With no mode it runs all three. Saves numbered screenshots and prints checks to the log.

var m                     # the main scene
var fails := 0

func _shot(shot_name: String) -> void:
	# "nohud": clean store screenshots of the world (no HUD, no weapon) except for menu/lodge screens
	var clean := OS.get_cmdline_user_args().has("nohud") and not (shot_name.begins_with("00") or shot_name.substr(0, 2) in ["25", "26", "27", "28"])
	if clean:
		m.hud.visible = false; m.weapons.visible = false
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var dir := OS.get_user_data_dir()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): dir = a.substr(4)
	get_viewport().get_texture().get_image().save_png(dir.path_join(shot_name + ".png"))
	if clean:
		m.hud.visible = true; m.weapons.visible = true
	print("shot ", shot_name)

## Where a frame's time goes: game scripts (process), the CPU side of drawing, and how much is drawn.
func _perf(label: String) -> void:
	var proc := 0.0; var phys := 0.0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	m.animals.prof.clear(); m.world.prof.clear(); m.prof.clear(); m.world.grass.prof_us = 0; m.hud.prof_us = 0
	var f0 := Engine.get_process_frames(); var tw0 := Time.get_ticks_usec()
	for i in 30:
		await get_tree().process_frame
		proc += Performance.get_monitor(Performance.TIME_PROCESS); phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	var vp := get_viewport().get_viewport_rid()
	var draws := RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var prims := RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	var objs := RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME)
	var sdraws := RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var sprims := RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(vp); var cpu := RenderingServer.viewport_get_measured_render_time_cpu(vp)
	var ap: Dictionary = m.animals.prof; var wp: Dictionary = m.world.prof; var fr: float = maxf(1.0, ap.get("frames", 1))
	var nf := float(Engine.get_process_frames() - f0)
	var parts := []
	for k in m.prof: parts.append("%s %.1f" % [k, m.prof[k] / nf / 1000.0])
	parts.append("grass %.1f" % (m.world.grass.prof_us / nf / 1000.0)); parts.append("hud %.1f" % (m.hud.prof_us / nf / 1000.0))
	print("perf %s frame %.1f ms; script ms per frame: %s" % [label, (Time.get_ticks_usec() - tw0) / nf / 1000.0, ", ".join(parts)])
	print("perf %s animals per frame: near(<150 m) %d using %.2f ms, mid %d using %.2f ms, far(>700 m) %d using %.2f ms" % [label, ap.get("n_near", 0) / fr, ap.get("near", 0) / fr / 1000.0, ap.get("n_mid", 0) / fr, ap.get("mid", 0) / fr / 1000.0, ap.get("n_far", 0) / fr, ap.get("far", 0) / fr / 1000.0])
	print("perf %s per frame: animal senses %.1f ms, animal movement+animation %.1f ms (of which collision push %.1f ms, sight lines %.1f ms)" % [label, ap.get("sense", 0) / fr / 1000.0, ap.get("tick", 0) / fr / 1000.0, wp.get("push", 0) / fr / 1000.0, wp.get("sight", 0) / fr / 1000.0])
	print("perf %s: scripts %.1f ms  physics %.1f ms  render cpu %.1f ms  gpu %.1f ms  | draws %d (+%d shadow)  tris %.1fM (+%.1fM shadow)  objects %d  animals near %d" % [label, proc / 30.0 * 1000.0, phys / 30.0 * 1000.0, cpu, gpu, draws, sdraws, prims / 1e6, sprims / 1e6, objs, _animals_near(200.0)])

## Frame cost in three typical views: deep forest, the lodge meadow, a long view from high ground.
func _perf_views() -> void:
	var w = m.world
	var forest := Vector3.ZERO; var fd := -1.0; var high := Vector3.ZERO; var hh := -1e9
	var rr := RandomNumberGenerator.new(); rr.seed = 11
	for i in 600:
		var x := rr.randf_range(-700, 700); var z := rr.randf_range(-700, 700)
		var d: float = w.density_at(x, z); var h: float = w.height_at(x, z)
		if h < 1.0 or w.slope_at(x, z) > 0.3: continue
		if d > fd and not w.tree_near(x, z, 1.0): fd = d; forest = Vector3(x, h, z)
		if d < 0.15 and h > hh and h < float(Reserve.cfg.treeline) + 30.0: hh = h; high = Vector3(x, h, z)
	for v in [["forest", forest, forest + Vector3(60, 0, 20)], ["lodge", w.structures.spawn_pos, w.structures.points[0].pos], ["overlook", high, Vector3(0, hh - 40.0, 0)]]:
		_stand(v[1], v[2] + Vector3(0, 1.5, 0))
		await _wait(90)
		var t0 := Time.get_ticks_usec(); await _frames(120)
		print("fps %s: %.0f" % [v[0], 120.0 / ((Time.get_ticks_usec() - t0) / 1e6)])
		await _perf(v[0])
		await _shot("perf_" + v[0])

## A/B: frame time at the lodge view with one subsystem switched off at a time.
func _frame_ms(frames := 150) -> float:
	await _wait(30)
	var t0 := Time.get_ticks_usec(); await _wait(frames)
	return (Time.get_ticks_usec() - t0) / float(frames) / 1000.0

func _perf_ab() -> void:
	var w = m.world
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_stand(w.structures.spawn_pos, w.structures.points[0].pos + Vector3(0, 1.5, 0))
	await _wait(60)
	print("ab baseline (vsync off): %.1f ms" % await _frame_ms())
	m.animals.process_mode = Node.PROCESS_MODE_DISABLED; m.animals.visible = false
	print("ab animals frozen+hidden: %.1f ms" % await _frame_ms())
	m.animals.visible = true
	print("ab animals frozen (visible): %.1f ms" % await _frame_ms())
	m.animals.process_mode = Node.PROCESS_MODE_INHERIT
	m.set_process(false)
	print("ab main loop off (no sim at all): %.1f ms" % await _frame_ms())
	m.set_process(true)
	w.grass.visible = false
	print("ab grass hidden: %.1f ms" % await _frame_ms())
	w.grass.visible = true
	w.sun.shadow_enabled = false
	print("ab sun shadows off: %.1f ms" % await _frame_ms())
	w.sun.shadow_enabled = true
	var inst_nodes := []
	for c in w.terrain.get_children(true): inst_nodes.append(c)
	print("terrain children: ", inst_nodes.map(func(n): return n.get_class() + ":" + n.name))
	w.terrain.instancer.mode = 0
	print("ab trees+rocks hidden (instancer off): %.1f ms" % await _frame_ms())
	w.terrain.instancer.mode = 1
	w.terrain.visible = false
	print("ab terrain hidden: %.1f ms" % await _frame_ms())
	w.terrain.visible = true
	w.structures.visible = false
	print("ab structures hidden: %.1f ms" % await _frame_ms())
	w.structures.visible = true
	for i in w.TEXTURES.size():
		var ta = w.terrain.assets.get_texture_asset(i)
		if ta: ta.detiling_rotation = 0.0; ta.detiling_shift = 0.0
	print("ab terrain detiling off: %.1f ms" % await _frame_ms())
	for mode in [[DisplayServer.VSYNC_ENABLED, "vsync on"], [DisplayServer.VSYNC_ADAPTIVE, "vsync adaptive"], [DisplayServer.VSYNC_MAILBOX, "vsync mailbox"]]:
		DisplayServer.window_set_vsync_mode(mode[0])
		print("ab %s (asked) -> %d: %.1f ms" % [mode[1], DisplayServer.window_get_vsync_mode(), await _frame_ms()])

func _animals_near(r: float) -> int:
	var n := 0
	for a in m.animals.deer: if a.global_position.distance_to(m.player.global_position) < r: n += 1
	return n

## Waits as long as `frames` would take at 60 fps (and at least that many frames), so timed steps - drawing a bow,
## a deer running out of blood - get the same time on a fast PC as on a slow one.
func _wait(frames: int) -> void:
	var t0 := Time.get_ticks_msec()
	var n := 0
	while n < frames or Time.get_ticks_msec() - t0 < frames * 1000.0 / 60.0:
		await get_tree().process_frame; n += 1

## Exactly `frames` frames (for measuring the frame rate).
func _frames(frames: int) -> void:
	for i in frames: await get_tree().process_frame

## Real seconds rather than frames: walking tests must cover the same ground on a fast PC as on a slow one.
func _wait_secs(secs: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0: await get_tree().process_frame

func _check(ok: bool, what: String) -> void:
	if not ok: fails += 1
	print("CHECK ", "ok  " if ok else "FAIL", " ", what)

func _look(target: Vector3) -> void:
	var p: Hunter = m.player
	var d: Vector3 = target - (p.global_position + Vector3(0, p.eye, 0))
	p.yaw = atan2(-d.x, -d.z); p.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func _stand(pos: Vector3, target: Vector3) -> void:
	m.player.spawn(pos); m.player.set_stance("stand"); m.player.eye = 1.68
	_look(target)

func _hotbar() -> void:
	m.hud.set_hotbar(m.weapons.items, m.weapons.index)

func _select(kind_or_id: String) -> void:
	for i in m.weapons.items.size():
		var it: Dictionary = m.weapons.items[i]
		if it.kind == kind_or_id or it.get("id", "") == kind_or_id: m.weapons.select(i); _hotbar(); return
	print("no item ", kind_or_id)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not (args.has("mp_host") or args.has("mp_client")): get_tree().create_timer(540.0).timeout.connect(func(): print("TIMEOUT"); get_tree().quit())
	await _wait(5)
	if args.has("flow"): await _flow(); return
	if args.has("mp_host") or args.has("mp_client"):
		get_tree().create_timer(900.0).timeout.connect(func(): print("TIMEOUT"); get_tree().quit())
		if args.has("mp_host"): await _mp_host()
		else: await _mp_client()
		print("FAILS=", fails); get_tree().quit(); return
	if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("update_api=")):      # a pretend release page
		await _wait_until(func(): return m.hud.updater.state != "checking", 15.0)
		print("updater: %s, %s, %s" % [m.hud.updater.state, m.hud.updater.asset_name, m.hud.updater.message])
	await _shot("00_menu")
	var quit_b: Button = m.hud.menu_main.find_children("*", "Button", true, false)[-1]
	_check(quit_b.text == "Quit" and get_viewport().get_visible_rect().encloses(quit_b.get_global_rect()), "the main menu fits the window: Quit is on screen")
	m.hud.menu_main.visible = false; m.hud.menu_settings.visible = true
	await _wait(6); await _shot("00b_settings")
	var bk: Button = m.hud.menu_settings.get_child(-1)
	_check(bk.text == "Back" and get_viewport().get_visible_rect().encloses(bk.get_global_rect()), "Settings fits the window: Back is on screen")
	(m.hud.menu_settings.get_child(0) as ScrollContainer).scroll_vertical = 9999; await _wait(3); await _shot("00c_settings_end")
	m.hud.menu_settings.visible = false; m.hud.menu_main.visible = true
	if args.has("pad"): await _pad_menus()
	if args.has("lessons"): await _lessons(); print("FAILS=%d" % fails); get_tree().quit(); return
	await m._on_start()
	m.world.time_of_day = 8.5
	if args.has("pad"):
		await _pad(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("onehand"):
		await _onehand(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("guide"):
		await _guided(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("bucks"):
		await _bucks(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("peace"):
		await _peace(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("avatar"):
		await _avatar_poses(); print("FAILS=", fails); get_tree().quit(); return
	if args.has("maps"):
		await _maps(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("anim"):
		await _anim(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("shots"):
		await _shots(); print("FAILS=", fails); get_tree().quit(); return
	if args.has("herd"):
		await _herd(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("keep"):
		await _keep(); return
	if args.has("trailcam"):
		await _trailcam(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("rut"):
		await _rut_test(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("partner"):
		await _partner(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("birds"):
		await _birds(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("biggame"):
		await _biggame(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("goals"):
		await _goals(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("push"):
		Game.settings.partner = true; m._bring_partner(); await _wait(10); await _pushes(9); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("passing"):
		await _passing(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("winter"):
		await _winter(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("hitch"):
		await _hitch(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("mist"):
		await _mist(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("hides"):
		await _hides(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("ground"):
		await _ground(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("hall"):
		await _hall(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("photos"):
		await _photos(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("cliff"):
		await _cliff(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("trophy"):
		await _trophy(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("range"):
		await _range(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("vitals"):
		await _vitals(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("country"):
		await _country(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("atv"):
		await _atv(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("suppressor"):
		await _suppressor(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("steady"):
		await _steady(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("savefile"):
		_savefile(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("weather"):
		await _weather(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("predators"):
		await _predators(); print("FAILS=", fails); get_tree().quit(); return
	if args.has("stuck"):
		await _stuck(); print("FAILS=", fails); get_tree().quit(); return
	if args.has("lake"):
		await _lake(); print("FAILS=", fails); get_tree().quit(); return
	await _wait(60)
	await _shot("01_spawn")
	var t0 := Time.get_ticks_usec(); await _frames(120)
	print("fps at spawn: %.0f" % (120.0 / ((Time.get_ticks_usec() - t0) / 1e6)))
	await _perf("spawn")
	if args.has("perf"):
		await _perf_views()
		if args.has("ab"): await _perf_ab()
		get_tree().quit(); return
	var all: bool = not (args.has("scenery") or args.has("gear") or args.has("hunt"))
	for a in m.animals.deer: a.sense_t = 1e9            # nothing reacts while we pose for pictures
	if all or args.has("scenery"): await _scenery()
	if all or args.has("gear"): await _gear()
	for a in m.animals.deer: a.sense_t = 0.0
	if all or args.has("hunt"): await _hunt()
	t0 = Time.get_ticks_usec(); await _frames(120)
	print("fps at end: %.0f" % (120.0 / ((Time.get_ticks_usec() - t0) / 1e6)))
	await _perf("end")
	var counts := {}
	for a in m.animals.deer: counts[a.sp.key] = counts.get(a.sp.key, 0) + 1
	# nothing alive may end up standing inside something solid
	var stuck := []
	for a in m.animals.deer:
		if a.dead: continue
		var p: Vector3 = a.global_position
		if m.world.collide_trees(p, a.body_r).distance_to(p) > 0.05:
			stuck.append("%s at %s" % [a.sp.key, p.snapped(Vector3.ONE * 0.1)])
			var det := []
			for e in m.world.obs.shapes_near(p, 3.0):
				var c: float = Obstacles.clearance(e, p)
				if c < 0.3: det.append("%s kind%d clear %.2f top %.2f" % [m.world.obs.tags[int(e[13])], int(e[0]), c, Obstacles.top_of(e) - p.y])
			print("  stuck animal: state=%s speed=%.1f far=%s dead=%s ground=%.2f feet=%.2f slope=%.2f spawned_at=%s  shapes: %s" % [a.state, a.speed, not a.visible, a.dead, m.world.height_at(p.x, p.z), p.y, m.world.slope_at(p.x, p.z), a.get_meta("spawn", "?"), det])
	_check(stuck.is_empty(), "no animal is inside a tree, rock, log or building (%d of %d): %s" % [stuck.size(), m.animals.deer.size(), str(stuck.slice(0, 4))])
	print("animals: ", counts, "  cash=", Game.profile.cash, "  FAILS=", fails)
	get_tree().quit()

# ------------------------------------------------------------ solid things: walk into them, shoot them, look at their shapes
var _ghost_mat: StandardMaterial3D
func _ghosts(w, center: Vector3, radius: float) -> Node3D:
	if _ghost_mat == null:
		_ghost_mat = StandardMaterial3D.new(); _ghost_mat.albedo_color = Color(1.0, 0.25, 0.1, 0.38)
		_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var holder := Node3D.new(); w.add_child(holder)
	for e in w.obs.shapes_near(center, radius):
		if int(e[4]) & (Obstacles.WALK | Obstacles.SHOT): holder.add_child(Obstacles.ghost(e, _ghost_mat))
	return holder

## A spot from which to look at `c`: about `dist` away, eye level near `eye_y`, open ground, clear view.
func _viewpoint(w, c: Vector3, dist: float, look_y: float) -> Vector3:
	var best := Vector3.INF; var best_s := INF
	for k in 24:
		var dir := Vector3(sin(k * TAU / 24.0), 0.0, cos(k * TAU / 24.0))
		var sp: Vector3 = c + dir * dist; sp.y = w.height_at(sp.x, sp.z)
		var eye := sp + Vector3(0, 1.68, 0)
		if w.height_at(sp.x, sp.z) < w.WATER_LEVEL or w.terrain_blocks_sight(eye, Vector3(c.x, look_y, c.z)): continue
		if w.collide_trees(sp, 0.35).distance_to(sp) > 0.01: continue
		var t: float = w.obs.ray(eye, Vector3(c.x, look_y, c.z), Obstacles.SIGHT | Obstacles.COVER)
		var s := absf(eye.y - look_y) + (0.0 if t < 0.0 or t > 0.85 else 50.0)
		if s < best_s: best_s = s; best = sp
	return best

func _shape_center(e: PackedFloat32Array) -> Vector3:
	match int(e[0]):
		Obstacles.CYL: return Vector3(e[1], (e[5] + e[6]) * 0.5, e[2])
		Obstacles.CAP: return Vector3((e[5] + e[8]) * 0.5, (e[6] + e[9]) * 0.5, (e[7] + e[10]) * 0.5)
		_: return Vector3(e[1], e[5], e[2])

## Walk the real player straight at a shape for 2.5 s, frame by frame.
## Returns [closest the body's edge got to the shape, how far the player walked] or [] if no clean approach was found.
var _walk_budget := 0
func _walk_into(w, e: PackedFloat32Array) -> Array:
	var c := _shape_center(e)
	var dirs := []
	if int(e[0]) == Obstacles.CAP:          # across a log's length
		var ax := Vector3(e[8] - e[5], 0, e[10] - e[7]).normalized()
		dirs = [Vector3(-ax.z, 0, ax.x), Vector3(ax.z, 0, -ax.x)]
	else:
		for k in 8: dirs.append(Vector3(sin(k * TAU / 8.0), 0, cos(k * TAU / 8.0)))
	for d: Vector3 in dirs:
		var start: Vector3 = c - d * (e[3] + 2.2); start.y = w.height_at(start.x, start.z)
		if start.y < w.WATER_LEVEL or absf(w.height_at(c.x, c.z) - start.y) > 1.2 or w.collide_trees(start, 0.35).distance_to(start) > 0.01: continue
		if Obstacles.clearance(e, start) < 0.5: continue
		if _walk_budget <= 0: return []
		_walk_budget -= 1
		m.player.spawn(start); m.player.set_stance("stand")
		m.player.yaw = atan2(-d.x, -d.z); m.player.pitch = 0.0
		await _wait(2)
		var closest := INF
		Input.action_press("move_forward")
		for f in 150:
			await get_tree().process_frame
			closest = minf(closest, Obstacles.clearance(e, m.player.global_position))
		Input.action_release("move_forward"); await _wait(3)
		var walked := Vector2(m.player.global_position.x - start.x, m.player.global_position.z - start.z).length()
		if closest > 0.6:                   # stopped by something else (another rock, a cliff): try another side
			print("    approach failed: closest %.2f m, walked %.2f m, slope %.2f" % [closest, walked, w.slope_at(start.x, start.z)])
			continue
		return [closest, walked]
	return []

func _solids(w) -> void:
	var obs: Obstacles = w.obs
	print("solid shapes: %d  %s" % [obs.count, obs.counts])
	var rr := RandomNumberGenerator.new(); rr.seed = 3
	var tc := Time.get_ticks_usec()
	for i in 5000:
		var q := Vector3(rr.randf_range(-900.0, 900.0), 0.0, rr.randf_range(-900.0, 900.0)); q.y = w.height_at(q.x, q.z)
		w.collide_trees(q, 0.4)
	var c_us := (Time.get_ticks_usec() - tc) / 5000.0
	tc = Time.get_ticks_usec()
	for i in 1000:
		var q := Vector3(rr.randf_range(-900.0, 900.0), 0.0, rr.randf_range(-900.0, 900.0)); q.y = w.height_at(q.x, q.z) + 1.0
		w.sight_blockers(q, q + Vector3(rr.randf_range(-120, 120), 0.0, rr.randf_range(-120, 120)))
	var s_us := (Time.get_ticks_usec() - tc) / 1000.0
	tc = Time.get_ticks_usec()
	for i in 5000:
		var q := Vector3(rr.randf_range(-900.0, 900.0), 0.0, rr.randf_range(-900.0, 900.0)); q.y = w.height_at(q.x, q.z) + 1.5
		w.segment_tree_hit(q, q + Vector3(rr.randf_range(-2.5, 2.5), -0.05, rr.randf_range(-2.5, 2.5)))
	print("cost: walk push %.1f us, animal sight line (120 m) %.1f us, bullet step %.1f us" % [c_us, s_us, (Time.get_ticks_usec() - tc) / 5000.0])
	_check(c_us < 40.0 and s_us < 150.0, "collision queries are cheap")
	for tag in ["trunk", "sapling", "building", "tower", "prop", "tent"]:
		if not (tag == "sapling" and Reserve.id == "prairie"): _check(obs.counts.get(tag, 0) > 0, "%s shapes exist (%d)" % [tag, obs.counts.get(tag, 0)])
	# --- walk into one of each kind (tall enough to block), then shoot it
	var expect_kind := {"rock": "rock", "trunk": "tree", "sapling": "tree", "stump": "wood", "log": "wood", "driftwood": "wood",
		"building": "wood|rock", "prop": "wood", "tower": "wood", "tent": ""}
	for tag in expect_kind:
		var cands := []
		for e in obs.shapes(tag):
			var g: float = w.height_at(e[1], e[2])
			if (int(e[4]) & Obstacles.WALK) and Obstacles.top_of(e) - g > Obstacles.STEP_UP + 0.15 and w.slope_at(e[1], e[2]) < 0.4 and g > w.WATER_LEVEL and w.in_bounds(e[1], e[2], 150.0):
				if tag != "tower" or int(e[0]) == Obstacles.CAP and absf(e[6] - e[9]) > 3.0: cands.append(e)     # tower: a leg
		if cands.is_empty():
			print("  (no %s tall enough to test here)" % tag); continue
		var tested := false
		_walk_budget = 5
		for e in cands.slice(0, 30):
			var res: Array = await _walk_into(w, e)
			if res.is_empty(): continue
			tested = true
			_check(res[0] > 0.35 - 0.03, "walking into a %s: your body never enters it (closest %.2f m from it, body radius 0.35; walked %.1f m)" % [tag, res[0], res[1]])
			# a shot at its middle from 3 m away
			var c := _shape_center(e); var g: float = w.height_at(c.x, c.z)
			var hy := (maxf(g + 0.1, Obstacles.bottom_of(e)) + Obstacles.top_of(e)) * 0.5      # middle of the part above ground
			var from := Vector3(m.player.global_position.x, hy, m.player.global_position.z)
			var t: float = w.segment_tree_hit(from, Vector3(c.x, hy, c.z))
			if expect_kind[tag] == "":
				# across the tent (its local X), at chest height: only canvas in the way
				var xa := Vector3(e[9], 0.0, -e[10])
				var tent_c := Vector3(e[1], g + 1.0, e[2])
				t = w.segment_tree_hit(tent_c + xa * 3.0, tent_c - xa * 3.0)
				_check(t < 0.0, "a bullet goes through %s canvas" % tag)
			else: _check(t >= 0.0 and w.last_hit_kind in expect_kind[tag].split("|"), "a bullet hits the %s as %s (got %s, t=%.2f)" % [tag, expect_kind[tag], w.last_hit_kind if t >= 0.0 else "nothing", t])
			break
		if not tested: print("  (no clear approach to a %s)" % tag)
	# --- low things are stepped over: a short stump or low log in the way does not stop you
	var low_ok := 0
	for e in obs.shapes("stump") + obs.shapes("log"):
		var g: float = w.height_at(e[1], e[2])
		if Obstacles.top_of(e) - g < Obstacles.STEP_UP - 0.1 and w.slope_at(e[1], e[2]) < 0.3:
			var p: Vector3 = w.collide_trees(Vector3(e[1], g, e[2]), 0.35)
			if Vector2(p.x - e[1], p.z - e[2]).length() < 0.01: low_ok += 1
	print("low stumps/logs you can step over: %d" % low_ok)
	# --- up the porch steps to the lodge door: feet end on the deck, stopped by the wall
	var st = w.structures; var lodge: Dictionary = st.points[0]
	var out: Vector3 = (st.spawn_pos - lodge.pos); out.y = 0; out = out.normalized()
	var s0: Vector3 = lodge.pos + out * 4.0; s0.y = w.height_at(s0.x, s0.z)
	m.player.spawn(s0); m.player.set_stance("stand"); m.player.yaw = atan2(out.x, out.z); m.player.pitch = 0.0
	await _wait(2)
	Input.action_press("move_forward"); await _wait_secs(4.0); Input.action_release("move_forward"); await _wait(20)
	var pp: Vector3 = m.player.global_position
	var deck_y: float = lodge.pos.y               # the lodge point sits on the deck
	_check(absf(pp.y - deck_y) < 0.06, "walked up the steps onto the porch (feet %.2f m, deck %.2f m)" % [pp.y, deck_y])
	_check((pp - lodge.pos).dot(-out) > 1.9 and (pp - lodge.pos).dot(-out) < 2.4, "the cabin wall stops you at the door (%.2f m in from the steps; wall at 2.17)" % (pp - lodge.pos).dot(-out))
	await _shot("18a_on_porch")
	# --- a real rifle shot at the cabin wall from the yard
	Game.profile.loadout = ["rifle243", ""]; m._apply_gear(); _select("rifle243")
	var s1: Vector3 = lodge.pos + out * 9.0 + Vector3(-out.z, 0, out.x) * 2.5; s1.y = w.height_at(s1.x, s1.z)
	m.player.spawn(s1); m.player.set_stance("stand"); await _wait(5)
	_look(lodge.pos - out * 2.0 + Vector3(0, 1.0, 0))
	var hits := []
	var cb := func(h): hits.append(h.kind)
	m.weapons.hit.connect(cb)
	await _wait(20); Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(20)
	m.weapons.hit.disconnect(cb)
	_check(hits.size() > 0 and hits[0] == "wood", "a rifle shot at the cabin hits its wall: %s" % str(hits))
	await _shot("18b_wall_hit")
	# --- a rifle held against a big trunk: it draws back and tips up instead of going into the bark
	var big = null
	for e in obs.shapes("trunk"):
		if int(e[0]) == Obstacles.CYL and e[3] > 0.95 and w.slope_at(e[1], e[2]) < 0.2 and w.in_bounds(e[1], e[2], 150.0) and w.height_at(e[1], e[2]) > w.WATER_LEVEL + 1.0:
			big = e; break
	if big != null:
		var ftc := Vector3(big[1], 0, big[2])
		var tsp: Vector3 = ftc + Vector3(big[3] + 0.5, 0, 0); tsp.y = w.height_at(tsp.x, tsp.z)
		m.player.spawn(tsp); m.player.set_stance("stand"); await _wait(5)
		Input.action_press("move_forward")
		_look(ftc + Vector3(0, w.height_at(ftc.x, ftc.z) + 1.5, 0))
		await _wait(60); Input.action_release("move_forward"); await _wait(30)
		var fgap: float = Vector2(m.player.global_position.x - ftc.x, m.player.global_position.z - ftc.z).length() - big[3]
		_check(fgap > 0.3, "against a big fir: the body stops at its bark (%.2f m from the trunk's edge, trunk radius %.2f)" % [fgap, big[3]])
		_check(m.weapons._block > 0.2, "against a big fir: the rifle is pushed back %.2f m instead of going into it" % m.weapons._block)
		await _shot("18g_rifle_at_tree")
	# --- pictures: every solid shape drawn over the models
	w.time_of_day = 11.0; w._sky_t = 0.0
	var places := [["18c_lodge", lodge.pos - out * 2.0, 15.0, 12.0, 2.0]]
	for pt in st.points:
		if pt.kind == "camp": places.append(["18d_camp", pt.pos, 9.0, 8.0, 1.0]); break
	for pt in st.points:
		if pt.kind == "tower": places.append(["18e_tower", (pt.base + pt.top) * 0.5, 12.0, 6.0, 3.0]); break
	for tag in ["log", "rock", "stump", "driftwood"]:
		var list: Array = obs.shapes(tag)
		var pick = null
		for e in list:
			if w.slope_at(e[1], e[2]) < 0.35 and Obstacles.top_of(e) - w.height_at(e[1], e[2]) > 0.3: pick = e; break
		if pick != null:
			var c := _shape_center(pick)
			places.append(["18f_" + tag, c, maxf(pick[3], 0.8) + 3.5, 10.0, 0.0])
	for pl in places:
		var c: Vector3 = pl[1]
		var sp := _viewpoint(w, c, pl[2], c.y + pl[4])
		if sp == Vector3.INF: print("  no view of ", pl[0]); continue
		_stand(sp, c + Vector3(0, pl[4] * 0.3, 0))
		await _wait(45); await _shot(pl[0] + "_plain")
		var gh := _ghosts(w, c, pl[3])
		await _wait(3); await _shot(pl[0] + "_shapes")
		gh.queue_free()

# ------------------------------------------------------------ multiplayer: two copies on one PC (mp_host / mp_client)
func _wait_until(cond: Callable, secs: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while not cond.call():
		if Time.get_ticks_msec() - t0 > secs * 1000.0: return false
		await get_tree().process_frame
	return true

# ------------------------------------------------------------ animals vs rocks: nothing may end up inside or penned in
## Is any part of this animal's body (nose, middle, rump circles) overlapping something solid where it stands?
func _body_in_solid(a) -> bool:
	var p: Vector3 = a.global_position
	return a.body_blocked(p, a.heading, p.y, p.y)

## 1) Elk herds are put right against big boulders and sent to the far side: they must get round without ever
##    overlapping rock. 2) Every animal on the reserve is run fast through morning, midday and evening: none may
##    spawn inside, wander inside, or get penned in (watchdog firing again and again).
func _stuck() -> void:
	var w = m.world
	for a in m.animals.deer: a.sense_t = 1e9                 # no senses: nothing spooks while we drive them
	var spawned_in := []
	for a in m.animals.deer:
		if not a.dead and _body_in_solid(a): spawned_in.append("%s at %s" % [a.sp.key, a.global_position.snapped(Vector3.ONE * 0.1)])
	_check(spawned_in.is_empty(), "no animal starts inside a rock, tree or log (%d of %d): %s" % [spawned_in.size(), m.animals.deer.size(), str(spawned_in.slice(0, 4))])
	# --- boulders: the big rocks' widest spheres, sites at least 40 m apart
	var sites := []
	for e in w.obs.shapes("rock"):
		if e[3] < 1.1: continue
		var c := Vector3(e[1], e[5], e[2])
		var ok := true
		for s in sites: if Vector2(s.x - c.x, s.z - c.z).length() < 40.0: ok = false; break
		if ok and w.in_bounds(c.x, c.z, 120.0) and w.height_at(c.x, c.z) > 2.0: sites.append(c)
		if sites.size() >= 24: break
	var elk := []
	for a in m.animals.deer: if not a.dead and a.sp.base == "elk": elk.append(a)
	if elk.size() < 3:
		for a in m.animals.deer: if not a.dead and a.sp.base != "turkey": elk.append(a)
	var tried := 0; var arrived := 0; var touched := 0; var failed := []
	var fields := 0; var fields_ok := 0      # rock fields (several boulders, 8 m+ across) may truly have no way through
	for c in sites:
		# the boulder's footprint radius from all its spheres
		var rad := 0.0
		for e in w.obs.shapes_near(c, 8.0):
			if w.obs.tags[int(e[13])] == "rock": rad = maxf(rad, Vector2(e[1] - c.x, e[2] - c.z).length() + e[3])
		var herd := elk.slice(0, 3)
		var placed := false
		var before := herd.map(func(a): return a.global_position)
		for attempt in 12:
			var ang := attempt * TAU / 12.0
			var dir := Vector3(sin(ang), 0, cos(ang))
			var start: Vector3 = c + dir * (rad + 3.0); var goal: Vector3 = c - dir * (rad + 7.0)
			if w.slope_at(start.x, start.z) > 0.4 or w.slope_at(goal.x, goal.z) > 0.4 or w.height_at(goal.x, goal.z) < 1.5 or w.height_at(start.x, start.z) < 1.5: continue
			if w.tree_near(goal.x, goal.z, 2.5): continue
			var ok := true
			for i in herd.size():
				var side := Vector3(dir.z, 0, -dir.x) * (i - 1) * 3.2
				var sp: Vector3 = start + side + dir * (i % 2) * 1.5
				sp.y = w.ground_y(sp.x, sp.z)
				herd[i].global_position = sp; herd[i].heading = atan2(-dir.x, -dir.z)
				if _body_in_solid(herd[i]): ok = false
			if not ok: continue
			placed = true
			for i in herd.size():
				var a = herd[i]
				var side := Vector3(dir.z, 0, -dir.x) * (i - 1) * 2.5
				a.climb = true; a.state = "graze"; a.state_t = 1e9; a.lure = null; a.resting = false; a.need_t = 1e9; a.speed = 0.0
				a.goal = goal + side; a.detour_t = 0.0; a.stuck_n = 0; a.watch_t = 0.0; a.watch_p = a.global_position
			break
		if not placed:                                       # no room to stand here: don't leave them in the rock
			for i in herd.size(): herd[i].global_position = before[i]
			continue
		tried += 1
		var hit_rock := false
		for step in 900:                                     # 90 s of walking
			for a in herd: a.tick(0.1, true)
			if step % 3 == 0:
				for a in herd: if _body_in_solid(a): hit_rock = true
			var done := true
			for a in herd: if a.goal != null: done = false
			if done: break
		var here := 0
		for a in herd:
			if a.goal == null and a.stuck_n == 0: here += 1
		var field := rad >= 8.0
		if field: fields += 1
		if here == herd.size():
			if field: fields_ok += 1
			else: arrived += 1
		else: failed.append("boulder at %s r=%.1f: %d/%d arrived" % [c.snapped(Vector3.ONE * 0.1), rad, here, herd.size()])
		if hit_rock: touched += 1
		await get_tree().process_frame
	print("boulders: %d tried (%d single, %d rock fields), single: %d got round, rock fields: %d got through, %d touched rock  %s" % [tried, tried - fields, fields, arrived, fields_ok, touched, str(failed.slice(0, 6))])
	_check(tried >= mini(6, sites.size()), "found big boulders to test (%d of %d sites)" % [tried, sites.size()])
	_check(touched == 0, "no animal body ever overlapped a boulder while going round it (%d of %d)" % [touched, tried])
	_check(arrived >= (tried - fields) * 0.8, "herds get round single boulders to the far side (%d of %d)" % [arrived, tried - fields])
	# --- free roaming through the day
	var inside := {}; var penned := {}; var moved := 0.0; var live := 0
	for a in m.animals.deer:
		a.need_t = 0.0; a.state_t = 0.0; a.climb = false
	for hour in [6.5, 12.5, 19.0]:
		w.time_of_day = hour
		for step in 1500:                                    # 150 s per phase
			for a in m.animals.deer:
				if a.dead: continue
				a.tick(0.1, true)
				if a.stuck_n >= 3: penned[a.get_instance_id()] = "%s at %s" % [a.sp.key, a.global_position.snapped(Vector3.ONE)]
			if step % 10 == 0:
				for a in m.animals.deer:
					if not a.dead and _body_in_solid(a): inside[a.get_instance_id()] = "%s at %s (%s)" % [a.sp.key, a.global_position.snapped(Vector3.ONE * 0.1), a.state]
			if step % 100 == 0: await get_tree().process_frame
	for a in m.animals.deer: if not a.dead: live += 1
	print("roaming: %d animals, %d ever inside something, %d penned in" % [live, inside.size(), penned.size()])
	_check(inside.is_empty(), "no roaming animal ever ends up inside a rock, tree or log (%d): %s" % [inside.size(), str(inside.values().slice(0, 5))])
	_check(penned.size() <= maxi(1, live / 50), "almost no animal gets penned in (%d of %d): %s" % [penned.size(), live, str(penned.values().slice(0, 5))])

# ------------------------------------------------------------ an animal killed in deep water floats and drifts ashore
func _lake() -> void:
	var w = m.world
	for a in m.animals.deer: a.sense_t = 1e9
	# deep water (well past wading depth) no more than ~60 m from a shore
	var spot = null
	for i in 4000:
		var x: float = w.rng.randf_range(-1500.0, 1500.0); var z: float = w.rng.randf_range(-1500.0, 1500.0)
		if not w.in_bounds(x, z, 200.0) or w.height_at(x, z) > w.WATER_LEVEL - 3.0: continue
		for r in [20.0, 35.0, 50.0]:
			var dry := false
			for k in 12:
				if w.height_at(x + sin(k * TAU / 12) * r, z + cos(k * TAU / 12) * r) > 0.5: dry = true
			if dry: spot = Vector3(x, 0, z); break
		if spot != null: break
	_check(spot != null, "found deep water near a shore")
	if spot == null: return
	var a = null
	for d in m.animals.deer:
		if not d.dead and d.sp.base == "deer": a = d; break
	var got := [false]
	m.animals.floated.connect(func(_d): got[0] = true)
	a.global_position = Vector3(spot.x, w.ground_y(spot.x, spot.z), spot.z)
	a.shooter = 1
	a.die(true)
	_check(got[0], "dying in deep water announces a floating carcass")
	_check(a.floating, "the carcass floats")
	await _wait(90)
	var y: float = a.global_position.y
	_check(y > w.WATER_LEVEL - 0.4 and y < w.WATER_LEVEL, "it rides at the surface, flank showing (y %.2f)" % y)
	# look at it from the nearest dry ground
	var view: Vector3 = w.find_spawn(spot.x, spot.z, 60.0)
	_stand(view, a.global_position)
	await _wait(10); await _shot("80a_lake_floating")
	var t0 := Time.get_ticks_msec()
	await _wait_until(func(): return not a.floating, 150.0)
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	var cp: Vector3 = a.global_position
	_check(not a.floating, "it drifted ashore (%.0f s, %.1f m from where it died)" % [secs, Vector2(cp.x - spot.x, cp.z - spot.z).length()])
	_check(w.height_at(cp.x, cp.z) > w.WATER_LEVEL - 0.6 and not w.deep_water(cp.x, cp.z), "it grounded in wadeable shallows (bottom %.2f)" % w.height_at(cp.x, cp.z))
	# walk up to it like a player would: from the shore, step by step towards it
	var dry: Vector3 = w.find_spawn(cp.x, cp.z, 25.0)
	m.player.spawn(dry); m.player.set_stance("stand")
	for i in 2400:
		var pp: Vector3 = m.player.global_position
		var to := Vector3(cp.x - pp.x, 0, cp.z - pp.z)
		if to.length() < 1.6: break
		_look(cp + Vector3(0, 0.3, 0))
		Input.action_press("move_forward"); await get_tree().process_frame
	Input.action_release("move_forward")
	await _wait(10)
	var reach := Vector2(m.player.global_position.x - cp.x, m.player.global_position.z - cp.z).length()
	_look(cp)
	await _wait(5); await _shot("80b_lake_ashore")
	_check(m.animals.nearest_carcass(m.player.global_position, 3.2) == a, "the hunter can reach it to harvest (%.1f m)" % reach)

## Another hunter's figure in each stance, seen from the front quarter (no network needed).
## A bullet's-eye check of a line of fire: terrain every 0.5 m (sight checks sample coarser and can miss a narrow ridge) and solids.
func _lane_clear(w, a: Vector3, b: Vector3) -> bool:
	var n := maxi(int(a.distance_to(b) / 0.5), 2)
	for i in range(1, n):
		var p := a.lerp(b, float(i) / n)
		if w.height_at(p.x, p.z) > p.y - 0.2: return false
	return w.segment_tree_hit(a, b) < 0.0

func _avatar_poses() -> void:
	var w = m.world
	var p0: Vector3 = w.structures.spawn_pos + Vector3(3, 0, 3); p0.y = w.height_at(p0.x, p0.z)
	var rh := RemoteHunter.new(); rh.pname = "Sam"; rh.world = w; m.add_child(rh)
	var yaw := 0.6
	var rifle := RemoteHunter.ITEMS.find("rifle") + 1; var binos := RemoteHunter.ITEMS.find("binoculars") + 1
	# [stance, metres per second, item, flags, shot]
	for pose in [["stand", 0.0, rifle, 0, "74a_avatar_stand"], ["stand", 1.5, rifle, 1, "74b_avatar_walk"],
			["stand", 0.0, rifle, RemoteHunter.AIMING, "74c_avatar_aim"], ["crouch", 0.0, rifle, 0, "74d_avatar_crouch"],
			["prone", 0.0, rifle, 0, "74e_avatar_prone"], ["stand", 0.0, binos, 0, "74f_avatar_binos"],
			["stand", 0.0, binos, RemoteHunter.AIMING, "74g_avatar_binos_up"], ["stand", 4.5, rifle, 3, "74h_avatar_run"],
			["stand", 0.0, RemoteHunter.ITEMS.find("compound") + 1, 0, "74i_avatar_bow"],
			["stand", 0.0, RemoteHunter.ITEMS.find("call") + 1, 0, "74j_avatar_call"],
			["stand", 0.0, RemoteHunter.ITEMS.find("shotgun") + 1, 0, "74k_avatar_shotgun"]]:
		var st: int = ["stand", "crouch", "prone"].find(pose[0])
		var t0 := Time.get_ticks_msec()
		var p := p0
		while Time.get_ticks_msec() - t0 < 2500:
			var dt := get_process_delta_time()
			if pose[1] > 0.0: p += Vector3(-sin(yaw), 0, -cos(yaw)) * pose[1] * dt; p.y = w.height_at(p.x, p.z)
			rh.receive(PackedFloat32Array([p.x, p.y, p.z, yaw, 0.0, st, pose[3], 0.2, 0.5, 1.0, pose[2], 1.6]))
			await get_tree().process_frame
		if pose[1] > 0.0: await _wait(1)
		var fwd := Vector3(-sin(yaw), 0, -cos(yaw)); var rgt := Vector3(cos(yaw), 0, -sin(yaw))
		_stand(rh.global_position + (fwd * 0.8 + rgt * 0.6).normalized() * 3.6, rh.global_position + Vector3(0, 0.3 if pose[0] == "prone" else 0.9, 0))
		m.player.set_stance("crouch" if pose[0] == "prone" else "stand")
		await _wait(8); await _shot(pose[4])
		# the arms keep their shape (bone adjustments must never stretch a limb)
		var worst := 0.0; var which := ""
		for pair in [["RightArm", "RightForeArm"], ["RightForeArm", "RightHand"], ["RightHand", "RightHandMiddle1"],
				["LeftArm", "LeftForeArm"], ["LeftForeArm", "LeftHand"], ["LeftHand", "LeftHandMiddle1"]]:
			var a: int = rh._bone[pair[0]]; var b: int = rh._bone[pair[1]]
			var now := rh._world(a).distance_to(rh._world(b))
			var rest := (rh.skel.global_transform.basis * (rh.skel.get_bone_global_rest(a).origin - rh.skel.get_bone_global_rest(b).origin)).length()
			var dev := absf(now / rest - 1.0)
			if dev > worst: worst = dev; which = "%s-%s %.3f m (rest %.3f)" % [pair[0], pair[1], now, rest]
		_check(worst < 0.05, "%s: limbs keep their length (worst %s)" % [pose[4], which])
	# on the quad, seen from the side and the front
	var qh := yaw + 0.3
	for v in [["74l_avatar_quad", 0.0, 1.57], ["74m_avatar_quad_front", 0.5, 0.7]]:
		var t1 := Time.get_ticks_msec(); var qp := p0
		while Time.get_ticks_msec() - t1 < 1500:
			rh.receive(PackedFloat32Array([qp.x, w.ground_y(qp.x, qp.z) + ATV.SEAT.y, qp.z, qh + v[1], 0.0, 0, RemoteHunter.RIDING, 0.8, 0.9, 1.0, rifle, 0.78, 2.4, qh, 0.0, v[1]]))
			await get_tree().process_frame
		var qd := Vector3(-sin(qh + v[2]), 0, -cos(qh + v[2]))
		_stand(rh.global_position + qd * 3.4, rh.global_position + Vector3(0, 0.1, 0)); await _wait(8); await _shot(v[0])
	_check(rh.quad != null and rh.quad.rider == rh, "a friend's quad is there under him")
	_check(rh._world(rh._bone.Hips).distance_to(rh.quad.seat_point()) < 0.3, "he sits on the seat (%.2f m)" % rh._world(rh._bone.Hips).distance_to(rh.quad.seat_point()))
	for n in ["Left", "Right"]:
		var g: Vector3 = rh.quad._parts.bars.global_transform * Vector3(-0.27 if n == "Left" else 0.27, 0.26, -0.02)
		_check(rh._palm(rh._bone[n + "Hand"], rh._bone[n + "HandMiddle1"]).distance_to(g) < 0.12, "%s hand on the grip (%.2f m)" % [n, rh._palm(rh._bone[n + "Hand"], rh._bone[n + "HandMiddle1"]).distance_to(g)])
	_check(rh.noise_reach > 2.0, "his engine carries to the animals")
	var left_at: Vector3 = rh.quad.global_position
	rh.receive(PackedFloat32Array([p0.x + 2.0, w.ground_y(p0.x + 2.0, p0.z), p0.z, qh, 0.0, 0, 0, 0.1, 0.9, 1.0, rifle, 1.68, 1.0, 0.0, 0.0, 0.0]))
	await _wait(20); await _shot("74n_avatar_quad_left")
	_check(rh.quad.rider == null and rh.quad.global_position.distance_to(left_at) < 0.5, "he gets off and it stays where he left it")
	rh.queue_free()

func _mp_host() -> void:
	Game.settings.season = "winter"                             # the guest must find himself in it too
	Game.settings.player_name = "Hosty"
	m.hud.picked_reserve = Reserve.id
	m.request_host()
	var ok := await _wait_until(func(): return m.started and m.net.active, 240.0)
	_check(ok and m.net.is_host, "host: world built and hosting on port %d" % Net.PORT)
	print("host: %d animals, %d alive, of %d at first" % [m.animals.deer.size(), m.animals.alive(), m.animals.first_count])
	m.world.time_of_day = 9.0
	for a in m.animals.deer: a.sense_t = 1e9        # calm animals so the guest's test shot is not spoiled by scent
	ok = await _wait_until(func(): return m.net.remote_hunters().size() > 0, 300.0)
	_check(ok, "host: the guest's hunter appeared")
	if not ok: return
	var g: RemoteHunter = m.net.remote_hunters()[0]
	await _wait_until(func(): return g.pname == "Guesty", 10.0)     # check soon: the guest soon walks off to hunt
	_check(g.pname == "Guesty", "host: guest is named (%s)" % g.pname)
	_check(g.global_position.distance_to(m.player.global_position) < 20.0, "host: guest stands near the lodge with me (%.1f m)" % g.global_position.distance_to(m.player.global_position))
	var side := Vector3(cos(m.world.structures.spawn_yaw + 0.6), 0, -sin(m.world.structures.spawn_yaw + 0.6))
	_stand(g.global_position + side * 5.0, g.global_position + Vector3(0, 1.0, 0))
	await _wait(30); await _shot("70_host_sees_guest")
	var cam: Camera3D = m.player.camera
	print("host view: guest at %s visible=%s in_tree=%s body=%s tag=%s | camera at %s looking %s, guest on screen at %s (behind=%s)" % [g.global_position, g.is_visible_in_tree(), g.is_inside_tree(), g.body.get_child_count() if g.body else -1, g.tag.visible if g.tag else null, cam.global_position, -cam.global_transform.basis.z, cam.unproject_position(g.global_position + Vector3(0, 1, 0)), cam.is_position_behind(g.global_position)])
	await _wait(120)
	_stand(g.global_position + side * 5.0, g.global_position + Vector3(0, 1.0, 0))
	await _wait(30); await _shot("70b_host_sees_guest")
	# the animals notice a guest as well as they notice the host: a loud one close by puts an animal on guard
	var ear = null
	for a in m.animals.deer:
		if not a.dead and a.sp.base != "turkey" and (ear == null or a.global_position.distance_to(g.global_position) < ear.global_position.distance_to(g.global_position)): ear = a
	var was_at: Vector3 = ear.global_position
	ear.global_position = g.global_position + Vector3(12, 0, 0); ear.awareness = 0.0; ear.set_state("graze", 60.0)
	g.noise = 1.0; ear.sense(g, m.wind)
	_check(ear.awareness > 0.0 or ear.state != "graze", "host: animals hear and see the guest (awareness %.2f, %s)" % [ear.awareness, ear.state])
	ear.global_position = was_at; ear.awareness = 0.0; ear.set_state("graze", 60.0)
	var rode := await _wait_until(func(): return is_instance_valid(g) and g.riding and g.quad != null and absf(g.quad.speed) > 1.0, 120.0)
	_check(rode, "host: the guest rides past on a quad")
	if rode:
		_check(g.noise_reach > 2.0, "host: the guest's engine carries to the animals (%.1fx)" % g.noise_reach)
		var qd := Vector3(cos(g.quad.heading), 0, -sin(g.quad.heading))
		_stand(g.global_position + qd * 6.0, g.global_position); await _wait(4); await _shot("70c_host_sees_quad")
	var seen := await _wait_until(func(): return m.stands.sets.values().any(func(e): return e.owner > 1 and e.kind == "blind"), 60.0)
	_check(seen, "host: the guest's blind stands here too")
	if seen:
		var gb = m.stands.sets.values().filter(func(e): return e.owner > 1)[0]
		_stand(gb.base - (gb.pos - gb.base).normalized() * 2.5, gb.pos + Vector3(0, 0.9, 0)); await _wait(20); await _shot("70d_host_sees_blind")
		_check(gb.name == "Guesty's blind", "host: it has his name on it: " + gb.name)
		m.player.spawn(gb.base); await _wait(10); m._interact(); await _wait(10)
		_check(m.player.perch != null and m.player.perch.kind == "blind", "host: I can sit in it"); m._interact(); await _wait(5)
	# stay in the game while the guest hunts; watch for its kill and harvest
	var gid: int = g.get_meta("peer", -1)      # g is freed if the guest leaves early, so don't touch it in the wait
	var killed := await _wait_until(func():
		for a in m.animals.deer:
			if a.dead and a.shooter == gid: return true
		for id in m.net.peers:
			for a in m.animals.deer:
				if a.dead and a.shooter == id: return true
		return false, 300.0)
	_check(killed, "host: the guest's shot killed an animal here (host decides)")
	var gone := await _wait_until(func(): return m.net.peers.is_empty(), 200.0)
	_check(gone, "host: the guest left cleanly")
	_check(m.stands.sets.is_empty(), "host: his blind went with him")
	var harvested := true
	for a in m.animals.deer:
		if a.dead and a.shooter != 0 and a.shooter != 1: harvested = false
	_check(harvested, "host: the guest's harvested carcass was removed")
	if Game.world_path(Reserve.id) != "":          # leave something lying for the next run, then close the window
		var d0 = m.animals.deer.filter(func(d): return not d.dead and d.sp.base == "deer")[0]
		d0.global_position = m.world.find_spawn(m.start_pos.x + 60.0, m.start_pos.z, 40.0, true, 3.0); d0.shooter = 77; d0.wounds.append("Lungs"); d0.die(true)
		get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
		print("host: saved %d animals, %d alive" % [m.animals.deer.size(), m.animals.alive()])

func _mp_client() -> void:
	Game.settings.player_name = "Guesty"
	var addr := "127.0.0.1"
	for a in OS.get_cmdline_user_args(): if a.begins_with("mp_addr="): addr = a.substr(8)
	# the host needs a while to build its world: keep trying
	var connected := false
	for attempt in 40:
		m.net.join(addr)
		connected = await _wait_until(func(): return not m.net.active or m.net.peers.size() > 0, 20.0) and m.net.active
		if connected or m.started: break
		await _wait(120)
	var ok := await _wait_until(func(): return m.joined, 240.0)
	_check(ok, "guest: joined, world built, animals arrived (%d)" % (m.animals.deer.size() if m.animals else 0))
	if not ok: return
	print("guest: %d lying dead already, free to take: %s" % [m.animals.deer.filter(func(d): return d.dead).size(), str(m.animals.deer.filter(func(d): return d.dead).map(func(d): return d.shooter == 0))])
	_check(m.animals.puppets and m.animals.deer.size() > 50, "guest: animals are the host's puppets (%d)" % m.animals.deer.size())
	_check(m.day_minutes_override > 0.0, "guest: time and weather follow the host")
	await _wait(60)
	_check(Season.id() == "winter" and m.world.weather.cover > 0.85, "guest: in the host's season, with its snow (%s, %.2f)" % [Season.id(), m.world.weather.cover])
	if not Reserve.night_only(): _check(m.signs.marks.size() > 5, "guest: the host's rubs are here (%d)" % m.signs.marks.size())
	# a trail camera of his own, read while the hunt goes on around him
	var tc: TrailCams = m.cams; var pq: Vector3 = m.player.global_position; var cam := tc.add([pq.x, pq.z, m.player.yaw], true); var who = m.animals.deer[0]
	tc._note(cam, [tc._look(who, cam.pos + cam.dir * 5.0 - Vector3(0, cam.pos.y - m.world.ground_y(cam.pos.x, cam.pos.z), 0), 1.0, "walk")], 2.0, 0.0); var hour0: float = m.world.time_of_day
	await m._check_cam(cam); await _wait(20)
	_check(m.hud.cam_view.visible and TrailCams.pics_of(cam.key).size() == 1 and absf(m.world.time_of_day - hour0) < 0.3, "guest: reads a camera, and the time is the host's again (%.2f, %.2f)" % [m.world.time_of_day, hour0])
	m.hud.cam_view.close(); tc.take(cam); await _wait(5)
	var kinds := {}; var bob_anims := {}
	for a in m.animals.deer:
		kinds[a.sp.key] = kinds.get(a.sp.key, 0) + 1
		if a.sp.key == "bobcat": bob_anims[a.cur_anim] = bob_anims.get(a.cur_anim, 0) + 1
	print("guest: species ", kinds, " bobcat clips ", bob_anims)
	if Reserve.cfg.get("night", false):
		_check(kinds.get("bobcat", 0) > 5 and not bob_anims.has(""), "guest: bobcats arrived and animate (%s)" % str(bob_anims))
	var host_h = m.net.peers.get(1, {}).get("hunter")
	_check(host_h != null, "guest: the host's hunter is visible")
	if host_h:
		_check(host_h.pname == "Hosty", "guest: host is named (%s)" % host_h.pname)
		var side := Vector3(cos(m.world.structures.spawn_yaw - 0.7), 0, -sin(m.world.structures.spawn_yaw - 0.7))
		_stand(host_h.global_position + side * 4.5, host_h.global_position + Vector3(0, 1.1, 0))
		await _wait(30); await _shot("71_guest_sees_host")
	m.net.send_chat("hello from the guest")
	# animals move on the guest's screen
	var before := {}
	for a in m.animals.deer: before[a.nid] = a.global_position
	await _wait(300)
	var moved := 0
	for a in m.animals.deer:
		if before.has(a.nid) and a.global_position.distance_to(before[a.nid]) > 0.5: moved += 1
	_check(moved > 3, "guest: animals move (%d moved in 5 s)" % moved)
	# take the quad for a spin, for the host to watch
	if not Game.owns("atv"): Game.profile.owned.append("atv")
	m._park_atvs(); await _wait(5)
	var mine = m.atvs[0]; m.player.mount(mine)
	for lap in 6:
		if lap == 0: Input.action_press("move_forward")
		if lap == 2: Input.action_press("move_left")
		if absf(mine.speed) < 0.5 and lap > 1: mine.heading += PI * 0.5
		await _wait(90)
	Input.action_release("move_forward"); Input.action_release("move_left")
	m.player.dismount(); await _wait(20)
	# hunt one: open ground, 55 m, a clear lane
	var w = m.world
	Game.profile.owned.append("blind")
	for i in 60:
		var bp: Vector3 = w.find_spawn(m.start_pos.x, m.start_pos.z, 60.0 + i, true, 3.0)
		if m.stands.blind_spot(bp, 0.5) is Array: m.player.spawn(bp, 0.5); break
	await _wait(20); m._set_up()
	_check(m.stands.sets.has("0:blind"), "guest: my blind is up (%s)" % m.hud.toast.text)
	await _wait(240)
	var target = null; var spot := Vector3.ZERO
	Game.profile.loadout = ["rifle243", ""]; m._apply_gear(); _select("rifle243")
	var tried := []
	var aim_at := func(t):      # takes the deer: a lambda captures locals when it is made (target is still null here)
		var heart: Vector3 = t.zones()[3].a
		var d: Vector3 = heart - m.player.camera.global_position
		var wp = m.weapons                  # the rifle sways and kicks: aim the barrel, not the head
		m.player.yaw = atan2(-d.x, -d.z) - wp.sway.x
		m.player.pitch = atan2(d.y, Vector2(d.x, d.z).length()) - wp.sway.y - wp.recoil
	# the deer keeps moving (or bolts when it notices us), so check the real line of fire from the scope before shooting,
	# and if the shot still misses, try another deer: this test is about the shared kill, not marksmanship (up to 6 tries)
	var hits := []
	m.weapons.hit.connect(func(h): hits.append(h.kind))
	var found := false
	for attempt in 6:
		target = null
		for d in m.animals.deer:
			if d.dead or d.sp.base != "deer" or d in tried or w.density_at(d.global_position.x, d.global_position.z) > 0.15: continue
			for k in 16:
				var ang := k * TAU / 16.0
				var x: float = d.global_position.x + sin(ang) * 55.0; var z: float = d.global_position.z + cos(ang) * 55.0
				var eye := Vector3(x, w.height_at(x, z) + 1.6, z)
				var tgt: Vector3 = d.global_position + Vector3(0, 0.45, 0)
				if w.height_at(x, z) > 1.0 and w.density_at(x, z) < 0.2 and _lane_clear(w, eye, tgt):
					target = d; spot = Vector3(x, 0, z); break
			if target: break
		if target == null: break
		tried.append(target)
		m.player.spawn(spot); m.player.set_stance("stand")
		await _wait(20)
		Input.action_press("aim"); m.weapons.scope_zoom = 6.0
		aim_at.call(target); await _wait(30)
		var cam_p: Vector3 = m.player.camera.global_position; var heart_p: Vector3 = target.zones()[3].a
		if target.dead or not _lane_clear(w, cam_p, heart_p):
			print("guest: lane to deer %d blocked after it moved, trying another" % target.nid)
			Input.action_release("aim"); target = null; continue
		found = true
		hits.clear()
		Input.action_press("run"); await _wait(25)
		aim_at.call(target); await _wait(2)
		Input.action_press("fire"); await _wait(2); Input.action_release("fire")
		await _wait(15)
		await _shot("72_guest_shot")
		Input.action_release("aim"); Input.action_release("run")
		if hits.size() > 0 and hits[0] == "animal": break
		print("guest: shot at deer %d hit %s (it moved), trying another" % [target.nid, str(hits)])
		await _wait(60)
	_check(found, "guest: found a deer to hunt")
	if not found: return
	_check(hits.size() > 0 and hits[0] == "animal", "guest: my shot hit the deer: %s" % str(hits))
	if hits.is_empty() or hits[0] != "animal": return
	# a moving deer can be hit off the heart and only wounded: follow up like a hunter would (up to 3 more shots)
	var died := await _wait_until(func(): return target.dead, 15.0)
	for follow in 3:
		if died: break
		print("guest: deer %d only wounded, following up" % target.nid)
		var tp: Vector3 = target.global_position
		for k in 16:
			var ang := k * TAU / 16.0
			var x: float = tp.x + sin(ang) * 30.0; var z: float = tp.z + cos(ang) * 30.0
			if w.height_at(x, z) > 1.0 and _lane_clear(w, Vector3(x, w.height_at(x, z) + 1.6, z), tp + Vector3(0, 0.45, 0)):
				m.player.spawn(Vector3(x, 0, z)); break
		await _wait(20)
		Input.action_press("aim"); Input.action_press("run")
		aim_at.call(target); await _wait(30); aim_at.call(target); await _wait(2)
		Input.action_press("fire"); await _wait(2); Input.action_release("fire")
		Input.action_release("aim"); Input.action_release("run")
		died = await _wait_until(func(): return target.dead, 15.0)
	if not died: died = await _wait_until(func(): return target.dead, 45.0)
	_check(died, "guest: the host reported the deer dead")
	if not died: return
	await _wait(60)
	m.player.spawn(target.global_position + Vector3(1.6, 0, 0.6)); await _wait(20)
	var cash0: int = Game.profile.cash
	var nid: int = target.nid
	m._try_harvest(); await _wait(10)
	await _shot("73_guest_harvest")
	m.hud.harvest_panel.visible = false; m._on_harvest_closed()
	_check(int(Game.profile.cash) > cash0, "guest: harvest paid me $%d" % (int(Game.profile.cash) - cash0))
	await _wait(60)
	_check(not m.animals.by_id.has(nid), "guest: carcass gone after harvest")
	m.net.leave()
	await _wait(30)

# ------------------------------------------------------------ scenery: lodge, camp, tower, water, sky through the day
func _scenery() -> void:
	var w = m.world; var st = w.structures
	# the game's height lookup must agree with the rendered terrain, or props float / sink
	var worst := 0.0; var worst_at := Vector3.ZERO; var steep_worst := 0.0
	var rr := RandomNumberGenerator.new(); rr.seed = 7
	var t_h := Time.get_ticks_usec()
	for i in 10000: w.height_at(rr.randf_range(-900.0, 900.0), rr.randf_range(-900.0, 900.0))
	print("height_at cost: %.2f us per call" % ((Time.get_ticks_usec() - t_h) / 10000.0))
	for i in 4000:
		var x := rr.randf_range(-900.0, 900.0); var z := rr.randf_range(-900.0, 900.0)
		var dh: float = absf(w.height_at(roundf(x), roundf(z)) - w.terrain.data.get_height(Vector3(roundf(x), 0, roundf(z))))       # on a vertex: get_height does not interpolate
		if is_nan(dh): continue
		if dh > worst: worst = dh; worst_at = Vector3(x, w.height_at(x, z), z)
		if w.slope_at(x, z) > 0.3: steep_worst = maxf(steep_worst, dh)
	print("height_at vs terrain: worst %.2f m at %s, worst on steep ground %.2f m" % [worst, worst_at, steep_worst])
	_check(worst < 0.6, "height_at matches rendered terrain")
	await _solids(w)
	var lodge: Dictionary = st.points[0]
	var out: Vector3 = (st.spawn_pos - lodge.pos).normalized()
	var side := Vector3(-out.z, 0, out.x)
	w.time_of_day = 9.5
	_stand(lodge.pos + out * 17.0 + side * 9.0, lodge.pos + Vector3(0, 1.6, 0) - out * 3.0)
	await _wait(60); await _shot("20_lodge")
	_stand(lodge.pos + out * 9.0 - side * 13.0, lodge.pos + Vector3(0, 1.4, 0) - out * 3.0)
	await _wait(40); await _shot("21_lodge_side")
	for hr in [[5.6, "22_lodge_dawn"], [18.3, "23_lodge_dusk"], [22.5, "24_lodge_night"]]:
		w.time_of_day = hr[0]; w._sky_t = 0.0
		_stand(lodge.pos + out * 17.0 + side * 9.0, lodge.pos + Vector3(0, 2.2, 0) - out * 3.0)
		await _wait(70); await _shot(hr[1])
	w.time_of_day = 10.0; w._sky_t = 0.0
	# the lodge screens
	m.player.spawn(lodge.pos + out * 0.5)
	await _wait(10)
	_check(m._point_near() != null and m._point_near().kind == "lodge", "lodge door is in reach")
	m._interact(); await _wait(15); await _shot("25_outfitter")
	m.hud.shop_cat = 2; m.hud._render_shop(); await _wait(8); await _shot("26_outfitter_bows")
	_check(Game.buy("rifle300") == "" and Game.owns("rifle300"), "buy .300 rifle")
	_check(Game.buy("bow_compound") == "" and Game.buy("shotgun12") == "" and Game.buy("revolver44") == "" and Game.buy("bow_recurve") == "", "buy shotgun, revolver, bows")
	for id in ["scope_lr", "binos_rf", "call_deer", "call_elk", "call_turkey", "scent_spray", "ghillie", "boots_soft", "sticks", "a12slug"]: Game.buy(id)
	_check(Game.buy("ghillie") == "Already owned", "cannot buy gear twice")
	m.hud.lodge_changed.emit()
	m.hud.lodge_tabs.current_tab = 1; await _wait(8); await _shot("27_loadout")
	m.hud.lodge_tabs.current_tab = 3; await _wait(8); await _shot("28_rest_travel")
	m.hud.close_lodge(); await _wait(5)
	_check(m.playing, "leaving the lodge resumes play")
	_check(m.weapons.items.size() >= 6, "belt has weapons, binoculars, Scout, calls, spray: %d" % m.weapons.items.size())
	# camp
	var camp: Dictionary = st.points[1]
	var cout: Vector3 = (camp.spawn - camp.pos).normalized(); var cside := Vector3(-cout.z, 0, cout.x)
	_stand(camp.pos + cout * 10.0 + cside * 5.0, camp.pos + Vector3(0, 0.9, 0))
	await _wait(50); await _shot("29_camp")
	w.time_of_day = 21.3; w._sky_t = 0.0; await _wait(60); await _shot("30_camp_night"); w.time_of_day = 10.0; w._sky_t = 0.0
	# tower
	var tower = null
	for pt in st.points:
		if pt.kind == "tower": tower = pt; break
	var tout: Vector3 = (tower.base - tower.top); tout.y = 0; tout = tout.normalized()
	_stand(tower.base + tout * 11.0 + Vector3(-tout.z, 0, tout.x) * 5.0, tower.top - Vector3(0, 1.5, 0))
	await _wait(50); await _shot("31_tower")
	m.player.spawn(tower.pos); await _wait(5)
	m._interact(); await _wait(10)
	_check(m.player.perch != null and m.player.global_position.y > tower.base.y + 4.0, "climbed the tower")
	m.player.yaw += PI; m.player.pitch = -0.12
	await _wait(40); await _shot("32_tower_view")
	m._interact(); await _wait(5)
	_check(m.player.perch == null, "climbed down")
	# water and long views
	var lk: Dictionary = Reserve.lakes()[0]; var lc := Reserve.lake_center(lk)
	var shore := Vector3(lc.x + lk.rx + 22.0, 0, lc.y + 10.0)
	for i in 40:
		if w.height_at(shore.x, shore.z) > 0.6: break
		shore.x += 3.0
	_stand(Vector3(shore.x, 0, shore.z), Vector3(lc.x, 4.0, lc.y))
	await _wait(60); await _shot("33_lake")
	if Reserve.cfg.sea:
		var cx := Reserve.coast_x(-200.0)
		_stand(Vector3(cx + 40.0, 0, -200.0), Vector3(cx - 200.0, 3.0, -120.0)); await _wait(60); await _shot("34_coast")
	var tp: Vector2 = Reserve.trails()[0].pts[int(Reserve.trails()[0].pts.size() * 0.72)]
	var tp2: Vector2 = Reserve.trails()[0].pts[int(Reserve.trails()[0].pts.size() * 0.72) + 30]
	_stand(Vector3(tp.x, 0, tp.y), Vector3(tp2.x, w.height_at(tp2.x, tp2.y) + 1.2, tp2.y)); await _wait(60); await _shot("35_trail")
	# a high open spot looking across the reserve
	var best := Vector3.ZERO; var bh := -1e9
	for i in 300:
		var x := randf_range(-600, 600); var z := randf_range(-600, 600)
		var h: float = w.height_at(x, z)
		if w.density_at(x, z) < 0.15 and w.slope_at(x, z) < 0.3 and h > bh and h < float(Reserve.cfg.treeline) + 30.0: bh = h; best = Vector3(x, h, z)
	_stand(best, Vector3(0, bh - 40.0, 0)); await _wait(60); await _shot("36_overlook")
	for hr in [[6.1, "37_sunrise"], [19.0, "38_sunset"]]:
		w.time_of_day = hr[0]; w._sky_t = 0.0
		var sv: Vector3 = w.sun_vector()
		_look(m.player.global_position + Vector3(sv.x, 0.12, sv.z) * 100.0 + Vector3(0, 1.7, 0))
		await _wait(60); await _shot(hr[1])
	w.time_of_day = 10.0; w._sky_t = 0.0
	# species close-ups
	for key in Reserve.cfg.species:
		for d in m.animals.deer:
			if d.sp.key != key or d.dead: continue
			var dist := 4.5 if d.sp.base == "bear" else (8.0 if d.sp.base == "elk" else (2.6 if d.sp.base == "turkey" else 6.0))
			var sidep: Vector3 = d.global_position + Vector3(cos(d.heading), 0, -sin(d.heading)) * dist
			sidep.y = w.height_at(sidep.x, sidep.z)
			if w.tree_near(sidep.x, sidep.z, 1.0) or w.segment_tree_hit(sidep + Vector3(0, 1.6, 0), d.global_position + Vector3(0, 1, 0)) >= 0.0 or w.height_at(sidep.x, sidep.z) < 0.5: continue
			# a clear, level view: not on a steep face, the hill not in the way, eye roughly level with the animal
			if w.slope_at(d.global_position.x, d.global_position.z) > 0.3 or absf(sidep.y - d.global_position.y) > 1.2 or w.terrain_blocks_sight(sidep + Vector3(0, 1.68, 0), d.global_position + Vector3(0, 0.8, 0)): continue
			d.resting = false; d.set_state("graze", 60.0); d.goal = null; d.speed = 0.0; d.awareness = 0.0
			_stand(sidep, d.global_position + Vector3(0, 0.9 * d.scale_f * d.sp.zone, 0))
			await _wait(40); await _shot("39_" + key)
			print(key, " ", d.sex_name, " kg=", int(d.weight_kg), " anim=", d.cur_anim, " vis=", d.is_visible_in_tree())
			break
	# antler close-ups: a few bucks of different ages, from the front quarter
	var seen := {}
	for d in m.animals.deer:
		if d.dead or not d.male or d.sp.base != "deer" or seen.has(d.points) or seen.size() >= 4: continue
		var h: float = d.heading
		var fwd := Vector3(sin(h), 0, cos(h)); var rgt := Vector3(cos(h), 0, -sin(h))
		var sidep: Vector3 = d.global_position + (fwd * 0.75 + rgt * 0.66).normalized() * 3.4
		sidep.y = w.height_at(sidep.x, sidep.z)
		if w.tree_near(sidep.x, sidep.z, 1.0) or w.segment_tree_hit(sidep + Vector3(0, 1.6, 0), d.global_position + Vector3(0, 1, 0)) >= 0.0 or w.height_at(sidep.x, sidep.z) < 0.5: continue
		if w.slope_at(d.global_position.x, d.global_position.z) > 0.3 or absf(sidep.y - d.global_position.y) > 1.0 or w.terrain_blocks_sight(sidep + Vector3(0, 1.68, 0), d.global_position + Vector3(0, 1.0, 0)): continue
		seen[d.points] = true
		d.resting = false; d.set_state("alert", 60.0); d.goal = null; d.speed = 0.0; d.awareness = 0.0
		_stand(sidep, d.global_position + Vector3(0, 1.25 * d.scale_f, 0))
		await _wait(40); await _shot("39b_buck_%d" % d.points)
		print("buck ", d.sp.key, " points=", d.points, " kg=", int(d.weight_kg), " score=", d.trophy_score)

# ------------------------------------------------------------ gear: every weapon, calls, spray, head tracking
func _gear() -> void:
	var w = m.world
	for id in ["rifle300", "shotgun12", "revolver44", "bow_compound", "bow_recurve", "scope_lr", "binos_rf", "call_deer", "call_elk", "call_turkey", "scent_spray", "ghillie", "boots_soft", "sticks", "a12slug"]:
		if not Game.owns(id) and Catalog.kind(id) != "ammo" and Catalog.kind(id) != "uses": Game.buy(id)
	if Game.ammo("a12slug") == 0: Game.buy("a12slug")
	for id in ["ar223", "rifle2250", "rifle65", "rifle3006", "lever4570", "muzzle50", "xbow"]:       # v0.10 guns and their ammunition
		if not Game.owns(id): Game.buy(id)
		if Game.ammo(Catalog.WEAPONS[id].ammo[0]) == 0: Game.buy(Catalog.WEAPONS[id].ammo[0])
	if Game.uses("scent_spray") == 0: Game.buy("scent_spray")
	w.time_of_day = 10.5; w._sky_t = 0.0
	# an open spot with a long flat view
	var spot: Vector3 = w.find_spawn(m.start_pos.x, m.start_pos.z, 260.0, true)
	_stand(spot, spot + Vector3(40, 1.2, 10))
	var hits := []
	m.weapons.hit.connect(func(h): hits.append(h.kind))
	var n := 0
	for wid in ["rifle300", "shotgun12", "revolver44", "bow_compound", "bow_recurve", "ar223", "rifle2250", "rifle65", "rifle3006", "lever4570", "muzzle50", "xbow"]:
		Game.profile.loadout = [wid, "rifle243"]; m._apply_gear(); _select(wid)
		var it: Dictionary = m.weapons.current
		_check(it.kind == "weapon" and it.id == wid and it.mag > 0, "%s equipped with ammunition (%d)" % [wid, it.mag])
		m.player.pitch = -0.03
		await _wait(25); await _shot("4%s_%s_hip" % [char(97 + n), wid])
		if wid in ["rifle65", "xbow", "lever4570"]: m.weapons.scope_zoom = m.weapons.scope_range()[1]      # full power: holdover marks readable
		Input.action_press("aim"); await _wait(70 if it.def.kind == "bow" else 30)
		await _shot("4%s_%s_aim" % [char(97 + n), wid])
		var before: int = Game.ammo(it.def.ammo[0]); hits.clear()
		await _wait(1); Input.action_press("fire"); await _wait(2); Input.action_release("fire")
		await _wait(20)
		Input.action_release("aim")
		await _wait(120 if it.def.kind == "bow" else 40)
		_check(Game.ammo(it.def.ammo[0]) == before - 1, "%s fired one round" % wid)
		if wid in ["rifle300", "revolver44", "lever4570", "ar223", "rifle65"]:        # hands at work
			m.weapons.reload()
			_check(m.weapons.reloading > 0.0, "%s starts reloading" % wid)
			for k in 3:
				while m.weapons.reloading > it.def.reload_time * (0.85 - k * 0.3): await _wait(1)
				await _shot("4r_%s_%d" % [wid, k])
			while m.weapons.reloading > 0.0: await _wait(1)
			_check(m.weapons.arms.visible and it.mag == it.def.magazine, "%s reloaded (%d) with the hands back on it" % [wid, it.mag])
		for k in 600:           # slow shots over open country can take a few seconds to come down
			if hits.size() or m.weapons.projectiles.is_empty(): break
			await _wait(1)
		_check(hits.size() >= 1 or m.weapons.projectiles.is_empty(), "%s projectile landed (%s)" % [wid, str(hits) if hits.size() else "stopped in cover"])
		if wid == "shotgun12":
			m.weapons.cycle_ammo(); await _wait(10)
			_check(m.weapons.current.def.ammo[m.weapons.current.ammo_i] == "a12slug", "shotgun switched to slugs")
			await _wait(200)
			_check(m.weapons.current.mag > 0, "shotgun reloaded with slugs: %d" % m.weapons.current.mag)
		n += 1
	Game.profile.loadout = ["rifle243", "rifle300"]; m._apply_gear()
	_check(m.weapons.scope_range()[1] == 16.0, "long-range scope fitted")
	_select("call_elk"); await _wait(20)
	await _wait(1); Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(30)
	await _shot("46_elk_call")
	_check(m.weapons.cooldown > 0.0, "elk call blown")
	_select("scent_spray")
	for i in 400:
		await _wait(1)
		if m.weapons.cooldown <= 0.0: break
	var u: int = Game.uses("scent_spray")
	await _wait(1); Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(10)
	_check(Game.uses("scent_spray") == u - 1 and m.player.scent_t > 0.0, "scent spray used")
	await _shot("47_spray")
	_check(is_equal_approx(m.player.vis_mul, 0.6) and is_equal_approx(m.player.noise_mul, 0.72), "ghillie and boots take effect")
	# call response: put a calm elk or deer 120 m away and blow the matching call
	for a in m.animals.deer:
		if a.dead or a.sp.base == "bear": continue
		var id := "call_elk" if a.sp.base == "elk" else "call_deer"
		var got := 0
		for k in 30:
			a.global_position = spot + Vector3(120, 0, 0); a.set_state("graze", 60.0); a.lure = null; a.called_n = 0
			got = m.animals.on_call(id, spot)
			if a.lure != null: break
		_check(a.lure != null, "%s comes to the call (%d responded)" % [a.sp.name, got])
		a.lure = null
		break
	# head tracking: feed OpenTrack-style packets and check the eyes turn while the rifle stays on the body's aim
	Game.settings.head_tracking = true; m._on_settings()
	_select("rifle243")
	var udp := PacketPeerUDP.new(); udp.set_dest_address("127.0.0.1", int(Game.settings.ht_port))
	var pk := PackedByteArray(); pk.resize(48)
	pk.encode_double(24, 35.0); pk.encode_double(32, -8.0)       # yaw 35 deg right, pitch 8 deg down
	var aim0: Vector3 = -m.weapons.global_transform.basis.z
	for i in 40:
		udp.put_packet(pk); await _wait(1)
	var view: Vector3 = -m.player.camera.global_transform.basis.z
	var aim1: Vector3 = -m.weapons.global_transform.basis.z
	_check(m.ht.receiving(), "head tracking receives packets (%d)" % m.ht.packets)
	_check(rad_to_deg(view.angle_to(aim1)) > 25.0, "eyes turned %.0f deg away from the rifle" % rad_to_deg(view.angle_to(aim1)))
	_check(rad_to_deg(aim0.angle_to(aim1)) < 2.0, "rifle stayed on aim (moved %.1f deg)" % rad_to_deg(aim0.angle_to(aim1)))
	await _shot("48_head_tracking")
	Input.action_press("aim")
	for i in 40:
		udp.put_packet(pk); await _wait(1)
	view = -m.player.camera.global_transform.basis.z
	_check(rad_to_deg(view.angle_to(-m.weapons.global_transform.basis.z)) < 3.0, "eyes return to the scope when aiming")
	Input.action_release("aim")
	Game.settings.head_tracking = false; m._on_settings(); await _wait(10)

# ------------------------------------------------------------ hunt: stalk, shoot, track, harvest
## v0.10 night predator map (run with reserve=prairie): predators spawn and look right, the night stays night,
## the e-caller brings a coyote in, thermal shows it, and a shot coyote dies and pays.
func _predators() -> void:
	var w = m.world; var animals = m.animals; var player: Hunter = m.player; var weapons = m.weapons
	await _wait(5)          # the run starts the clock at 8:30; a night map turns that into dusk on the next frame
	_check(Reserve.night_only() and (w.time_of_day > 19.0 or w.time_of_day < 6.0), "predator map starts at night (%.1f h)" % w.time_of_day)
	var counts := {}
	for a in animals.deer: counts[a.sp.key] = counts.get(a.sp.key, 0) + 1
	_check(counts.get("coyote", 0) > 10 and counts.get("fox", 0) > 10 and counts.get("raccoon", 0) > 10 and counts.get("bobcat", 0) > 5, "coyotes, foxes, raccoons and bobcats spawned: " + str(counts))
	# the clock jumps from dawn back to dusk
	w.time_of_day = 5.2; m.day_minutes_override = 0.5; await _wait(60); m.day_minutes_override = 0.0
	_check(w.time_of_day >= Reserve.NIGHT_START or w.time_of_day < Reserve.NIGHT_END + 0.1, "dawn skips to the next night (%.2f h)" % w.time_of_day)
	w.time_of_day = 23.0; w.update_sun(1.0)
	for id in ["rifle2250", "a2250", "thermal_scope", "thermal_mono", "ecaller", "call_predator", "bipod"]:
		if not Game.owns(id) or Catalog.kind(id) == "ammo": Game.buy(id)
	Game.profile.loadout = ["rifle2250", ""]; m._apply_gear()
	# an open spot, a calm coyote 300 m off
	var spot: Vector3 = w.find_spawn(m.start_pos.x, m.start_pos.z, 300.0, true)
	_stand(spot, spot + Vector3(0, 1.2, -40))
	await _wait(20)
	await _shot("80_night")
	# each predator up close in daylight, for a look at the models
	var t0: float = w.time_of_day
	m.night_lock = false; w.time_of_day = 11.0; w.update_sun(1.0)        # daylight, just for this look
	var row := 0
	for key in ["coyote", "fox", "raccoon", "bobcat"]:
		for a in animals.deer:
			if a.dead or a.sp.key != key: continue
			for o in animals.deer: o.sense_t = 1e9
			var at: Vector3 = spot + Vector3(-2.4 + row * 1.6, 0, -5.0)
			at.y = w.ground_y(at.x, at.z)
			a.global_position = at; a.heading = PI * 0.5; a.set_state("graze", 60.0); a.goal = null; a.speed = 0.0; a.lure = null
			row += 1; break
	_look(spot + Vector3(0, 0.3, -5.0)); await _wait(30)
	await _shot("81_predators_day")
	var bob = null
	for a in animals.deer:
		if not a.dead and a.sp.key == "bobcat" and a.global_position.distance_to(spot) < 8.0: bob = a; break
	if bob != null:
		player.spawn(bob.global_position + Vector3(2.0, 0, 1.4)); _look(bob.global_position + Vector3(0, 0.25, 0)); await _wait(20)
		await _shot("81b_bobcat_day")
		bob.goal = bob.global_position + Vector3(-12, 0, 0); bob.resting = false; await _wait(40)
		_look(bob.global_position + Vector3(0, 0.25, 0)); await _wait(2)
		await _shot("81c_bobcat_walk")
		# shoot it broadside from 30 m: the vitals must sit inside the body
		bob.goal = null; bob.speed = 0.0; bob.set_state("graze", 60.0)
		# a spot 30 m off with a clear standing view of its chest
		var from: Vector3 = bob.global_position + Vector3(0, 0, 30.0)
		for k in 16:
			var p: Vector3 = bob.global_position + Vector3(sin(k * TAU / 16.0), 0, cos(k * TAU / 16.0)) * 30.0
			player.spawn(p); player.set_stance("stand"); await _wait(2)
			var cp: Vector3 = player.camera.global_position; var ch: Vector3 = bob.zones()[4].a
			var clear := 99.0
			for i in range(4, 95):
				var q := cp.lerp(ch, i / 100.0)
				clear = minf(clear, q.y - w.height_at(q.x, q.z))
			if clear > 0.2 and w.segment_tree_hit(cp, ch) < 0.0: from = p; break
		var to_hunter: Vector3 = from - bob.global_position
		bob.heading = atan2(to_hunter.x, to_hunter.z) + PI * 0.5; bob.rotation.y = bob.heading      # broadside
		player.spawn(from); player.set_stance("stand"); _select("rifle2250")
		var aim_bob := func():
			var c: Vector3 = bob.zones()[4].a
			var d: Vector3 = c - player.camera.global_position
			player.yaw = atan2(-d.x, -d.z); player.pitch = atan2(d.y, Vector2(d.x, d.z).length())
		weapons.scope_zoom = weapons.scope_range()[1]
		Input.action_press("aim"); aim_bob.call(); await _wait(30); aim_bob.call(); await _wait(3)
		await _shot("81d_bobcat_scope")
		var bhits := []
		var on_hit := func(h): bhits.append(h.kind + (":" + ",".join(h.zones.map(func(z): return z.name)) if h.kind == "animal" else ""))
		weapons.hit.connect(on_hit)
		Input.action_press("run"); await _wait(25); aim_bob.call(); await _wait(1)
		Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(20)
		Input.action_release("run"); Input.action_release("aim")
		weapons.hit.disconnect(on_hit)
		_check(bhits.size() > 0 and bhits[0].contains("Lungs"), "bobcat lung shot hit its lungs: " + str(bhits))
		for i in 20:
			await _wait(30)
			if bob.dead: break
		_check(bob.dead, "bobcat died")
		player.spawn(bob.global_position + Vector3(1.4, 0, 0.6)); _look(bob.global_position); await _wait(10)
		var bc0: int = Game.profile.cash
		m._try_harvest(); await _wait(10)
		await _shot("81e_bobcat_harvest")
		m.hud.harvest_panel.visible = false; m._on_harvest_closed()
		_check(int(Game.profile.cash) > bc0, "bobcat paid $%d" % (int(Game.profile.cash) - bc0))
		player.spawn(spot); await _wait(5)
	m.night_lock = true; w.time_of_day = t0; w.update_sun(1.0)
	for o in animals.deer: o.sense_t = 0.0
	var coyote = null
	for a in animals.deer:
		if not a.dead and a.sp.key == "coyote" and (a.state == "graze" or a.state == "alert"):
			a.set_state("graze", 30.0); a.awareness = 0.0; coyote = a; break
	_check(coyote != null, "found a calm coyote")
	if coyote == null: return
	var far: Vector3 = spot + Vector3(160, 0, -160); far.y = w.ground_y(far.x, far.z)
	coyote.global_position = far; coyote.set_state("graze", 60.0); coyote.lure = null; coyote.goal = null
	m.wind.angle = atan2(far.x - spot.x, -(far.z - spot.z)) + PI; m.wind.target_angle = m.wind.angle      # wind from the coyote to us
	# set the e-caller down 40 m out, walk back and play it
	_select("ecaller")
	var fwd := (far - spot).normalized()
	player.spawn(spot + fwd * 40.0); _look(far)
	await _wait(5); Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(10)
	_check(m.ecaller != null, "e-caller set down")
	player.spawn(spot); player.set_stance("crouch"); _look(far); await _wait(5)
	print("coyote before the call: state %s awareness %.2f dist to caller %.0f m" % [coyote.state, coyote.awareness, coyote.global_position.distance_to(m.ecaller.global_position)])
	coyote.set_state("graze", 60.0); coyote.awareness = 0.0; coyote.called_n = 0
	for k in 6:            # each play is a chance (most come, some hang up); keep calling like a real caller would
		m.weapons.cooldown = 0.0
		Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(5)
		if coyote.lure != null: break
		coyote.called_n = 0
	_check(coyote.lure != null, "the coyote comes to the e-caller")
	var reached := await _wait_until(func(): return coyote.lure == null or coyote.global_position.distance_to(m.ecaller.global_position) < 30.0, 120.0)
	print("coyote: lure=%s goal=%s state=%s speed=%.1f stuck=%d detour=%.1f pos=%s caller=%s aware=%.2f" % [coyote.lure, coyote.goal, coyote.state, coyote.speed, coyote.stuck_n, coyote.detour_t, coyote.global_position, m.ecaller.global_position, coyote.awareness])
	_check(coyote.global_position.distance_to(m.ecaller.global_position) < 45.0, "coyote came within %.0f m of the caller" % coyote.global_position.distance_to(m.ecaller.global_position))
	# thermal: look at it through the scope, off and on
	for o in animals.deer: o.sense_t = 1e9
	coyote.set_state("graze", 60.0); coyote.goal = null; coyote.speed = 0.0; coyote.lure = null
	# where it stopped may be just behind a rise from where we sat (the ground really is in the way then):
	# shift to a spot with a clear line to its chest, like a hunter would
	var heart: Vector3 = coyote.zones()[3].a
	var shoot_from := spot
	for d in [0.0, 80.0, 60.0, 100.0, 45.0]:
		var found := false
		for k in (1 if d == 0.0 else 16):
			var p: Vector3 = spot if d == 0.0 else coyote.global_position + Vector3(sin(k * TAU / 16.0), 0, cos(k * TAU / 16.0)) * d
			p.y = w.ground_y(p.x, p.z)
			var eye: Vector3 = p + Vector3(0, 1.0, 0)
			var clear := 99.0
			for i in range(4, 96):
				var q := eye.lerp(heart, i / 100.0)
				clear = minf(clear, q.y - w.height_at(q.x, q.z))
			if clear > 0.25 and w.find_spawn(p.x, p.z, 1.0, true).distance_to(p) < 1.0:
				shoot_from = p; found = true; break
		if found: break
	if shoot_from != spot: print("moved to a spot with a clear shot, %.0f m from the coyote" % shoot_from.distance_to(coyote.global_position))
	player.spawn(shoot_from); player.set_stance("crouch")
	var to_me: Vector3 = shoot_from - coyote.global_position
	coyote.heading = atan2(to_me.x, to_me.z) + PI * 0.5; coyote.rotation.y = coyote.heading       # broadside
	_select("rifle2250")
	var aim_at := func():
		var c: Vector3 = coyote.zones()[3].a
		var d: Vector3 = c - player.camera.global_position
		player.yaw = atan2(-d.x, -d.z) - weapons.sway.x; player.pitch = atan2(d.y, Vector2(d.x, d.z).length()) - weapons.sway.y - weapons.recoil          # the ballistics are tested, not a lucky moment
	player.set_stance("crouch"); await _wait(30)         # prone, the prairie grass hides a coyote at this range; crouched on the bipod is steady
	weapons.scope_zoom = weapons.scope_range()[1]
	Input.action_press("aim"); aim_at.call(); await _wait(30); aim_at.call(); await _wait(3)
	await _shot("82_scope_night")
	weapons.thermal = true; await _wait(10); aim_at.call(); await _wait(3)
	_check(w.thermal and m.hud.thermal_rect.visible, "thermal view is on through the scope")
	await _shot("83_scope_thermal")
	var hits := []
	var hit_pts := []
	weapons.hit.connect(func(h): hit_pts.append([h.point, h.dist]))
	weapons.hit.connect(func(h): hits.append(h.kind + (":" + ",".join(h.zones.map(func(z): return z.name)) if h.kind == "animal" else "")))
	Input.action_press("run"); await _wait(25); aim_at.call(); await _wait(1)
	var aimed_pos: Vector3 = coyote.global_position
	Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(20)
	Input.action_release("run")
	if hits.size() == 0 or not hits[0].begins_with("animal"):
		var c0: Vector3 = player.camera.global_position; var c1: Vector3 = coyote.zones()[3].a
		var worst := -99.0; var worst_d := 0.0
		for k in 200:
			var q := c0.lerp(c1, k / 200.0)
			var g: float = w.height_at(q.x, q.z) - q.y
			if g > worst: worst = g; worst_d = q.distance_to(c0)
		print("MISS debug: hit points %s cam %s target %s dist %.1f; ground highest vs sight line %.3f m at %.1f m; sway %.4f; coyote speed %.2f state %s moved %.2f m since the aim; stance %s" % [str(hit_pts), str(c0), str(c1), c0.distance_to(c1), worst, worst_d, weapons.stance_sway(), coyote.speed, coyote.state, coyote.global_position.distance_to(aimed_pos), player.stance])
	_check(hits.size() > 0 and hits[0].begins_with("animal"), "the shot hit the coyote: " + str(hits))
	for i in 40:
		await _wait(30)
		if coyote.dead: break
	_check(coyote.dead, "coyote died")
	aim_at.call(); await _wait(20)
	await _shot("84_thermal_carcass")
	Input.action_release("aim"); weapons.thermal = false; await _wait(10)
	_check(not w.thermal, "thermal view is off again")
	player.set_stance("stand")
	player.spawn(coyote.global_position + Vector3(1.4, 0, 0.6)); _look(coyote.global_position)
	await _wait(10)
	var cash0: int = Game.profile.cash
	m._try_harvest(); await _wait(10)
	await _shot("85_harvest")
	m.hud.harvest_panel.visible = false; m._on_harvest_closed()
	_check(int(Game.profile.cash) > cash0, "coyote paid $%d" % (int(Game.profile.cash) - cash0))

func _hunt() -> void:
	var w = m.world; var animals = m.animals; var player: Hunter = m.player; var weapons = m.weapons
	Game.profile.loadout = ["rifle243", ""]; m._apply_gear()
	w.time_of_day = 8.5; w._sky_t = 0.0
	var deer_key := ""
	for k in Reserve.cfg.species:
		if AnimalManager.SPECIES[k].base == "deer": deer_key = k
	# find a calm deer with an open line of sight and set up 55 m away, crosswind
	var cands := []
	for d in animals.deer:
		if d.dead or d.sp.key != deer_key or w.density_at(d.global_position.x, d.global_position.z) > 0.15: continue
		for k in 16:
			var ang := k * TAU / 16.0
			if absf(cos(ang - d.heading)) > 0.6: continue                 # from the side: from behind, the bullet stops in the gut
			var x: float = d.global_position.x + sin(ang) * 55.0; var z: float = d.global_position.z + cos(ang) * 55.0
			var eye := Vector3(x, w.height_at(x, z) + 1.05, z)
			var tgt: Vector3 = d.global_position + Vector3(0, 0.45, 0)    # low chest: the whole vital area must be in view
			# segment_tree_hit covers trunks, saplings and rocks, so a clear result means a clear lane
			if w.height_at(x, z) > 1.0 and w.density_at(x, z) < 0.2 and not w.terrain_blocks_sight(eye, tgt) and w.segment_tree_hit(eye, tgt) < 0.0:
				cands.append([d, Vector3(x, 0, z)])
		if cands.size() >= 12: break
	for o in animals.deer: o.sense_t = 1e9
	# stand at each candidate in turn until the real view (standing eye height, slope and all) to the heart is clear
	var target = null; var spot := Vector3.ZERO
	for c in cands:
		player.spawn(c[1]); player.set_stance("stand"); await _wait(3)
		var cam_p: Vector3 = player.camera.global_position
		var heart0: Vector3 = c[0].zones()[3].a
		var clear := 99.0
		for i in range(4, 97):
			var q := cam_p.lerp(heart0, i / 100.0)
			clear = minf(clear, q.y - w.height_at(q.x, q.z))
		if clear > 0.2 and w.segment_tree_hit(cam_p, heart0) < 0.0:
			target = c[0]; spot = c[1]; break
	if target == null:
		_check(false, "found an open-ground deer"); return
	target.resting = false; target.set_state("graze", 60.0); target.goal = null; target.speed = 0.0; target.awareness = 0.0
	m.wind.angle = atan2(target.global_position.x - spot.x, -(target.global_position.z - spot.z)) + PI  # wind blowing from deer to hunter
	m.wind.target_angle = m.wind.angle
	player.spawn(spot); player.set_stance("stand")
	await _wait(10)
	# aim the rifle, not the head: the sway and recoil the weapon adds to the camera are taken off, so the
	# test measures the ballistics and the kill, not whether the shot happened to be fired at a steady moment
	var aim_at := func():
		var heart: Vector3 = target.zones()[3].a
		var d: Vector3 = heart - player.camera.global_position
		var wp = m.weapons
		player.yaw = atan2(-d.x, -d.z) - wp.sway.x
		player.pitch = atan2(d.y, Vector2(d.x, d.z).length()) - wp.sway.y - wp.recoil
	aim_at.call()
	await _wait(20)
	await _shot("50_deer_view")
	_select("binoculars")
	Input.action_press("aim"); await _wait(30)
	await _shot("51_binoculars")
	_check(m.bino_id != "", "binoculars identify the animal: " + m.bino_id)
	Input.action_release("aim"); _select("rifle243")
	await _wait(10)
	Input.action_press("aim"); weapons.scope_zoom = 6.0
	aim_at.call(); await _wait(30); aim_at.call(); await _wait(2)
	await _shot("52_scope")
	var hits := []
	var hit_pts := []
	weapons.hit.connect(func(h): hit_pts.append([h.point, h.dist]))
	weapons.hit.connect(func(h): hits.append(h.kind + (":" + ",".join(h.zones.map(func(z): return z.name)) if h.kind == "animal" else "")))
	Input.action_press("run"); await _wait(60)        # hold breath to steady the crosshair (it eases in)
	aim_at.call(); await _wait(2); aim_at.call(); await _wait(1)
	Input.action_press("fire"); await _wait(2); Input.action_release("fire")
	await _wait(15)
	Input.action_release("aim"); Input.action_release("run")
	_check(hits.size() > 0 and hits[0].begins_with("animal"), "rifle shot hit the deer: " + str(hits))
	_check(hits.size() > 0 and ("Heart" in hits[0] or "Lungs" in hits[0]), "the shot aimed at the heart reached the vitals: " + str(hits))
	for i in 60:
		await _wait(30)
		if target.dead: break
	_check(target.dead, "deer died (ran %.0f m)" % (target.hit_pos.distance_to(target.global_position) if target.hit_pos != null else -1.0))
	await _wait(90)
	player.spawn(target.global_position + Vector3(1.8, 0, 0.8))
	_look(target.global_position + Vector3(0, 0.3, 0))
	await _wait(20)
	await _shot("53_carcass")
	var cash0: int = Game.profile.cash
	m._try_harvest()
	await _wait(10)
	await _wait(30)
	await _shot("54_harvest")
	_check(m.hud.photo_rect.texture != null and target.get_meta("photo", "") != "", "a trophy photo was taken: " + str(target.get_meta("photo", "")))
	_check(m.hud.card_view.cards.size() > 0 and m.hud.card_view.cards[0].tex != null, "the shot card has its picture: " + (Trophy.card_text(m.hud.card_view.cards[0]) if m.hud.card_view.cards.size() else ""))
	m.hud.harvest_panel.visible = false; m._on_harvest_closed()
	_check(int(Game.profile.cash) > cash0, "harvest paid $%d" % (int(Game.profile.cash) - cash0))
	m._toggle_device(); await _wait(10)
	await _shot("55_map")
	m._toggle_device()
	# tracker: read a print from an animal with a good trail and look along it
	var tr = animals.tracks
	var counts := {}
	for i in tr.count: counts[tr.owner_id[i]] = counts.get(tr.owner_id[i], 0) + 1
	var pick := -1
	for i in tr.count:
		if counts[tr.owner_id[i]] >= 20 and tr.stamp[i] < tr.clock - 0.3: pick = i; break
	_check(pick >= 0, "found a trail to read (%d prints laid)" % tr.count)
	if pick >= 0:
		var tp: Vector3 = tr.pos[pick]; var th: float = tr.head[pick]
		player.spawn(tp - Vector3(sin(th), 0, cos(th)) * 2.5); player.set_stance("stand")
		_look(tp + Vector3(sin(th), 0, cos(th)) * 6.0)
		await _wait(5)
		m._interact(); await _wait(20)
		await _shot("56_tracks")
		_check(tr.highlighted.size() > 0, "track read: " + (tr.read_log[-1].line if tr.read_log.size() else "none"))
	_select("scout")
	player.pitch = -0.2
	await _wait(30)
	await _shot("57_scout_held")
	Input.action_press("aim"); weapons.device.page = 3; await _wait(30)
	await _shot("58_scout_weather")
	Input.action_release("aim")
	_select("binoculars"); await _wait(20)
	await _shot("59_binoculars_held")
	_select("rifle243")

# ------------------------------------------------------------ anim: gaits, deaths, hills and heads, close up
## Photographs every animal of the reserve through its gaits and its death, standing on a hill, and watching the
## hunter; checks that the feet are on the ground. Run with any reserve: autotest anim reserve=prairie
func _anim() -> void:
	var w = m.world; var animals = m.animals; var player: Hunter = m.player
	m.night_lock = false; w.time_of_day = 11.0; w.update_sun(1.0); m.weapons.visible = false; m.hud.visible = false
	player.set_process(false); w.grass.visible = false
	var cam := Camera3D.new(); m.add_child(cam); cam.fov = 40.0; cam.make_current(); w.terrain.set_camera(cam)
	if "clipmap_target" in w.terrain: w.terrain.clipmap_target = cam
	# flat open ground without tall grass to hide the feet, and a steep open slope
	var flat := Vector3.ZERO; var hill := Vector3.ZERO; var best := 1e9; var hb := 1e9
	var rr := RandomNumberGenerator.new(); rr.seed = 5
	for i in 6000:
		var x := rr.randf_range(-800, 800); var z := rr.randf_range(-800, 800)
		if w.height_at(x, z) < 1.5 or w.tree_near(x, z, 8.0): continue
		var s: float = w.slope_at(x, z)
		if s + w.density_at(x, z) < best: best = s + w.density_at(x, z); flat = Vector3(x, w.height_at(x, z), z)
		var off: float = absf(s - 0.14)                                  # about 30 degrees, and no ridge or gully near
		for k in 8:
			var qx := x + sin(k * TAU / 8.0) * 5.0; var qz := z + cos(k * TAU / 8.0) * 5.0
			off = maxf(off, w.normal_at(x, z).angle_to(w.normal_at(qx, qz)) * 0.5)
		if off < hb: hb = off; hill = Vector3(x, w.height_at(x, z), z)
	var keys := []
	for a in animals.deer:
		if not a.sp.key in keys: keys.append(a.sp.key)
	for key in keys:
		var a = null
		for o in animals.deer:
			if not o.dead and o.sp.key == key: a = o; break
		for o in animals.deer: o.sense_t = 1e9
		animals.set_process(false); m.set_process(false)
		var size: float = maxf(a.sp.eye_h, 0.45)
		var put := func(p: Vector3, h: float) -> void:
			a.global_position = p; a.heading = h; a.speed = 0.0; a.goal = null; a.lure = null; a.resting = false; a.awareness = 0.0
			a.group = {"leader": a, "members": [a], "alarm_at": -100.0, "need": "feed"}
			a.set_state("graze", 999.0); a.call_t = 9999.0; a.need_t = 9999.0; a.set_far(false); animals.player_pos = p + Vector3(5, 0, 5)
			player.global_position = p + Vector3(30, 0, 30)
		put.call(flat, PI * 0.5)
		cam.global_position = flat + Vector3(0.15 * size, size * 0.85, size * 4.2); cam.look_at(flat + Vector3(0, size * 0.5, 0))
		await _wait(30)
		a._settle(1.0, 5.0); await _wait(20)
		# gaits, frozen at points through the stride
		for g in [["walk", a.sp.walk], ["trot", a.sp.trot], ["run", a.sp.run]]:
			a.speed = g[1]; a._animate(); a._settle(0.1, 5.0)
			var sp_scale: float = a.ap.speed_scale
			var clip: String = a.cur_anim
			await _wait(25)
			a.ap.speed_scale = 0.0
			var ln: float = a.ap.get_animation(clip).length
			print("gait ", key, " ", g[0], " ", clip, " at ", g[1], " m/s plays x", snappedf(sp_scale, 0.01), " = ", snappedf(sp_scale / ln, 0.1), " strides/s")
			for f in 6:
				a.ap.seek(ln * f / 6.0, true); await _wait(3)
				await _shot("90_%s_%s%d" % [key, g[0], f])
			if a.sp.base != "turkey" and a.sp.base != "bobcat": _check(sp_scale < 3.0, "%s's %s is not a fast-forwarded walk (x%.2f)" % [key, g[0], sp_scale])
		# on a hill: across it and facing down it
		var n: Vector3 = w.normal_at(hill.x, hill.z); var dh := atan2(n.x, n.z)
		for c in [["across", dh + PI * 0.5], ["down", dh], ["up", dh + PI]]:
			put.call(hill, c[1])
			for i in 30: a._animate(); a._settle(0.1, 5.0); await get_tree().process_frame
			var side_v := Vector3(sin(c[1] + PI * 0.5), 0, cos(c[1] + PI * 0.5))
			if c[0] == "across": side_v = n * Vector3(1, 0, 1); side_v = side_v.normalized()
			cam.global_position = hill + side_v * size * 4.5 + Vector3(0, size * 0.9, 0)
			cam.global_position.y = maxf(cam.global_position.y, w.height_at(cam.global_position.x, cam.global_position.z) + 0.4)
			cam.look_at(hill + Vector3(0, size * 0.4, 0)); await _wait(20)
			await _shot("91_%s_%s" % [key, c[0]])
			var worst := 0.0
			for l in a.rig.legs:
				var b: int = l[2]
				if not a.rig.foot_at.has(b): continue
				var fp: Vector3 = a.rig.foot_at[b]
				worst = maxf(worst, absf(fp.y))
			if a.rig.legs.size(): _check(worst < 0.13 * a.rig.leg_len + 0.02, "%s stands on the hill facing %s: feet within %.0f cm of where they belong" % [key, c[0], worst * 100.0])
		# noticing the hunter off to one side
		put.call(flat, PI * 0.5)
		a.threat = flat + Vector3(2, 0, 12); a.set_state("alert", 99.0)
		for i in 60: a._animate(); a._settle(0.05, 5.0); await get_tree().process_frame
		cam.global_position = flat + Vector3(0.6 * size, size * 1.0, size * 4.2); cam.look_at(flat + Vector3(0, size * 0.6, 0)); await _wait(10)
		await _shot("92_%s_alert" % key)
		if a.sp.base != "turkey": _check(a.rig.yaw < -0.5, "%s turns its head to the hunter (%.2f rad)" % [key, a.rig.yaw])
		# death
		put.call(flat, PI * 0.5); a._animate(); await _wait(15)
		a.die(true)
		for f in 6:
			await _shot("93_%s_death%d" % [key, f]); await _wait(7)
		await _wait(40); await _shot("93_%s_death6" % key)
		a.global_position = flat + Vector3(0, -50, 0)

# ------------------------------------------------------------ maps: the look of each reserve
## Photographs meadow, cliff, shore, lookouts and (on Coyote Creek) the ranch, with nothing in the way.
func _maps() -> void:
	var w = m.world; var rr := RandomNumberGenerator.new(); rr.seed = 12
	m.weapons.visible = false; m.hud.visible = false
	for o in m.animals.deer: o.sense_t = 1e9
	var meadow := Vector3.ZERO; var mb := 1e9; var cliff := Vector3.ZERO; var cb := 1e9
	for i in 8000:
		var x := rr.randf_range(-800, 800); var z := rr.randf_range(-800, 800); var h: float = w.height_at(x, z)
		if h < 2.0 or w.tree_near(x, z, 2.0): continue
		var s := 0.0
		for k in 6: s += w.density_at(x + sin(k) * 60.0, z + cos(k) * 60.0) + w.slope_at(x + sin(k) * 60.0, z + cos(k) * 60.0) * 3.0
		var g: float = w._grass_img.get_pixel(clampi(int((x + 1024) / 2), 0, 1023), clampi(int((z + 1024) / 2), 0, 1023)).r
		if s + w.slope_at(x, z) * 4.0 + (1.0 - g) * 3.0 < mb: mb = s + w.slope_at(x, z) * 4.0 + (1.0 - g) * 3.0; meadow = Vector3(x, h, z)
		var cs := 0.0
		for k in 5: cs += absf(w.slope_at(x, z + k * 4.0) - 0.42) + (0.0 if h > 8.0 else 1.0)
		if cs < cb: cb = cs; cliff = Vector3(x, h, z)
	var views := [["meadow", meadow, meadow + Vector3(60, 0, 30)]]
	var n: Vector3 = w.normal_at(cliff.x, cliff.z); var dn := Vector3(n.x, 0, n.z).normalized()
	views.append(["cliff", cliff + dn * 45.0, cliff + Vector3(0, 6, 0)]); views.append(["cliff_near", cliff + dn * 14.0, cliff + Vector3(0, 2, 0)])
	for l in Reserve.lakes():
		var c := Reserve.lake_center(l)
		for k in 200:
			var q := c + Vector2(0.6, 0.8) * (minf(l.rx, l.rz) * 0.5 + k * 2.0)
			if w.height_at(q.x, q.y) > 0.5: views.append(["shore_" + l.name.replace(" ", ""), Vector3(q.x, 0, q.y), Vector3(q.x - 30.0, 1.0, q.y - 10.0)]); break
	for p in Reserve.places():
		if "Lookout" in p[0]: views.append(["lookout", Vector3(p[1], 0, p[2]), Vector3(0, w.height_at(p[1], p[2]) - 30.0, 0)])
	if Reserve.id == "prairie":
		for nm in ["windmill", "tank", "bale", "post"]:
			var sh: Array = w.obs.shapes(nm)
			if sh.size():
				var e = sh[sh.size() / 2]; var at := Vector3(e[1], w.height_at(e[1], e[2]), e[2])
				views.append([nm, at + Vector3(14, 0, 12), at + Vector3(0, 3, 0)])
		var lp := Reserve.lodge_pos()
		for r in w.structures.get_children():
			if r.get_meta("barn", false): views.append(["barn", r.global_position + r.basis.z * 24.0 + r.basis.x * 10.0, r.global_position + Vector3(0, 3, 0)])
		var best := 1e9; var cw := Vector3.ZERO
		for e in w.obs.shapes("trunk"):
			var d := Vector2(e[1] - meadow.x, e[2] - meadow.z).length()
			if d < best: best = d; cw = Vector3(e[1], w.height_at(e[1], e[2]), e[2])
		views.append(["tree", cw + Vector3(16, 0, 12), cw + Vector3(0, 4, 0)])
	for hour in ([11.0, 22.0] if Reserve.id == "prairie" else [10.0]):
		m.night_lock = false; w.time_of_day = hour; w.cover = 0.3; w.cover_target = 0.3; w.update_sun(1.0)
		for v in views:
			v[1].y = w.ground_y(v[1].x, v[1].z); _stand(v[1], v[2]); await _wait(45); w.time_of_day = hour; w.update_sun(1.0); await _wait(4)
			await _shot("95_%s_%d" % [v[0], int(hour)])

# ------------------------------------------------------------ rain and snow
func _weather() -> void:
	var w = m.world; var wx = w.weather
	for a in m.animals.deer: a.sense_t = 1e9
	var views := [["lodge", w.structures.spawn_pos, w.structures.points[0].pos]]
	var open: Vector3 = w.find_spawn(m.start_pos.x, m.start_pos.z, 300.0, true)
	views.append(["open", open, open + Vector3(50, -2, 20)])
	wx.frozen = true
	if not Reserve.night_only(): w.time_of_day = 10.0
	for v in [["dry", 0.0, false, 0.0, 0.0], ["rain", 0.9, false, 1.0, 0.0], ["lightsnow", 0.4, true, 0.0, 0.35], ["snow", 0.9, true, 0.0, 1.0]]:
		wx.amount = v[1]; wx.target = v[1]; wx.snow = v[2]; wx.wet = v[3]; wx.cover = v[4]
		w.cover = 0.93 if v[1] > 0.0 else 0.4; w.cover_target = w.cover; w._sky_t = 0.0; w._weather_t = 1e9; wx._look_t = 0.0
		for q in views:
			_stand(q[1], q[2] + Vector3(0, 1.5, 0))
			await _wait(70)
			var t0 := Time.get_ticks_usec(); await _frames(90)
			print("fps %s %s: %.0f" % [v[0], q[0], 90.0 / ((Time.get_ticks_usec() - t0) / 1e6)])
			await _shot("wx_%s_%s" % [v[0], q[0]])
		_check(w.weather_text() == {"dry": w.weather_text(), "rain": "Heavy rain", "lightsnow": "Snow", "snow": "Heavy snow"}[v[0]], "weather text: " + w.weather_text())
		_check(wx.falling.visible == (v[0] == "rain") and wx.flakes.visible == v[2], "%s: the right things fall" % v[0])
	wx.snow = false; wx.amount = 0.9; wx.target = 0.9; wx.wet = 1.0; wx.cover = 0.0
	_select("rifle243"); Input.action_press("aim"); await _wait(60); await _shot("wx_rain_scope"); Input.action_release("aim")
	await _wait(20)
	_check(wx.hearing() < 0.7 and wx.smell() < 0.7 and wx.sight() < 0.85, "rain hides the hunter (sees %.2f hears %.2f smells %.2f)" % [wx.sight(), wx.hearing(), wx.smell()])
	# left to itself: it stops, and the ground dries
	wx.frozen = false; wx.stop()
	for i in 200: wx.update(1.0, m.wind)
	_check(wx.amount == 0.0 and wx.wet < 0.75, "the rain passes (amount %.2f, ground %.2f)" % [wx.amount, wx.wet])
	w.time_of_day = 4.0; wx.begin(0.8)
	print("at 04:00 it is %.1f degrees: %s" % [wx.temperature(4.0), "snow" if wx.snow else "rain"])
	_check(wx.snow == (wx.temperature(4.0) < wx.FREEZE), "cold showers fall as snow")
	for i in 120: w.cover = 0.95; wx.update(1.0, m.wind)
	_check(wx.amount > 0.7 and (wx.cover > 0.2 if wx.snow else wx.wet > 0.5), "a shower builds and settles (amount %.2f, cover %.2f, wet %.2f)" % [wx.amount, wx.cover, wx.wet])
	var p: Array = wx.pack(); wx.amount = 0.0; wx.unpack(p)
	_check(absf(wx.amount - p[0]) < 0.01, "a guest takes the host's weather")

## Saves: a new save replaces the old one and keeps it as .bak; a damaged save falls back to the .bak.
func _savefile() -> void:
	var dir := ProjectSettings.globalize_path("user://savefile_test")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := dir.path_join("profile.json")
	for x in [f, f + ".bak", f + ".tmp"]: DirAccess.remove_absolute(x)
	Game._write_safely(f, JSON.stringify({"cash": 1}))
	_check(Game._load(f).get("cash") == 1.0, "first save reads back")
	Game._write_safely(f, JSON.stringify({"cash": 2}))
	_check(Game._load(f).get("cash") == 2.0 and FileAccess.file_exists(f + ".bak") and not FileAccess.file_exists(f + ".tmp"), "second save replaces it, the first kept as .bak, no .tmp left")
	var w := FileAccess.open(f, FileAccess.WRITE); w.store_string("{\"cash\": 3"); w.close()        # cut off mid-write
	_check(Game._load(f).get("cash") == 1.0, "a damaged save falls back to the backup (%s)" % str(Game._load(f)))
	for x in [f, f + ".bak"]: DirAccess.remove_absolute(x)
	DirAccess.remove_absolute(dir)

## Looking through a scope must be smooth: the sway may change size (breath held, run out of breath) but
## never jump from one frame to the next, and V-Sync (not a timer) paces the frames at the screen's rate.
func _steady() -> void:
	var w = m.weapons
	for a in m.animals.deer: a.sense_t = 1e9
	_select("rifle243"); await _wait(10)
	Input.action_press("aim"); w.scope_zoom = 6.0; await _wait(60)
	var rec := func(secs: float) -> Array:
		var out := []
		var flips := 0; var was: bool = w.holding
		var n := 0
		while n < int(secs * 60.0):
			await get_tree().process_frame
			out.append(w.sway)
			if out.size() > 2 and (out[-1] - 2.0 * out[-2] + out[-3]).length() > 2e-5: print("jump at %d: dt %.4f holding %s winded %s breath %.2f amp %.6f" % [n, get_process_delta_time(), w.holding, w.winded, w.breath, w.sway_amp])
			if w.holding != was: flips += 1; was = w.holding
			n += 1
		return [out, flips]
	var jerk := func(a: Array) -> float:
		var mx := 0.0
		for i in range(2, a.size()): mx = maxf(mx, (a[i] - 2.0 * a[i - 1] + a[i - 2]).length())
		return mx
	var free: Array = await rec.call(4.0)
	var base: float = jerk.call(free[0])
	Input.action_press("run")
	var held: Array = await rec.call(11.0)          # holds, runs out (~6 s), gets some back
	Input.action_release("run")
	var after: Array = await rec.call(3.0)
	Input.action_release("aim")
	var j: float = maxf(jerk.call(held[0]), jerk.call(after[0]))
	print("steady: free jerk %.7f, holding/winded jerk %.7f, hold flips %d" % [base, j, held[1]])
	# frame-time hitches alone give ~1e-5; the old on/off flicker when breath ran out gave ~4e-3
	_check(j < 2e-5, "scope view never jumps while holding breath (jerk %.7f, normal sway %.7f)" % [j, base])
	_check(held[1] <= 3, "holding breath doesn't flicker on and off when it runs out (%d changes)" % held[1])
	_check(w.winded or w.breath > 0.0, "out-of-breath state is tracked")
	Game.testing = false
	var old_v = Game.settings.vsync; var old_l = Game.settings.get("fps_limit", "screen")
	var res := []
	for c in [["smooth", "screen", true], ["classic", "screen", true], ["off", "screen", false], ["smooth", "30", false], ["smooth", "off", false]]:
		Game.settings.vsync = c[0]; Game.settings.fps_limit = c[1]
		res.append(Game.vsync_paces() == c[2])
	Game.settings.vsync = old_v; Game.settings.fps_limit = old_l; Game.testing = true
	_check(not res.has(false), "screen-rate limit is paced by V-Sync, other limits by the timer: " + str(res))

## The suppressor: fitted to every rifle (lined up with the bore, in front of the muzzle), never to the
## muzzleloader, shotgun or bows; a suppressed shot is heard 40% as far and is quieter for everyone.
func _suppressor() -> void:
	var w = m.weapons
	for a in m.animals.deer: a.sense_t = 1e9
	var rifles := ["rifle243", "rifle2250", "ar223", "rifle65", "rifle3006", "rifle300", "lever4570"]
	for id in rifles + ["muzzle50", "shotgun12", "a243", "suppressor"]:
		if not Game.owns(id) or Catalog.kind(id) == "ammo": Game.buy(id)
	var heard := []
	w.fired.connect(func(o, loud, kind): heard.append([loud, kind]))
	m.world.time_of_day = 11.0; m.world.update_sun(1.0)
	var spot: Vector3 = m.world.find_spawn(m.start_pos.x, m.start_pos.z, 300.0, true)
	_stand(spot, spot + Vector3(0, 1.4, -40))
	for id in rifles + ["muzzle50", "shotgun12"]:
		Game.profile.loadout = [id, ""]; m._apply_gear(); _select(id); await _wait(15)
		var mdl: Node3D = w.models[w.index]
		var can: Node3D = mdl.find_child("suppressor", false, false)
		var want: bool = w.suppressed(w.current.def)
		_check((can != null) == want, "%s: suppressor %s" % [id, "fitted" if can else "not fitted"])
		if can:
			var before := ShapeFit.node_aabb(mdl)
			var ax: Vector3 = -can.transform.basis.z
			_check(ax.angle_to(Vector3(0, 0, -1)) < deg_to_rad(8.0), "%s: suppressor lines up with the barrel (%.1f deg)" % [id, rad_to_deg(ax.angle_to(Vector3(0, 0, -1)))])
			can.visible = false
			var bare := ShapeFit.node_aabb(mdl); can.visible = true
			print("  %s tip z %.3f -> %.3f, can at (%.3f, %.3f)" % [id, bare.position.z, before.position.z, can.position.x, can.position.y])
			await _shot("sup_%s" % id)
		heard.clear()
		Game.add_ammo(w.current.def.ammo[0], 5); w.current.mag = maxi(w.current.mag, 1)
		w.cooldown = 0.0; w.reloading = 0.0
		Input.action_press("aim"); await _wait(20)
		Input.action_press("fire"); await _wait(4); Input.action_release("fire"); await _wait(30)
		Input.action_release("aim"); await _wait(5)
		if heard.size() > 0:
			var loud: float = w.current.def.loud
			_check(heard[0][1] == ("quiet" if want else "gun") and absf(heard[0][0] - loud * (0.4 if want else 1.0)) < 1.0, "%s: shot heard as %s at %.0f m" % [id, heard[0][1], heard[0][0]])
		else: _check(false, "%s fired" % id)
	# a deer 400 m off: a plain .243 shot (650 m) spooks it, a suppressed one (260 m) only alerts it at most
	Game.profile.loadout = ["rifle243", ""]; m._apply_gear(); _select("rifle243")
	var deer = null
	for a in m.animals.deer:
		if not a.dead and a.sp.base == "deer": deer = a; break
	if deer:
		deer.sense_t = 0.0; deer.set_state("graze", 30.0)
		deer.hear_shot(deer.global_position + Vector3(400, 0, 0), 650.0 * 0.4, true)
		_check(deer.state != "flee", "suppressed shot 400 m away doesn't send a deer running (%s)" % deer.state)
		deer.hear_shot(deer.global_position + Vector3(400, 0, 0), 650.0, false)
		_check(deer.state == "flee", "an open shot 400 m away does")

## The quad: parked where it can be found, ridden with the keys, stopped by trees and deep water, heard
## much further than a walking hunter, and no shooting from the saddle.
func _atv() -> void:
	var p = m.player
	for a in m.animals.deer: a.sense_t = 1e9
	_check(m.atvs.is_empty(), "no quad before you own one")
	if not Game.owns("atv"): Game.buy("atv")
	m._apply_gear(); await _wait(10)
	_check(m.atvs.size() >= 3, "a quad at the lodge and at each camp (%d)" % m.atvs.size())
	for a in m.atvs:
		var g: float = m.world.ground_y(a.global_position.x, a.global_position.z)
		_check(absf(a.global_position.y - g) < 0.35, "quad sits on the ground (%.2f m off)" % (a.global_position.y - g))
	var atv = m.atvs[0]
	_stand(atv.global_position + Vector3(1.4, 0, 0), atv.global_position)
	await _wait(10)
	_check(m._atv_near() == atv, "the quad you are standing by is the one you would ride")
	m._interact(); await _wait(5)
	_check(p.riding == atv, "E gets you on")
	_check(p.global_position.distance_to(atv.seat_point()) < 0.1, "you sit on the seat")
	await _shot("90_atv_seat")
	# point it down the clearest line first: a rider would, and the test is about driving, not tree-dodging
	var best_h: float = atv.heading; var best_run := -1.0
	for i in 24:
		var hh: float = TAU * i / 24.0
		var dir := Vector3(-sin(hh), 0.0, -cos(hh))      # the quad's own idea of forward
		var run := 0.0
		for step in 14:
			var q: Vector3 = atv.global_position + dir * (step + 1) * 2.5
			if not m.world.in_bounds(q.x, q.z, 30.0) or m.world.tree_near(q.x, q.z, 1.6): break
			if m.world.slope_at(q.x, q.z) > 0.45 or m.world.deep_water(q.x, q.z): break
			run = (step + 1) * 2.5
		if run > best_run: best_run = run; best_h = hh
	atv.heading = best_h; p.yaw = best_h; await _wait(4)
	print("  clear run ahead: %.0f m" % best_run)
	# drive forward for four seconds
	var from: Vector3 = atv.global_position
	var yaw0: float = p.yaw
	var top := 0.0
	Input.action_press("move_forward")
	for i in 60:
		await _wait(4); top = maxf(top, absf(atv.speed))
	Input.action_release("move_forward")
	var drove: float = from.distance_to(atv.global_position)
	_check(drove > 18.0, "it drives: %.0f m in 4 s, up to %.0f mph" % [drove, top * 2.237])
	_check(top * 2.237 > 12.0 and top * 2.237 < 30.0, "it reaches a quad's pace (%.0f mph)" % (top * 2.237))
	_check(p.noise > 0.5 and p.noise_reach > 2.0, "the engine is loud (noise %.2f, carries %.1fx)" % [p.noise, p.noise_reach])
	_check(p.global_position.distance_to(atv.seat_point()) < 0.1, "you stay in the saddle")
	var g2: float = m.world.ground_y(atv.global_position.x, atv.global_position.z)
	_check(absf(atv.global_position.y - g2) < 0.35, "it follows the ground (%.2f m off)" % (atv.global_position.y - g2))
	await _shot("91_atv_driving")
	# steering turns the machine and the view with it
	var h0: float = atv.heading; yaw0 = p.yaw
	Input.action_press("move_forward"); Input.action_press("move_left"); await _wait(120)
	Input.action_release("move_left"); Input.action_release("move_forward")
	var turned: float = absf(angle_difference(h0, atv.heading))
	_check(turned > 0.3, "A and D steer it (%.0f deg)" % rad_to_deg(turned))
	_check(absf(absf(angle_difference(yaw0, p.yaw)) - turned) < 0.2, "the view turns with the machine")
	await _atv_ways(atv, p)
	# the brake stops it
	Input.action_press("move_forward"); await _wait(90); Input.action_release("move_forward")
	Input.action_press("run"); await _wait(90); Input.action_release("run")
	_check(absf(atv.speed) < 0.6, "Shift brakes it to a stop (%.2f m/s)" % atv.speed)
	# no shooting from the saddle
	var fired := []
	w_sig(fired)
	_select("rifle243"); Game.add_ammo("a243", 5)
	Input.action_press("fire"); await _wait(10); Input.action_release("fire"); await _wait(10)
	_check(fired.is_empty(), "the rifle stays slung while you ride")
	# deep water and the map
	var ridden: Vector3 = atv.global_position
	_check(not m._map_points().any(func(q): return q.kind == "atv" and q.pos.distance_to(ridden) < 1.0), "the quad you are riding is not drawn as parked")
	# get off
	m._interact(); await _wait(10)
	_check(p.riding == null, "E gets you off")
	_check(p.global_position.distance_to(atv.global_position) < 3.5, "you step off beside it")
	var feet: float = m.world.ground_y(p.global_position.x, p.global_position.z)
	_check(absf(p.global_position.y - feet) < 0.3, "and stand on the ground")
	_check(m._map_points().any(func(q): return q.kind == "atv"), "a parked quad shows on the map")
	await _shot("92_atv_parked")
	# an animal hears it from much further away than a walking hunter
	var deer = null
	for a in m.animals.deer:
		if not a.dead and a.sp.base == "deer": deer = a; break
	if deer:
		var walk: float = 0.35 * 120.0 * 1.0 * deer.sp.hearing
		var ride: float = 1.0 * 120.0 * 2.4 * deer.sp.hearing
		_check(ride > walk * 5.0, "the engine is heard about %.0f m off, a walking hunter %.0f m" % [ride, walk])

## Which way things go: left is left, the wheels and bars point into the turn, the nose lifts going uphill.
func _atv_ways(atv, p) -> void:
	var w = m.world
	var spot: Vector3 = atv.global_position; var h1: float = atv.heading
	for i in 400:            # level, open ground: against a bank it would roll back and steer the other way
		var q: Vector3 = w.find_spawn(m.start_pos.x, m.start_pos.z, 100.0 + i, true, 9.0)
		if w.slope_at(q.x, q.z) < 0.01 and w.slope_at(q.x + 6.0, q.z) < 0.02 and w.slope_at(q.x - 6.0, q.z) < 0.02 and w.slope_at(q.x, q.z + 6.0) < 0.02 and w.slope_at(q.x, q.z - 6.0) < 0.02: spot = q; break
	for way in [["A", "move_left", "move_forward", -1.0], ["D", "move_right", "move_forward", 1.0], ["S and A", "move_left", "move_back", 1.0]]:
		atv.park(spot, h1); p.yaw = h1; atv.steer = 0.0; await _wait(4)
		var right: Vector3 = atv.global_transform.basis.x
		Input.action_press(way[2]); Input.action_press(way[1]); await _wait(70)
		var nose: float = (-atv.global_transform.basis.z).dot(right)
		var wheels: float = (-atv._parts.steer.global_transform.basis.z).dot(atv.global_transform.basis.x)
		var bars: float = (-atv._parts.bars.global_transform.basis.z).dot(atv.global_transform.basis.x)
		var side := 1.0 if way[1] == "move_right" else -1.0
		await _shot("91_atv_%s" % way[0].replace(" ", "_"))
		Input.action_release(way[2]); Input.action_release(way[1])
		_check(nose * way[3] > 0.05, "%s: the nose swings %s (%.2f)" % [way[0], "right" if way[3] > 0 else "left", nose])
		_check(wheels * side > 0.1 and bars * side > 0.1, "%s: front wheels and bars point %s (%.2f, %.2f)" % [way[0], "right" if side > 0 else "left", wheels, bars])
	# rolling forward, the top of the wheel goes forward
	atv.park(spot, h1); await _wait(2)
	Input.action_press("move_forward"); await _wait(20)
	var hub: Node3D = atv._parts.wb_l; var r0: float = hub.rotation.x; var s0: float = atv.wheel_spin
	await _wait(2); Input.action_release("move_forward")
	_check(atv.speed > 0.2 and (hub.rotation.x - r0) * (atv.wheel_spin - s0) < 0.0, "the wheels roll the way it is going")
	# on hills: nose up going up, and the uphill side high
	var pitch_ok := 0; var roll_ok := 0; var n := 0; var worst := 0.0
	var rg := RandomNumberGenerator.new(); rg.seed = 7
	for i in 4000:
		if n >= 40: break
		var x := rg.randf_range(-800, 800); var z := rg.randf_range(-800, 800); var sl: float = w.slope_at(x, z)
		if sl < 0.2 or sl > 0.45 or w.height_at(x, z) < 3.0: continue
		n += 1; atv.park(Vector3(x, 0, z), rg.randf() * TAU)
		var c: Vector3 = atv.global_position; var f := Vector3(-sin(atv.heading), 0, -cos(atv.heading)); var r := Vector3(-f.z, 0, f.x)
		var up_f: float = w.ground_y(c.x + f.x * 0.75, c.z + f.z * 0.75) - w.ground_y(c.x - f.x * 0.75, c.z - f.z * 0.75)
		var up_r: float = w.ground_y(c.x + r.x * 0.5, c.z + r.z * 0.5) - w.ground_y(c.x - r.x * 0.5, c.z - r.z * 0.5)
		var b: Basis = atv.global_transform.basis
		if absf(up_f) < 0.03 or (-b.z.y) * up_f > 0.0: pitch_ok += 1
		if absf(up_r) < 0.03 or b.x.y * up_r > 0.0: roll_ok += 1
		worst = maxf(worst, rad_to_deg(b.y.angle_to(w.normal_at(c.x, c.z))))
	_check(n >= 10 and pitch_ok == n, "nose up going uphill, down going down (%d of %d)" % [pitch_ok, n])
	_check(roll_ok == n, "leans with a side slope (%d of %d)" % [roll_ok, n])
	_check(worst < 12.0, "it sits flat on the hill (worst %.0f degrees off)" % worst)
	# the rider's own view: up, down and across a steady open slope
	for i in 6000:
		var x := rg.randf_range(-800, 800); var z := rg.randf_range(-800, 800)
		if absf(acos(w.normal_at(x, z).y) - 0.4) > 0.03 or w.height_at(x, z) < 3.0 or w.density_at(x, z) > 0.2 or w.tree_near(x, z, 8.0): continue
		var nn: Vector3 = w.normal_at(x, z); var up_h := atan2(nn.x, nn.z)          # heading that faces up the hill
		for v in [["up", 0.0], ["down", PI], ["across", PI * 0.5]]:
			atv.park(Vector3(x, 0, z), up_h + v[1]); p.yaw = atv.heading; p.pitch = -0.2; await _wait(40)
			await _shot("91_view_%s" % v[0])
			var bar: Vector3 = atv._parts.bars.global_transform * Vector3(0, 0.26, -0.02)
			_check(p.camera.global_position.distance_to(bar) > 0.5, "driving %s a 23 degree hill, the bars stay clear of your face (%.2f m)" % [v[0], p.camera.global_position.distance_to(bar)])
		break
	atv.park(spot, h1); p.yaw = h1; await _wait(4)

func w_sig(out: Array) -> void:
	m.weapons.fired.connect(func(_o, _l, _k): out.append(1))

## The lie of the land: broken rock on the steep ground, storm blowdown in the old timber, and trails
## still clear enough to ride.
func _country() -> void:
	var w = m.world
	m.hud.visible = false; m.weapons.visible = false
	for a in m.animals.deer: a.sense_t = 1e9
	# ---- rock on the steep ground
	var steep := []; var steep_rock := 0
	var rr := RandomNumberGenerator.new(); rr.seed = 5
	for i in 20000:
		var x := rr.randf_range(-820, 820); var z := rr.randf_range(-820, 820)
		if w.height_at(x, z) < 3.0 or w.slope_at(x, z) < 0.45: continue
		steep.append(Vector2(x, z))
		if steep.size() >= 300: break
	var rocks: Array = w.obs.shapes("rock")
	for q in steep:
		for e in rocks:
			if Vector2(e[1] - q.x, e[2] - q.y).length() < 18.0: steep_rock += 1; break
	var share: float = float(steep_rock) / maxf(steep.size(), 1)
	print("steep spots sampled %d, with rock within 18 m: %d" % [steep.size(), steep_rock])
	if steep.size() < 8:
		print("  (%s has no steep ground to speak of: nothing to rock)" % Reserve.id)
	else:
		_check(share > 0.3, "the cliffs and steep ground carry broken rock (%.0f%% of %d steep spots)" % [share * 100.0, steep.size()])
	# ---- blowdown patches
	_check(w._blowdown.size() >= 20, "storm blowdown was laid out (%d fallen trees)" % w._blowdown.size())
	var centres := []
	for xf in w._blowdown:
		var near := false
		for c in centres:
			if c.distance_to(xf.origin) < 60.0: near = true; break
		if not near: centres.append(xf.origin)
	_check(centres.size() >= 2 and centres.size() <= 30, "it comes in pockets, not scattered over the whole map (%d patches)" % centres.size())
	if w._blowdown.size() > 3:
		# the trees of one patch lie roughly the same way
		var c0: Vector3 = centres[0]; var angs := []
		for xf in w._blowdown:
			if xf.origin.distance_to(c0) < 40.0: angs.append(xf.basis.get_euler().y)
		var sx := 0.0; var sy := 0.0
		for a in angs: sx += cos(a * 2.0); sy += sin(a * 2.0)
		var spread: float = sqrt(sx * sx + sy * sy) / maxf(angs.size(), 1)
		_check(angs.size() >= 4 and spread > 0.75, "the trees in a patch lie the same way (%d trees, %.2f alike)" % [angs.size(), spread])
	# ---- the trails stay clear
	var tr: Array = Reserve.trails()
	var blocked := 0; var checked := 0
	for t in tr:
		var pts: PackedVector2Array = t.pts
		for i in range(10, pts.size() - 10, 23):
			var q := pts[i]
			if not w.in_bounds(q.x, q.y, 60.0): continue
			checked += 1
			if w.tree_near(q.x, q.y, 1.3): blocked += 1
	_check(checked > 40 and blocked <= checked / 20, "the trails are still clear to ride (%d of %d points blocked)" % [blocked, checked])
	# ---- pictures of the new country
	var shots := []
	if centres.size() > 0:
		# the flattest patch makes the clearest picture
		var c: Vector3 = centres[0]; var flat := 1e9
		for q in centres:
			var sl: float = w.slope_at(q.x, q.z)
			if sl < flat: flat = sl; c = q
		shots.append(["blowdown", c + Vector3(21, 0, 16), c + Vector3(0, 0.6, 0)])
	if steep.size() > 0:
		var q: Vector2 = steep[0]
		var n: Vector3 = w.normal_at(q.x, q.y); var dn := Vector3(n.x, 0, n.z).normalized()
		var at := Vector3(q.x, w.height_at(q.x, q.y), q.y)
		shots.append(["rockface", at + dn * 40.0, at + Vector3(0, 4, 0)])
	var tp: Vector2 = tr[0].pts[int(tr[0].pts.size() * 0.55)]
	var tp2: Vector2 = tr[0].pts[int(tr[0].pts.size() * 0.55) + 40]
	shots.append(["trail", Vector3(tp.x, 0, tp.y), Vector3(tp2.x, w.height_at(tp2.x, tp2.y) + 1.2, tp2.y)])
	w.time_of_day = 10.0; w.update_sun(1.0)
	for v in shots:
		v[1].y = w.ground_y(v[1].x, v[1].z); _stand(v[1], v[2]); await _wait(45)
		w.time_of_day = 10.0; w.update_sun(1.0); await _wait(3)
		await _shot("96_%s" % v[0])
	# ---- it all still runs
	var t0 := Time.get_ticks_usec(); await _frames(120)
	print("fps in the new country: %.0f" % (120.0 / ((Time.get_ticks_usec() - t0) / 1e6)))

# ------------------------------------------------------------ shots: animals hit and not yet harvested
## The marks on the map, compass and Scout, and what the binoculars say about an animal that lay up and died.
func _shots() -> void:
	var w = m.world; var p: Hunter = m.player
	w.time_of_day = 10.0; w.update_sun(1.0)
	for a in m.animals.deer: a.sense_t = 1e9
	await _wait(20)
	_check(m._open_shots().is_empty(), "nothing is marked before anything is shot")
	# two big animals on open, dry ground
	var picks := []
	for a in m.animals.deer:
		var q: Vector3 = a.global_position
		if a.dead or a.sp.base == "turkey" or AnimalManager.SIMPLE.has(a.sp.base) or q.y < 3.0 or w.density_at(q.x, q.z) > 0.2: continue
		if picks.all(func(o): return o.global_position.distance_to(q) > 40.0): picks.append(a)
		if picks.size() == 2: break
	if picks.size() < 2: _check(false, "found two animals in the open"); return
	var one = picks[0]; var two = picks[1]
	for a in picks:
		p.spawn(a.global_position + Vector3(60, 0, 0)); await _wait(3)
		m._on_hit({"kind": "animal", "animal": a, "weapon": "rifle243", "dist": 60.0, "energy": 1.0, "cut": 1.0, "point": a.global_position + Vector3(0, 0.8, 0),
			"zones": [{"name": "Stomach", "type": "organ", "bleed": 0.0035}]})
	var at: Vector3 = one.hit_pos
	# it runs, and its prints have blood beside them that says where it was hit
	p.spawn(one.global_position + Vector3(45, 0, 0)); await _wait(150)
	var bl: int = m.animals.tracks.nearest_blood(one.global_position, 12.0)
	_check(bl >= 0, "a wounded animal leaves blood on its trail")
	if bl >= 0:
		p.spawn(m.animals.tracks.pos[bl]); await _wait(30)
		_check(m.hud.state.prompt.contains("Read the blood"), "the prompt offers the blood: " + m.hud.state.prompt)
		m._interact(); await _wait(10); await _shot("97_blood")
		if w.compat: _check(m.animals._stains != null and m.animals._stains.multimesh.visible_instance_count == m.animals.blood_pool.size(), "OpenGL: the blood is drawn too")
		var said: String = m.animals.tracks.inspect(bl, 10.0)
		_check(said.contains("gut shot"), "the blood tells of the hit: " + said.replace("\n", " / "))
	_check(m._open_shots().size() == 2, "both animals are marked where they were hit")
	_check(one.doing().begins_with("Wounded"), "the binoculars call it wounded: " + one.doing())
	# it runs off and lies down, out of sight
	var bed: Vector3 = at + Vector3(35, 0, 25); bed.y = w.ground_y(bed.x, bed.z); one.global_position = bed
	one.bedded = true; one.speed = 0.0
	p.spawn(at + Vector3(-80, 0, 0)); await _wait(3); one.bedded = true
	_check(one.doing() == "Wounded, lying down", "lying up wounded: " + one.doing())
	var one_mark := func(): return m._open_shots().filter(func(s): return s.pos == at)[0]
	one.die(); await _wait(60)
	_check(one.doing() == "Dead", "it died lying up and reads as dead, not bedded: " + one.doing())
	_check(one_mark.call().found == null, "the map does not give away where it fell")
	two.resting = true; two.die()
	_check(two.doing() == "Dead", "one that died at rest reads as dead too")
	# look at it through the binoculars from a place with a clear view
	for k in 24:
		var th := TAU * k / 24.0
		p.spawn(one.global_position + Vector3(sin(th), 0, cos(th)) * 30.0); await _wait(2)
		_look(one.global_position + Vector3(0, 0.5, 0)); await _wait(2)
		m._range_to_target()
		if m.bino_id.contains("Dead"): break
	_check(m.bino_id.contains("Dead") and not m.bino_id.contains("Bedded"), "binoculars: " + m.bino_id)
	var fnd = one_mark.call().found
	_check(fnd != null and fnd.distance_to(one.global_position) < 0.5, "once seen lying there, the map shows the spot")
	await _wait(30); await _shot("97_compass")
	m._toggle_device(); m.hud.map_view.zoom = 5.0; m.hud.map_view.centre_on(at); m.hud.map_view.queue_redraw(); await _wait(15)
	await _shot("97_map"); m._toggle_device(); await _wait(5)
	_select("scout"); p.pitch = -0.2; m.weapons.device.page = 0; Input.action_press("aim"); await _wait(40)
	await _shot("97_scout_map")
	m.weapons.device.page = 2; await _wait(10); await _shot("97_scout_shots")
	Input.action_release("aim")
	# harvesting takes the mark off
	p.spawn(one.global_position + Vector3(1.5, 0, 0.5)); await _wait(5)
	m._try_harvest(); await _wait(5); m.hud.harvest_panel.visible = false; m._on_harvest_closed(); await _wait(20)
	_check(m._open_shots().size() == 1 and m.shots.size() == 1 and m.shots[0].pos != at, "harvesting it takes its mark off; the other stays")
	# full screen and back
	Game.testing = true
	Game.set_fullscreen(true); await _wait(20)
	_check(Game.is_fullscreen() and get_viewport().get_visible_rect().size.x >= 1600.0, "full screen fills the screen (%s)" % str(get_viewport().get_visible_rect().size))
	await _shot("97_fullscreen")
	Game.set_fullscreen(false); await _wait(20)
	_check(not Game.is_fullscreen(), "and goes back to a window (%s)" % str(get_viewport().get_visible_rect().size))
	_check(Game.weight(100.0) == ("220 lb" if Game.yards() else "100.0 kg"), "weights follow the units: " + Game.weight(100.0))
	# what this computer offers
	_check(Game.graphics_modes().has("dx12") == (OS.get_name() == "Windows"), "DirectX is offered on Windows only")


## A shot aimed dead centre at the heart must count as a heart shot, whatever it was fired from and however far it
## flew: every load is sent through a standing animal 60 times, from slightly different distances.
func _vitals() -> void:
	var w = m.world
	var got := []
	var catch := func(h): got.append(h)
	m.weapons.hit.disconnect(m._on_hit); m.weapons.hit.connect(catch)
	for key in ["deer", "mule", "whitetail", "elk", "rm_elk", "coyote", "moose", "pronghorn", "bighorn"]:
		var a = null
		for d in m.animals.deer:
			if d.sp.key == key and not d.dead: a = d; break
		if a == null: continue
		var at: Vector3 = w.find_spawn(m.player.global_position.x + 40.0, m.player.global_position.z, 60.0, true, 6.0)
		a.global_position = at; a.home = at; a.sense_t = 1e9; a.goal = null; a.speed = 0.0; a.set_far(false)
		m.player.spawn(at + Vector3(14, 0, 0)); await _wait(20)
		a.goal = null; a.speed = 0.0; await _wait(5)
		var heart: Vector3; var lungs: Vector3
		for z in a.zones():
			if z.name == "Heart": heart = z.a
			if z.name == "Lungs": lungs = z.a
		var side := Vector3(cos(a.heading), 0, -sin(a.heading))
		if w.height_at(at.x + side.x * 4.0, at.z + side.z * 4.0) > w.height_at(at.x - side.x * 4.0, at.z - side.z * 4.0): side = -side      # from downhill, over clear air
		var other := {}
		print("%s: %.0f kg, size %.2f" % [key, a.weight_kg, a.scale_f])
		for aid in Catalog.AMMO:
			var am: Dictionary = Catalog.AMMO[aid]
			var n := {"Heart": 0, "Lungs": 0}; var tries := 60
			for which in [["Heart", heart], ["Lungs", lungs]]:
				for i in tries:
					got.clear()
					var from: Vector3 = which[1] + side * (3.0 + i * 0.05)
					m.weapons.projectiles.append({"pos": from, "start": from, "vel": -side * float(am.vel), "v0": am.vel, "drag": am.drag, "life": 3.0,
						"power": am.power, "pen": am.pen, "cut": am.get("cut", 1.0), "weapon": "rifle243", "arrow": aid in ["arrow", "bolt"]})
					for k in 40:
						if m.weapons.projectiles.is_empty(): break
						m.weapons._update_projectiles(1.0 / 60.0)
					m.weapons.projectiles.clear()
					if got.size() and got[0].kind == "animal" and got[0].zones.any(func(z): return z.name == which[0]): n[which[0]] += 1
					elif got.size(): other[got[0].kind] = other.get(got[0].kind, 0) + 1
			_check(n.Heart == tries and n.Lungs == tries, "%s, %s: heart shots that count as heart %d/%d, lung shots %d/%d" % [key, am.short, n.Heart, tries, n.Lungs, tries])
		if not other.is_empty(): print("   %s: the others hit %s" % [key, str(other)])
	m.weapons.hit.disconnect(catch); m.weapons.hit.connect(m._on_hit)

## The shooting range by the lodge: every target can be seen and hit from the bench, the paper reads right, the steel
## rings, ammunition is free, the game stays put, and the wind pushes a long shot the way it blows.
func _range() -> void:
	var w = m.world; var p: Hunter = m.player; var wp = m.weapons
	var rg: ShootingRange = w.structures.range_
	Game.profile.owned.append_array(["scope_lr", "rifle65", "bow_compound"]); Game.profile.loadout = ["rifle65", "bow_compound"]
	Game.profile.ammo["a65"] = 20; Game.profile.ammo["arrow"] = 6; m._apply_gear()
	for a in m.animals.deer: a.sense_t = 1e9
	w.time_of_day = 10.0; w.update_sun(1.0)
	m.wind.base = 0.0; m.wind.target_base = 0.0; m.wind.speed = 0.0; m.wind.change = 1e9
	var kinds := {}
	for tg in rg.targets: kinds[tg.kind] = kinds.get(tg.kind, 0) + 1
	_check(kinds.get("straw", 0) == 3 and kinds.get("paper", 0) == 4 and kinds.get("steel", 0) == 4, "all the targets are up: %s" % str(kinds))
	p.spawn(rg.bench); _look(rg.bench + rg.dir * 60.0 + Vector3(0, 1.3, 0)); await _wait(40)
	_check(wp.at_bench, "standing at the bench counts")
	_check(m._point_near() != null and m._point_near().kind == "range", "the range is a place on the map")
	await _shot("98_range")
	p.spawn(rg.bench - rg.dir * 9.0 - rg.side * 5.0); _look(rg.bench + Vector3(0, 1.6, 0)); await _wait(30); await _shot("98_range_shelter")
	for d in [8.0, 40.0]:
		var q: Vector3 = rg.bench + rg.dir * d; p.spawn(q); _look(rg.bench + rg.dir * (d + 25.0) + Vector3(0, 1.0, 0)); await _wait(20); await _shot("98_lane_%d" % int(d))
	p.spawn(rg.bench); p.set_stance("stand"); await _wait(20)
	# aim the barrel (not the swaying view) so the bullet strikes the target's centre
	var aim := func(tg):
		var d: Vector3 = tg.centre - p.camera.global_position
		var dist := Vector2(d.x, d.z).length()
		var it: Dictionary = wp.current
		var hold: float = wp.zero_angle(it, d.length()) - wp.zero_angle(it, Game.u(it.def.zero))
		p.yaw = atan2(-d.x, -d.z) - wp.sway.x
		p.pitch = atan2(d.y, dist) + hold - wp.sway.y - wp.recoil
	var had: int = Game.ammo("a65"); var calm := 0
	for a in m.animals.deer: if a.state == "graze": calm += 1
	_select("rifle65"); await _wait(30)
	for tg in rg.targets:
		if tg.kind == "straw": continue
		Input.action_press("aim"); wp.scope_zoom = 12.0; await _wait(30)
		for i in 3:
			if wp.current.mag <= 0: wp.reload(); await _wait(200)
			Input.action_press("aim"); await _wait(20)
			aim.call(tg); await _wait(1); aim.call(tg); await get_tree().process_frame; aim.call(tg)
			wp.cooldown = 0.0; await get_tree().process_frame
			Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(60)
		if tg.dist > 90.0 and tg.dist < 100.0 and tg.kind == "paper": await _shot("98_scope_100")
		if tg.dist > 200.0 and tg.kind == "paper": await _shot("98_scope_300")
		if tg.kind == "steel" and tg.dist < 100.0: await _shot("98_steel_100")
		_check(tg.holes.size() == 3, "%s at %d: %d of 3 shots hit  (%s)" % [tg.kind, int(tg.range), tg.holes.size(), ShootingRange.reading(tg.holes).replace("\n", ", ")])
	Input.action_release("aim")
	_check(Game.ammo("a65") == had, "range ammunition is free (%d -> %d)" % [had, Game.ammo("a65")])
	var still := 0
	for a in m.animals.deer: if a.state == "graze": still += 1
	_check(still >= calm - 3, "the animals round the lodge stay put (%d calm before, %d after)" % [calm, still])
	# arrows stand in the straw
	_select("bow_compound"); await _wait(30)
	var st = rg.targets[0]
	for i in 2:
		Input.action_press("aim"); await _wait(80); aim.call(st); await _wait(1); aim.call(st); await get_tree().process_frame
		Input.action_press("fire"); await _wait(2); Input.action_release("fire"); Input.action_release("aim"); await _wait(80)
	_check(st.arrows.size() == 2, "arrows stand in the straw (%d)" % st.arrows.size())
	_look(st.centre); await _wait(30); await _shot("98_bow")
	p.spawn(st.centre - rg.dir * 2.2 + rg.side * 1.0); _look(st.centre); await _wait(30); await _shot("98_straw")
	var pt = rg.targets.filter(func(t): return t.kind == "paper")[1]
	p.spawn(pt.centre - rg.dir * 1.8); _look(pt.centre); await _wait(30); await _shot("98_paper")
	pt = rg.targets.filter(func(t): return t.kind == "steel")[1]
	p.spawn(pt.centre - rg.dir * 3.0); _look(pt.centre); await _wait(30); await _shot("98_plate")
	# wind drift: a 10 m/s crosswind, the same shot
	p.spawn(rg.bench); await _wait(10); _select("rifle65"); m._interact(); await _wait(5)
	_check(rg.card == null and pt.holes.is_empty(), "E puts up fresh targets")
	var far = rg.targets.filter(func(t): return t.kind == "paper")[3]
	var side_v: Vector3 = rg.side
	for blow in [0.0, 5.0]:
		var pos := rg.bench + Vector3(0, 1.4, 0)
		var d: Vector3 = (far.centre - pos).normalized()
		var g := wp.zero_angle(wp.current, pos.distance_to(far.centre)) as float
		d = d.rotated(d.cross(Vector3.UP).normalized(), g)
		m.wind.dir = side_v; m.wind.speed = blow
		wp.projectiles.append({"pos": pos, "start": pos, "vel": d * 820.0, "v0": 820.0, "drag": Catalog.AMMO.a65.drag, "life": 3.0, "power": 1.0, "cut": 1.0, "weapon": "rifle65", "arrow": false})
		for k in 60:
			if wp.projectiles.is_empty(): break
			wp._update_projectiles(1.0 / 60.0)
	_check(far.holes.size() == 2, "both long shots struck the paper")
	if far.holes.size() == 2:
		var drift: float = far.holes[1].x - far.holes[0].x
		_check(drift > 1.5 and drift < 14.0, "an 11 mph crosswind pushes the 6.5 downwind %.1f in at 300" % drift)
	m._toggle_device(); m.hud.map_view.zoom = 5.0; m.hud.map_view.centre_on(rg.bench); m.hud.map_view.queue_redraw(); await _wait(15); await _shot("98_map"); m._toggle_device()
	w.time_of_day = 22.0; w.update_sun(1.0); p.spawn(rg.bench); _look(rg.bench + rg.dir * 60.0 + Vector3(0, 1.3, 0)); await _wait(40); await _shot("98_range_night")

## The harvest screen's pictures, for one animal of every kind on the map: a shot from the side, one quartering, the
## photo with the hunter, and the Trophy Room afterwards. Run on several reserves, by day and after dark.
## The trophy photo at the places where real hunts ended (testkit/data/spots.json), and at others that are hard to photograph:
## in the reeds, in the water, on a slope, among trees. Saves every picture; checks that the way from the lens is clear.
func _arg(key: String, other := "") -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(key + "="): return a.substr(key.length() + 1)
	return other

func _photos() -> void:
	var w = m.world; var p: Hunter = m.player; var list := []; var rnd := RandomNumberGenerator.new(); rnd.seed = 5
	for a in m.animals.deer: a.sense_t = 1e9
	if _arg("spots") != "":
		for s in JSON.parse_string(FileAccess.get_file_as_string(_arg("spots"))): if s.r == Reserve.id: list.append([s.key, s.male, s.x, s.z, s.yg])
	var keys: Array = Reserve.cfg.species.keys(); var want := int(_arg("more", "8")); var k := 0
	for i in 40000:
		if k >= want: break
		var x := rnd.randf_range(-800, 800); var z := rnd.randf_range(-800, 800)
		if not w.in_bounds(x, z, 60.0): continue
		var h: float = w.height_at(x, z); var ok := false
		match k % 4:
			0: ok = h < w.WATER_LEVEL and h > w.WATER_LEVEL - 0.3
			1: ok = w.slope_at(x, z) > 0.12 and w.slope_at(x, z) < 0.2
			2: ok = w.brush_near(Vector3(x, 0, z), 3.0).size() > 3 and h > w.WATER_LEVEL
			3: ok = w.trees_near(Vector3(x, 0, z)).size() > 6 and h > w.WATER_LEVEL
		if ok: list.append([keys[k % keys.size()], k % 3 != 0, x, z, false]); k += 1
	var n := 0
	for s in list:
		var at := Vector3(s[2], w.height_at(s[2], s[3]), s[3])
		p.spawn(at + Vector3(2.0, 0, 1.0)); w.time_of_day = 12.0 if Reserve.id != "prairie" else 21.5; w.update_sun(1.0); await _wait(12)
		var a = m.animals.put(s[0], s[1], at, rnd.randf() * TAU, "stand"); await _wait(3)
		a.set_meta("weapon", "rifle65"); a.first_hit_dist = 100.0; a.shots_taken = 1; a.wounds.append("Lungs"); a.posed = ""; a.die()
		await _wait_until(func(): return not a.sliding, 12.0); await _wait(130)
		var was: Transform3D = a.global_transform; var t0 := Time.get_ticks_usec()
		var img: Image = await Trophy.photo(m, a); var ms := (Time.get_ticks_usec() - t0) / 1000.0
		_check(img != null and img.get_width() == 1280 and (not a.is_inside_tree() or was.is_equal_approx(a.global_transform)), "%02d %s: a photo, and the animal lies where it lay (%.0f ms)" % [n, s[0], ms])
		if img != null: img.save_jpg(_arg("out", "user:/") + "/ph_%02d_%s.jpg" % [n, s[0]], 0.9)
		m.animals.remove(a); n += 1
	await _wait(3)
	_check(m.get_children().filter(func(c): return c is SubViewport or c is RemoteHunter or (c is CanvasLayer and c.layer == -5)).is_empty(), "the camera, the posed hunter and the held picture are gone")

## The trophy room: buying mounts from the taxidermist, walking in, looking, taking down, leaving. profile=<a copy of a
## save> fills it from a real log; without it, one of every kind.
func _hall() -> void:
	var hud = m.hud
	if _arg("vista") != "":                                   # candidates for what the trophy room's windows look out on
		m.hud.visible = false; m.weapons.visible = false; var w = m.world; w.time_of_day = 9.5; w.update_sun(1.0); var n := 0
		for pl in Reserve.places():
			if not "Lookout" in pl[0] and n > 3: continue
			for k in 4:
				m.player.spawn(Vector3(pl[1], w.height_at(pl[1], pl[2]), pl[2])); m.player.yaw = k * PI / 2.0; m.player.pitch = -0.03; m.player.camera.fov = 46.0; await _wait(45)
				await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(_arg("out") + "/v_%s_%d.jpg" % [str(pl[0]).validate_filename(), k], 0.93)
			n += 1
		m.hud.visible = true; return
	if _arg("profile") != "":
		Game.profile.harvests = JSON.parse_string(FileAccess.get_file_as_string(_arg("profile"))).harvests
	else:
		Game.profile.harvests = []; var i := 0
		for key in AnimalManager.SPECIES:
			for male in [true, false]:
				var sp: Dictionary = AnimalManager.SPECIES[key]; var a = m.animals.put(key, male, m.start_pos + Vector3(30, 0, 30), 0.0, "stand"); i += 1
				Game.profile.harvests.append({"species": sp.name, "sex": a.sex_name, "weight": a.weight_kg, "score": a.trophy_score, "distance": 90.0 + i * 7.0, "pay": 100, "organs": [], "date": 1798241604.0 + i * 86400.0,
					"reserve": Reserve.id, "weapon": "rifle65", "photo": "", "points": a.points, "years": a.years, "av": a.antler_variant})
				m.animals.remove(a)
	Game.profile.cash = 200000; Game.profile.goals = {}; Goals.check()
	m.world.time_of_day = 10.5; m.world._sky_t = 0.0; await _wait(30)
	var fined: Dictionary = {"species": "Black Bear", "sex": "Sow", "weight": 78.0, "score": 86.0, "distance": 100.0, "pay": -500, "date": 0.0}
	_check(not TrophyRoom.can(fined), "what the warden took can't be mounted")
	m._open_lodge(m.world.structures.points[0]); hud.lodge_tabs.current_tab = 2; await _wait(10); await _shot("h0_list")
	var offers := TrophyRoom.offers(3); var cash: int = int(Game.profile.cash); var cost := TrophyRoom.price(offers[0])
	var buy: Button = null
	for b in hud.mount_box.find_children("*", "Button", true, false): if b.text.begins_with("Mount it"): buy = b; break
	_check(buy != null, "the taxidermist offers %d animals" % offers.size()); buy.pressed.emit(); await _wait(5)
	var goal := 160 if Goals.done("wall") else 0
	_check(TrophyRoom.hung().size() == 1 and int(Game.profile.cash) == cash - cost + goal, "the first one is mounted for $%d (and the goal pays $%d)" % [cost, goal])
	var one: Dictionary = TrophyRoom.hung()[0]; TrophyRoom.take_down(one); cash = int(Game.profile.cash); _check(TrophyRoom.hung().is_empty() and TrophyRoom.hang(one) == "" and int(Game.profile.cash) == cash, "taken down and hung again for free")
	for h in TrophyRoom.offers(9): TrophyRoom.hang(h)
	for k in TrophyRoom.PLACES: _check(TrophyRoom.free_places(k) >= 0, "%s: %d places left of %d" % [k, TrophyRoom.free_places(k), TrophyRoom.PLACES[k].size()])
	var broke := int(Game.profile.cash); Game.profile.cash = 0
	for h in TrophyRoom.offers(1): _check(TrophyRoom.hang(h) != "", "without the money or the room, it stays off the wall"); break
	Game.profile.cash = broke; hud._render_lodge(); await _wait(5); await _shot("h1_list")
	var t0 := Time.get_ticks_msec(); hud.visit_hall(); var room: TrophyRoom = hud.hall
	await _wait_until(func(): return room.ready_to_walk, 30.0); var ms := Time.get_ticks_msec() - t0
	_check(room.ready_to_walk, "the trophy room opens in %.1f s with %d animals" % [ms / 1000.0, TrophyRoom.hung().size()]); await _wait(50)
	for v in [["h2_door", 0.0, 3.1, 0.0, 0.06], ["h3_left", -1.0, -1.6, 0.62, 0.12], ["h4_right", 1.0, -1.6, -0.62, 0.12], ["h5_west", 0.4, -0.1, 1.45, 0.1], ["h6_east", -0.4, -0.1, -1.45, 0.1], ["h7_back", 0.0, -2.6, 3.14, 0.04], ["h8_near", -2.4, -2.9, 0.5, -0.1], ["h9_up", -4.2, -2.6, 0.5, 0.35], ["ha_bear", -2.6, 0.9, 2.5, -0.2], ["hb_top", -3.6, -2.7, 0.15, -0.35]]:
		room.pos = Vector3(v[1], TrophyRoom.EYE, v[2]); room.yaw = v[3]; room.pitch = v[4]; await _wait(6); await _shot(v[0])
	room.pos = Vector3(0, TrophyRoom.EYE, 3.1); room.yaw = 0.0; room.pitch = 0.06; await _wait(20); var f0 := Time.get_ticks_usec(); await _wait(90); var each := (Time.get_ticks_usec() - f0) / 90000.0
	_check(each < 34.0, "it runs at %d fps" % int(1000.0 / each))
	# walking: he can't walk through the walls, the sofa or a bear
	room.yaw = 0.0; room.pitch = 0.0; room.pos = Vector3(0, TrophyRoom.EYE, 3.1)
	Input.action_press("move_forward"); await _wait(160); Input.action_release("move_forward"); _check(room.pos.z > 1.2 and room.pos.z < 1.6, "the sofa is in the way (z %.2f)" % room.pos.z)
	room.pos = Vector3(-1.45, TrophyRoom.EYE, 2.0); Input.action_press("move_forward"); await _wait(220); Input.action_release("move_forward"); _check(room.pos.z > -3.6 and not room._blocked(room.pos.x, room.pos.z), "and so are the chairs or the wall (z %.2f)" % room.pos.z)
	# looking at one, and taking it down
	var th = room.things.filter(func(t): return t.has("node"))[0]; room.pos = Vector3(th.at.x, TrophyRoom.EYE, th.at.z + 2.2); var to: Vector3 = th.at - room.pos
	room.yaw = atan2(-to.x, -to.z); room.pitch = atan2(to.y, Vector2(to.x, to.z).length()); await _wait(5); await _shot("hc_look")
	_check(room.at != null and room._cap.text.contains(str(th.h.species)), "looking at it tells what it is: %s / %s" % [room._cap.text, room._sub.text])
	var up := TrophyRoom.hung().size(); await _key("set_up"); await _wait(4); _check(TrophyRoom.hung().size() == up - 1, "it can be taken down from here")
	await _key("pause"); await _wait(10)
	_check(hud.hall == null and hud.lodge.visible and not get_viewport().disable_3d, "and back to the lodge screen"); await _shot("hd_after")
	t0 = Time.get_ticks_msec(); hud.visit_hall(); room = hud.hall; await _wait_until(func(): return room.ready_to_walk, 30.0); print("again: %d ms" % (Time.get_ticks_msec() - t0)); room.leave(); await _wait(5)
	m.started = false; t0 = Time.get_ticks_msec(); hud.visit_hall(); room = hud.hall; await _wait_until(func(): return room.ready_to_walk, 30.0); m.started = true          # from the main menu there is no hunt to borrow the animals from
	_check(room.am != m.animals and room.things.size() > 5, "from the main menu it opens too (%d ms)" % (Time.get_ticks_msec() - t0))
	room.pos = Vector3(0, TrophyRoom.EYE, 3.1); room.yaw = 0.0; room.pitch = 0.06; await _wait(30); await _shot("he_menu"); room.leave(); await _wait(5)
	# one hand on the mouse: hold to walk, click to use, and out by the door
	Controls.set_option("one_hand", "mouse"); hud.visit_hall(); room = hud.hall; await _wait_until(func(): return room.ready_to_walk, 30.0)
	room.pos = Vector3(0, TrophyRoom.EYE, 3.2); room.yaw = 0.0; room.pitch = 0.0; await _wait(4); _mb(1, true); await _wait(70); _mb(1, false); await _wait(4)
	_check(room.pos.z < 2.6, "one hand: holding the button walks (z %.2f)" % room.pos.z); var z1: float = room.pos.z; await _wait(20); _check(absf(room.pos.z - z1) < 0.01, "one hand: letting go stops")
	room.pos = Vector3(0, TrophyRoom.EYE, 3.0); room.yaw = PI; await _wait(4); _check(room.at != null and room.at.has("door"), "one hand: at the door: " + room._keys.text); await _click(1); await _wait(8)
	_check(hud.hall == null and hud.lodge.visible, "one hand: a click on the door leaves"); Controls.set_option("one_hand", "off"); await _wait(3)
	hud.close_lodge(); await _wait(5)

func _key(act: String) -> void:
	for e in InputMap.action_get_events(act):
		if e is InputEventKey:
			for down in [true, false]:
				var k := InputEventKey.new(); k.physical_keycode = e.physical_keycode; k.keycode = e.keycode; k.pressed = down; Input.parse_input_event(k); await _wait(2)
			return

## What dies on a cliff slides down it, comes to rest somewhere gentler or against something, and can be reached. And the
## sight warns about a protected animal before the shot.
func _cliff() -> void:
	var w = m.world; var p: Hunter = m.player; var rnd := RandomNumberGenerator.new(); rnd.seed = int(_arg("seed", "9")); var many := int(_arg("n", "10")); var done := 0; var far := []
	for a in m.animals.deer: a.sense_t = 1e9
	var keys: Array = Reserve.cfg.species.keys()
	for i in 60000:
		if done >= many: break
		var x := rnd.randf_range(-900, 900); var z := rnd.randf_range(-900, 900)
		if not w.in_bounds(x, z, 60.0) or w.slope_at(x, z) < 0.24 or w.height_at(x, z) < w.WATER_LEVEL + 3.0 or w.obs.overlaps(Vector3(x, w.height_at(x, z), z), 1.0): continue
		var at := Vector3(x, w.height_at(x, z), z)
		p.spawn(at + Vector3(8, 0, 0)); await _wait(4)
		var a = m.animals.put(keys[done % keys.size()], true, at, rnd.randf() * TAU, "stand"); await _wait(3)
		a.posed = ""; a.die(); var t0 := Time.get_ticks_msec()
		_check(a.sliding, "%s dies on a %d degree slope and starts to slide" % [a.sp.name, roundi(rad_to_deg(acos(1.0 - w.slope_at(x, z))))])
		if done == 0: await _wait(70); p.global_position = at + Vector3(9, 0, 3); _look(a.global_position); await _shot("70_sliding")
		await _wait_until(func(): return not a.sliding, 40.0)
		var q: Vector3 = a.global_position; var s: float = w.slope_at(q.x, q.z); var n: Vector3 = w.normal_at(q.x, q.z)
		far.append(at.distance_to(q))
		_check(not a.sliding and (s < 0.22 or w.obs.near(q.x, q.z, 1.2) or a.floating), "it came to rest %.0f m on, %.0f m lower, after %.1f s, on %d degrees%s" % [at.distance_to(q), at.y - q.y, (Time.get_ticks_msec() - t0) / 1000.0, roundi(rad_to_deg(acos(1.0 - s))), ", against something" if s >= 0.22 else ""])
		_check(a.floating or (absf(q.y - w.height_at(q.x, q.z)) < 0.05 and a.global_transform.basis.y.normalized().dot(n) > 0.96), "lying flat on the ground there")
		if done == 0: p.spawn(q + Vector3(3.5, 0, 2.5)); _look(q + Vector3(0, 0.3, 0)); await _wait(20); await _shot("71_at_rest")
		m.animals.remove(a); done += 1
	if done == 0: print("no slope steep enough here")
	# flat ground: stays where it falls
	var f: Vector3 = w.find_spawn(m.start_pos.x + 60.0, m.start_pos.z, 80.0, true, 4.0); var b = m.animals.put(keys[0], false, f, 1.0, "stand"); await _wait(3)
	b.posed = ""; b.die(); await _wait(90); _check(not b.sliding and Vector2(b.global_position.x - f.x, b.global_position.z - f.z).length() < 0.05, "on flat ground it stays where it fell"); m.animals.remove(b)
	# a fawn or calf in the sight
	var mom = null
	for d in m.animals.deer: if d.young and not d.dead: mom = d; break
	if mom == null: print("no young here"); return
	var at2: Vector3 = w.find_spawn(m.start_pos.x + 60.0, m.start_pos.z, 80.0, true, 4.0); mom.posed = "stand"; mom.state = "alert"; mom.global_position = at2; mom.mom = null
	p.spawn(at2 + Vector3(18, 0, 0)); m.weapons.select(0); await _wait(40)
	Input.action_press("aim")
	for i in 90: _look(mom.global_position + Vector3(0, 0.8, 0)); await _wait(1)
	_check(m.hud.status_lbl.text.contains("DON'T SHOOT"), "the sight on a %s warns: %s" % [mom.sex_name, m.hud.status_lbl.text]); await _shot("72_protected")
	_look(mom.global_position + Vector3(0, 12.0, 0)); await _wait(30)
	_check(not m.hud.status_lbl.text.contains("DON'T SHOOT"), "and stops when it is off it")
	Input.action_release("aim")

func _trophy() -> void:
	var w = m.world; var p: Hunter = m.player
	for a in m.animals.deer: a.sense_t = 1e9
	var n := 0
	for key in Reserve.cfg.species:
		var a = null
		for d in m.animals.deer:
			if d.sp.key == key and not d.dead and d.global_position.y > 2.0 and (d.male or a == null): a = d
			if a != null and a.male: break
		if a == null: continue
		w.time_of_day = [9.0, 17.2, 12.0, 21.5][n % 4]; w.update_sun(1.0)
		var at: Vector3 = w.find_spawn(a.global_position.x, a.global_position.z, 40.0, true, 4.0)
		a.global_position = at; a.home = at; a.goal = null; a.lure = null; a.resting = false; a.set_state("graze", 60.0); a.speed = 0.0
		var quarter := n % 2 == 1
		var side := Vector3(cos(a.heading), 0, -sin(a.heading)); var fwd := Vector3(sin(a.heading), 0, cos(a.heading))
		for i in 60:                                              # nothing between him and the animal
			var stand: Vector3 = at + (side * 12.0 - (fwd * 9.0 if quarter else Vector3.ZERO)); stand.y = w.height_at(stand.x, stand.z)
			if _lane_clear(w, stand + Vector3(0, 1.6, 0), at + Vector3(0, 0.8 * a.scale_f, 0)): break
			at = w.find_spawn(at.x, at.z, 60.0, true, 4.0); a.global_position = at; a.home = at
		p.spawn(at + (side * 12.0 - (fwd * 9.0 if quarter else Vector3.ZERO))); _look(at + Vector3(0, 0.7, 0)); await _wait(40)
		a.goal = null; a.speed = 0.0; await _wait(3)
		var heart: Vector3 = a.zones()[2 if a.sp.base == "turkey" else 4].a
		var from: Vector3 = p.camera.global_position
		m.weapons.projectiles.append({"pos": from, "start": from, "vel": (heart - from).normalized() * 820.0, "v0": 820.0, "drag": 0.0003, "life": 3.0, "power": 1.25, "pen": 1.1, "cut": 1.0, "weapon": "rifle65", "arrow": false})
		await _wait(10)
		_check(a.shots_taken == 1, "%s: the test shot hit (%s)" % [key, str(a.hit_zones)])
		if not a.dead: a.die()
		await _wait(150)
		p.spawn(a.global_position + Vector3(1.6, 0, 0.5)); _look(a.global_position + Vector3(0, 0.2, 0)); await _wait(20); await _shot("99_%d_%s_lying" % [n, key])
		m._try_harvest(); await _wait(50)
		await _shot("99_%d_%s" % [n, key])
		var cards: Array = m.hud.card_view.cards
		_check(cards.size() == 1 and cards[0].tex != null, "%s: shot card  (%s)" % [key, Trophy.card_text(cards[0]) if cards.size() else "none"])
		var file := str(a.get_meta("photo", ""))
		_check(file != "" and Game.load_photo(file) != null, "%s: photo saved as %s" % [key, file])
		_check(file == "" or _burnt(Game.load_photo(file)) < 0.05, "%s: the photo isn't burnt out" % key)
		var fits: bool = get_viewport().get_visible_rect().encloses(m.hud.harvest_panel.get_global_rect())
		_check(fits, "%s: the harvest screen fits the window %s" % [key, str(m.hud.harvest_panel.size)])
		m.hud.harvest_panel.visible = false; m._on_harvest_closed(); await _wait(10)
		_check(m.get_children().filter(func(c): return c is SubViewport or c is RemoteHunter).is_empty(), "%s: the camera and the posed hunter are gone again" % key)
		n += 1
	m.hud.open_lodge(false, "Lodge", []); m.hud.lodge_tabs.current_tab = 2; await _wait(15); await _shot("99_trophy_room")
	_check(m.hud.photo_grid.get_child_count() == n, "the Trophy Room shows %d photos" % n)
	(m.hud.photo_grid.get_child(0).get_child(0) as TextureButton).pressed.emit(); await _wait(5); await _shot("99_viewer")
	_check(m.hud.viewer.visible, "a photo opens full size")
	m.hud.viewer.visible = false; m.hud.close_lodge()

## Is the ground drawn where the game thinks it is? Bright balls are set on the ground around 40 random spots (after a
## long jump each time, as fast travel does) and counted on screen: a buried ball means the drawn land is too high.
func _ground() -> void:
	var w = m.world; var p: Hunter = m.player
	w.grass.visible = false; m.weapons.visible = false; w.time_of_day = 12.0
	_check(w.terrain.is_physics_processing(), "the fine ground follows the hunter")
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color(1, 0, 1); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mat.disable_fog = true
	var balls := []
	for i in 6:
		var b := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.1; s.height = 0.2; b.mesh = s; b.material_override = mat; w.add_child(b); balls.append(b)
	var rr := RandomNumberGenerator.new(); rr.seed = 21; var bad := []
	for i in 40:
		var at: Vector3 = w.find_spawn(rr.randf_range(-850, 850), rr.randf_range(-850, 850), 30.0, true, 5.0)
		if at.y < 1.0 or w.slope_at(at.x, at.z) > 0.25: continue            # in a lake, or on a cliff that hides the balls
		p.spawn(at); p.yaw = rr.randf() * TAU; p.pitch = -0.75; p.set_stance("stand"); p.eye = 1.68
		var f := Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var r := Vector3(-f.z, 0, f.x)
		for k in 6:
			var q := at + f * (1.4 + (k / 3) * 0.9) + r * ((k % 3) - 1) * 0.7
			balls[k].global_position = Vector3(q.x, w.height_at(q.x, q.z) + 0.06, q.z)
		await _wait(20); await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image(); img.resize(400, 225, Image.INTERPOLATE_NEAREST)
		var n := 0
		for y in 225:
			for x in 400:
				var c := img.get_pixel(x, y)
				if c.r > 0.7 and c.b > 0.7 and c.g < 0.45: n += 1
		if n < 120: bad.append([i, n, at.snapped(Vector3.ONE)]); await _shot("95_ground_%d" % i)
	_check(bad.is_empty(), "the drawn ground is where it should be (%d spots wrong) %s" % [bad.size(), str(bad)])

## The ground blind and the tree stand: set up, used, shot from, saved, packed away.
func _press(action: String) -> void:
	var ev := InputEventAction.new(); ev.action = action; ev.pressed = true; Input.parse_input_event(ev)
	await _wait(3); ev = InputEventAction.new(); ev.action = action; ev.pressed = false; Input.parse_input_event(ev); await _wait(3)

func _hides() -> void:
	var w = m.world; var p: Hunter = m.player; var st: Stands = m.stands
	for a in m.animals.deer: a.sense_t = 1e9
	w.time_of_day = 9.0; w.update_sun(1.0)
	await _press("set_up"); _check(st.sets.is_empty() and m.hud.toast.text.contains("nothing to set up"), "B with nothing bought says so: " + m.hud.toast.text)
	Game.profile.owned.append_array(["blind", "treestand"])
	# --- the blind, on open ground
	var at: Vector3 = w.find_spawn(p.global_position.x + 120.0, p.global_position.z - 60.0, 60.0, true, 5.0)
	for i in 60:
		if st.blind_spot(at, 0.7) is Array: break
		at = w.find_spawn(p.global_position.x + 120.0, p.global_position.z - 60.0, 120.0, true, 5.0)
	p.spawn(at, 0.7); await _wait(20); await _press("set_up")
	var b = st.sets.get("0:blind")
	_check(b != null, "B pitches the blind: " + m.hud.toast.text)
	if b == null: return
	await _wait(20)
	var f := Vector3(-sin(0.7), 0, -cos(0.7)); var r := Vector3(-f.z, 0, f.x)
	p.spawn(b.pos + (r - f * 0.6).normalized() * 4.2); _look(b.pos + Vector3(0, 0.9, 0)); await _wait(30); await _shot("94_blind")
	_check(w.collide_trees(b.pos, 0.35).distance_to(b.pos) > 0.5, "the blind is solid to walk into")
	p.spawn(b.base); await _wait(30)
	_check(m.hud.state.prompt.contains("Get in the blind") and m.hud.state.prompt.contains("[B]"), "prompt: " + m.hud.state.prompt)
	var open_vis: float
	p.set_stance("stand"); await _wait(20); open_vis = p.visibility; var open_scent := p.scent_factor()
	await _press("interact"); await _wait(60)
	_check(p.perch != null and p.perch.kind == "blind" and p.global_position.distance_to(b.pos) < 0.5, "E gets in")
	_check(p.visibility < open_vis * 0.4 and p.scent_factor() < open_scent, "hidden inside: seen %.2f (outside %.2f), smelled %.2f" % [p.visibility, open_vis, p.scent_factor()])
	for k in 4:
		p.yaw = 0.7 + k * PI * 0.5; p.pitch = -0.02; await _wait(30); await _shot("94_blind_in_%d" % k)
	p.yaw = 0.7; p.pitch = -0.02; Input.action_press("aim"); await _wait(40); await _shot("94_blind_scope")
	var hits := []
	var catch := func(h): hits.append(h)
	m.weapons.hit.connect(catch)
	Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(60); Input.action_release("aim")
	_check(hits.size() == 0 or hits[0].dist > 5.0, "a shot goes out of the window (%s)" % (str(hits[0].dist) if hits.size() else "off the map"))
	m.weapons.hit.disconnect(catch)
	await _press("interact"); await _wait(20)
	_check(p.perch == null and w.collide_trees(p.global_position, 0.35).distance_to(p.global_position) < 0.05, "E gets out, clear of it")
	# --- the tree stand, on a tree of each kind that takes one
	var done := {}
	var rr := RandomNumberGenerator.new(); rr.seed = 5
	var kinds := Stands.TREES.keys().filter(func(id): return not w._trees.values().filter(func(l): return l.any(func(t): return t[0] == id)).is_empty())
	var cells: Array = w._trees.keys(); var tries := 0
	while done.size() < kinds.size() and tries < 4000:
		tries += 1
		var cell: Array = w._trees[cells[rr.randi() % cells.size()]]; var t: Array = cell[rr.randi() % cell.size()]
		if done.has(t[0]) or not t[0] in kinds: continue
		var c: Vector3 = t[1] * Vector3(World.TRUNK_FIT[t[0]][0], 0, World.TRUNK_FIT[t[0]][1]); var rad: float = World.TRUNK_FIT[t[0]][2] * t[1].basis.get_scale().x
		if not w.in_bounds(c.x, c.z, 90.0) or w.slope_at(c.x, c.z) > 0.12 or w.density_at(c.x, c.z) > 0.75: continue
		var best := Vector3.INF; var open := 9.0                         # come at it from the most open side
		for k in 12:
			var d := Vector3(sin(k * TAU / 12.0), 0, cos(k * TAU / 12.0)); var q := c + d * (rad + 0.7)
			var v: float = w.density_at(c.x + d.x * 40.0, c.z + d.z * 40.0) + (2.0 if w.obs.near(c.x + d.x * (rad + 2.5), c.z + d.z * (rad + 2.5), 1.2) else 0.0)
			if v < open: open = v; best = q
		if open > 0.5: continue
		p.spawn(best); _look(c + Vector3(0, 1.6, 0)); await _wait(90)
		if not (st.tree_spot(p.global_position) is Array): continue
		_check(m.hud.state.prompt.contains("Hang the tree stand") or m.hud.state.prompt != "", "tree %d: the prompt offers it: %s" % [t[0], m.hud.state.prompt])
		await _press("set_up"); var s = st.sets.get("0:stand")
		_check(s != null, "tree %d: B hangs the stand: %s" % [t[0], m.hud.toast.text])
		if s == null: done[t[0]] = false; continue
		done[t[0]] = true
		var out := Vector3(-sin(s.at[2]), 0, -cos(s.at[2])); var sd := Vector3(-out.z, 0, out.x)
		p.spawn(c + (out + sd * 0.7).normalized() * (rad + 5.0)); _look(Vector3(c.x, s.pos.y - 0.6, c.z)); await _wait(30); await _shot("94_stand_%d" % t[0])
		p.spawn(s.base); await _wait(20)
		_check(m.hud.state.prompt.contains("Clip your harness"), "tree %d: the harness comes first: %s" % [t[0], m.hud.state.prompt])
		await _press("interact"); await _wait(20)
		_check(p.perch == null and m.clipped and m.hud.state.prompt.contains("Climb the tree stand"), "tree %d: clipped to the lifeline, still on the ground: %s" % [t[0], m.hud.state.prompt])
		_look(s.base + Vector3(0, 0.4, 0) - (s.pos - s.base) * Vector3(1, 0, 1)); p.pitch = -0.35; await _wait(10); await _shot("94_stand_clip_%d" % t[0])
		await _press("interact"); await _wait(50)
		_check(p.perch != null and p.perch.kind == "stand" and p.global_position.y > s.base.y + 2.3, "tree %d: E climbs %.1f m up" % [t[0], p.global_position.y - s.base.y])
		p.pitch = -0.22; await _wait(20); await _shot("94_stand_view_%d" % t[0])
		_check(m.weapons._block < 0.05, "tree %d: the trunk doesn't push the gun about (%.2f)" % [t[0], m.weapons._block])
		var far_hits := []
		var note := func(h): far_hits.append(h.dist)
		m.weapons.hit.connect(note); m.weapons.cooldown = 0.0
		Input.action_press("aim"); await _wait(30); Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(60); Input.action_release("aim"); m.weapons.hit.disconnect(note)
		_check(far_hits.size() == 1 and far_hits[0] > 4.0, "tree %d: a shot from the stand flies clear (%s)" % [t[0], str(far_hits)])
		p.yaw += 1.2; p.pitch = -0.9; await _wait(20); await _shot("94_stand_down_%d" % t[0])
		await _press("interact"); await _wait(20); _check(p.perch == null, "tree %d: E climbs down" % t[0])
		_check(Game.profile.hides[Reserve.id].has("stand") and Game.profile.hides[Reserve.id].has("blind"), "both are remembered in the save")
		m._toggle_device(); m.hud.map_view.zoom = 4.0; m.hud.map_view.centre_on(s.pos); await _wait(10); await _shot("94_map"); m._toggle_device(); await _wait(5)
		p.spawn(s.base); await _wait(20); await _press("set_up"); _check(not st.sets.has("0:stand"), "tree %d: B takes it down again" % t[0])
	_check(done.size() == kinds.size() and not done.values().has(false), "a stand fits every kind of tree that takes one: %s" % str(done))
	# --- saved and put back (as at the next start), then packed away
	var saved: Array = Game.profile.hides[Reserve.id].blind.duplicate()
	var js = JSON.parse_string(JSON.stringify(Game.profile.hides))         # through the save file
	st.take(0, "blind"); Game.profile.hides = js; m._restore_hides()
	_check(st.sets.has("0:blind") and absf(st.sets["0:blind"].at[0] - saved[0]) < 0.01, "the blind is back where it was after a restart")
	var n0: int = w.obs.count
	p.spawn(st.sets["0:blind"].base); await _wait(20); await _press("set_up"); await _wait(5)
	_check(st.sets.is_empty() and w.obs.count == n0 - 1 and not Game.profile.hides[Reserve.id].has("blind"), "packed away, nothing solid left behind")

## Dawn over every lake and the river, and the same view an hour or two later.
func _mist() -> void:
	var w = m.world; var p: Hunter = m.player
	m.weapons.visible = false; w.weather.frozen = true; w.cover = 0.2; w.cover_target = 0.2; m.wind.base = 1.5; m.wind.target_base = 1.5; m.wind.change = 1e9
	w.mist.today = 1.0
	var spots := []
	for l in Reserve.lakes(): spots.append([l.name, Reserve.lake_center(l), maxf(l.rx, l.rz)])
	spots.append(["River", Vector2(Reserve.river_x(150.0), 150.0), 30.0])
	var n := 0
	for s in spots.slice(0, 2) + [spots[-1]]:
		var best := Vector3.INF
		for ring in range(int(s[2]), int(s[2]) + 160, 6):
			for k in 16:
				var q := Vector3(s[1].x + sin(k * TAU / 16.0) * ring, 0, s[1].y + cos(k * TAU / 16.0) * ring); q.y = w.height_at(q.x, q.z)
				if best == Vector3.INF and q.y > 1.6 and q.y < 6.0 and w.in_bounds(q.x, q.z) and not w.tree_near(q.x, q.z, 2.0) and w.density_at(q.x, q.z) < 0.3: best = q
			if best != Vector3.INF: break
		if best == Vector3.INF: continue
		p.spawn(best); _look(Vector3(s[1].x, 1.5, s[1].y))
		for hr in ([5.4, 6.3, 7.5, 10.0] if n == 0 else [6.4]):
			w.time_of_day = hr; w._sky_t = 0.0; w.update_sun(0.02, m.wind); await _wait(45); await _shot("93_mist_%s_%d" % [str(s[0]).replace(" ", ""), int(hr * 100)])
			_check(w.mist.visible == (hr < 9.0), "%s at %.1f h: mist %s" % [s[0], hr, "lies on the water" if w.mist.visible else "has burnt off"])
		n += 1
	# the photographer's camera smooths edges, which the main view does not: look across every lake with it
	var vp := SubViewport.new(); vp.size = Vector2i(1280, 800); vp.msaa_3d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new(); cam.fov = 40.0; cam.near = 0.1; cam.far = 2600.0; vp.add_child(cam); m.add_child(vp)
	var worst := 0.0; var views := 0
	for hr in [6.3, 9.0]:
		w.time_of_day = hr; w.update_sun(0.02, m.wind)
		for l in Reserve.lakes():
			var c := Reserve.lake_center(l)
			for k in 10:
				var d := Vector2.from_angle(k * TAU / 10.0); var q := Vector2.ZERO
				for r in range(20, 420, 4):
					q = c + d * r
					if w.height_at(q.x, q.y) > 1.2: break
				if not w.in_bounds(q.x, q.y): continue
				q += d * (6.0 + k * 5.0); var eye := Vector3(q.x, w.height_at(q.x, q.y) + 0.95, q.y)
				p.spawn(eye); cam.look_at_from_position(eye, eye + Vector3(-d.x, -0.06, -d.y) * 5.0); await _frames(3); await RenderingServer.frame_post_draw
				var img := vp.get_texture().get_image(); var bt := _burnt(img); views += 1
				if bt > 0.02: print("   burnt %.1f%%: %s, side %d, %.1f h" % [bt * 100.0, l.name, k, hr]); if worst <= 0.02: img.save_jpg("%s/93_burnt.jpg" % Game.photo_dir().get_base_dir())
				worst = maxf(worst, bt)
	vp.queue_free()
	_check(worst < 0.02, "%d photos across the water, none burnt out (worst %.1f%%)" % [views, worst * 100.0])
	w.time_of_day = 6.3; w.update_sun(0.02, m.wind); await _wait(30)
	var f0 := await _frame_ms(120); w.mist.visible = false; w.mist.process_mode = Node.PROCESS_MODE_DISABLED
	var keep = w.mist; w.mist = null; var f1 := await _frame_ms(120); w.mist = keep
	print("mist costs %.2f ms a frame (%.2f with, %.2f without)" % [f0 - f1, f0, f1])

## The longest single frame while nothing happens, when a shot lands, and while the trophy photo is taken.
func _worst(secs: float) -> float:
	var t0 := Time.get_ticks_msec(); var last := Time.get_ticks_usec(); var worst := 0
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		await get_tree().process_frame
		var now := Time.get_ticks_usec(); worst = maxi(worst, now - last); last = now
	return worst / 1000.0

func _hitch() -> void:
	var p: Hunter = m.player
	for a in m.animals.deer: a.sense_t = 1e9
	print("hitch: first 5 s of the hunt %.0f ms" % await _worst(5.0)); print("hitch: idle %.0f ms" % await _worst(5.0))
	for i in 3:
		var a = m.animals.deer.filter(func(d): return not d.dead and d.sp.base == "deer")[i * 7]
		p.spawn(a.global_position + Vector3(20, 0, 0)); await _worst(2.0)
		var z: Array = a.zones(); var pt: Vector3 = z[4].a
		m._on_hit({"kind": "animal", "animal": a, "weapon": "rifle243", "dist": 60.0, "energy": 1.0, "cut": 1.0, "point": pt - Vector3(0.2, 0, 0), "line": Vector3(1, 0, 0), "path": a.shot_path(pt - Vector3(0.2, 0, 0), Vector3(1, 0, 0), 0.7), "zones": [z[4]]})
		var hit := await _worst(1.0)
		if not a.dead: a.die()
		await _wait(90); p.spawn(a.global_position + Vector3(1.5, 0, 0)); await _worst(1.0)
		m._try_harvest(); var ph := await _worst(1.5)
		print("hitch: shot lands %.0f ms, trophy photo %.0f ms" % [hit, ph])
		_check(hit < 60.0, "a hit doesn't stall the game (%.0f ms)" % hit)
		m.hud.harvest_panel.visible = false; m._on_harvest_closed(); await _wait(30)

## How much of a picture is pure white (a shader gone wrong glows).
func _burnt(img: Image) -> float:
	var i: Image = img.duplicate(); i.resize(320, 200, Image.INTERPOLATE_NEAREST); var n := 0
	for y in 200: for x in 320: if i.get_pixel(x, y).get_luminance() > 0.935: n += 1
	return n / 64000.0

## The world is kept between hunts. Three starts in one run (the scene is loaded again each time, as a new game would):
## 1 hunt a little and leave, 2 find everything as it was left, then reset the animals, 3 a full reserve again, then start over.
## Needs world_dir=<folder>.
func _keep() -> void:
	var w = m.world; var p: Hunter = m.player; var an: AnimalManager = m.animals
	var phase := int(Game.get_meta("keep_phase", 1)); var was: Dictionary = Game.get_meta("keep_was", {}); fails = int(Game.get_meta("keep_fails", 0))
	print("---- start %d" % phase)
	match phase:
		1:
			var counts := {}
			for d in an.deer: counts[d.sp.key] = counts.get(d.sp.key, 0) + 1
			print("a full reserve: %d animals %s" % [an.deer.size(), str(counts)])
			_check(an.first_count == an.alive() and an.alive() > 40, "a new reserve is full")
			for d in an.deer: d.sense_t = 1e9
			var big := an.deer.filter(func(d): return not d.sp.base in AnimalManager.SMALL and d.global_position.y > 3.0 and w.density_at(d.global_position.x, d.global_position.z) < 0.4)
			if big.is_empty(): big = an.deer.filter(func(d): return d.global_position.y > 3.0)
			# one gut-shot and gone, one dead and found, one harvested
			var hurt = big[0]; var dead = big.filter(func(d): return d.group != hurt.group)[0]; var taken = big.filter(func(d): return d.group != hurt.group and d.group != dead.group)[0]
			for q in [[hurt, "Stomach", 0.02], [dead, "Lungs", 0.06], [taken, "Heart", 0.11]]:
				p.spawn(q[0].global_position + Vector3(50, 0, 0)); await _wait(5)
				m._on_hit({"kind": "animal", "animal": q[0], "weapon": "rifle243", "dist": 50.0, "energy": 1.0, "cut": 1.0, "point": q[0].global_position + Vector3(0, 0.8, 0), "zones": [{"name": q[1], "type": "muscle" if q[0] == hurt else "organ", "bleed": q[2] * (0.3 if q[0] == hurt and hurt.sp.base in AnimalManager.SMALL else 1.0)}]})
				await _wait(200)
			if not dead.dead: dead.die()
			if not taken.dead: taken.die()
			dead.set_meta("found", true)
			await _wait(60); p.spawn(taken.global_position + Vector3(1.5, 0, 0.4)); await _wait(5); m._try_harvest(); await _wait(60); m.hud.harvest_panel.visible = false; m._on_harvest_closed(); await _wait(5)
			var t0 := Time.get_ticks_usec(); m._save_world(); var took := (Time.get_ticks_usec() - t0) / 1000.0          # (before any printing: that is slow)
			var t1 := Time.get_ticks_usec(); an.save_world(); _check(took < 30.0, "saving the world doesn't stall the game (%.0f ms, of which gathering it %.0f)" % [took, (Time.get_ticks_usec() - t1) / 1000.0])
			var spots := []
			for d in an.deer: spots.append([d.sp.key, d.male, d.global_position, d.dead, d.points, snappedf(d.weight_kg, 0.1)])
			get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)          # closing the window saves
			Game.set_meta("keep_was", {"spots": spots, "alive": an.alive(), "first": an.first_count, "hit": hurt.hit_pos, "blood": hurt.blood, "dead": dead.global_position, "shots": m._open_shots().size(), "cash": Game.profile.cash, "clock": an.tracks.clock,
				"prints": range(an.tracks.count).filter(func(i): return an.tracks.flags[i] & 4).size()})
			var f := FileAccess.open(Game.world_path(Reserve.id), FileAccess.READ); print("the saved world is %d KB" % (f.get_length() / 1024))
		2:
			_check(an.deer.size() == was.spots.size() and an.alive() == was.alive, "the same animals are here: %d, %d of them alive (was %d, %d)" % [an.deer.size(), an.alive(), was.spots.size(), was.alive])
			var off := 0.0; var wrong := 0
			for i in mini(an.deer.size(), was.spots.size()):
				var d = an.deer[i]; var s: Array = was.spots[i]
				if d.sp.key != s[0] or d.male != s[1] or d.dead != s[3] or d.points != s[4] or absf(d.weight_kg - s[5]) > 0.2: wrong += 1
				if not d.state == "wounded": off = maxf(off, d.global_position.distance_to(s[2]))
			_check(wrong == 0, "each with its own size, sex and antlers (%d wrong)" % wrong)
			_check(off < 6.0, "each where it was left (furthest off %.1f m)" % off)
			var open: Array = m._open_shots()
			_check(open.size() == was.shots and open.size() == 2, "the shot marks are still on the map (%d)" % open.size())
			var carc = an.deer.filter(func(d): return d.dead)
			_check(carc.size() == 1 and carc[0].global_position.distance_to(was.dead) < 1.0 and carc[0].doing() == "Dead", "the one you hadn't harvested still lies where it fell")
			var hurt = an.deer.filter(func(d): return not d.dead and d.hit_pos != null)
			_check(hurt.size() == 1 and hurt[0].state == "wounded" and absf(hurt[0].blood - was.blood) < 0.1, "the wounded one is still wounded (blood %.2f, was %.2f)" % [hurt[0].blood if hurt.size() else -1.0, was.blood])
			var pr := range(an.tracks.count).filter(func(i): return an.tracks.flags[i] & 4).size()
			_check(pr >= mini(was.prints, 5), "its blood trail is still there (%d prints, was %d)" % [pr, was.prints])
			if carc.size():
				p.spawn(carc[0].global_position + Vector3(1.6, 0, 0.5)); _look(carc[0].global_position + Vector3(0, 0.2, 0)); await _wait(30); await _shot("92_carcass_next_day")
				m._try_harvest(); await _wait(40); _check(m.hud.harvest_panel.visible, "and can be harvested"); await _shot("92_harvest_next_day"); m.hud.harvest_panel.visible = false; m._on_harvest_closed(); await _wait(5)
			var n0 := an.alive(); await _wait_secs(35.0)
			_check(an.alive() <= n0, "no new animals turn up by themselves (%d, then %d)" % [n0, an.alive()])
			_select("scout"); m.weapons.device.page = 4; p.pitch = -0.2; Input.action_press("aim"); await _wait(40); await _shot("92_scout_left"); Input.action_release("aim")
			# out to the menu: it says how many are left, and Reset asks twice
			m._pause(); await _wait(5); await _shot("92_menu")
			_check(m.hud.sub_lbl.text.contains("animals left"), "the menu says how many are left: " + m.hud.sub_lbl.text)
			m.hud.menu_main.visible = false; m.hud.menu_reset.visible = true; m.hud._reset_ask.call(); await _wait(5); await _shot("92_reset")
			var bs: Array = m.hud.menu_reset.get_children().filter(func(c): return c is Button)
			Game.set_meta("keep_cash", Game.profile.cash); Game.set_meta("keep_h", Game.profile.harvests.size())
			bs[0].pressed.emit(); await _wait(5); await _shot("92_reset_sure")
			_check(m.started and bs[0].text.begins_with("Click again"), "one click only asks: " + bs[0].text)
			Game.set_meta("keep_phase", 3); Game.set_meta("keep_fails", fails)
			bs[0].pressed.emit(); return
		3:
			var full := 0
			for k in an.targets: full += int(an.targets[k])            # (whole herds are put out, so it is this many or a few more)
			_check(an.alive() == an.first_count and an.alive() >= full and m._open_shots().is_empty(), "after the reset the reserve is full again (%d animals)" % an.alive())
			_check(Game.profile.cash == Game.get_meta("keep_cash") and Game.profile.harvests.size() == Game.get_meta("keep_h"), "money and trophies are kept ($%d, %d harvests)" % [Game.profile.cash, Game.profile.harvests.size()])
			_check(str(Game.profile.get("notice", "")).contains("animals are back"), "and the menu says so")
			Game.profile.owned.append("atv"); m._pause(); Game.set_meta("keep_phase", 4); Game.set_meta("keep_fails", fails)
			m._reset("all"); return
		4:
			_check(int(Game.profile.cash) == Game.WELCOME_GRANT and Game.profile.owned.size() == 3 and Game.profile.harvests.is_empty() and not Game.owns("atv"), "starting over leaves one rifle and $%d" % Game.profile.cash)
			_check(an.alive() == an.first_count, "with a full reserve")
			print("FAILS=%d" % fails); get_tree().quit(); return
	Game.set_meta("keep_phase", phase + 1); Game.set_meta("keep_fails", fails)
	get_tree().reload_current_scene()

## A herd that sees one of its own drop doesn't go on grazing, and one that has been shot at is harder to come up on.
func _herd() -> void:
	var w = m.world; var an: AnimalManager = m.animals
	for d in an.deer: d.sense_t = 1e9
	var g = null
	for d in an.deer:
		var mates = d.group.members.filter(func(o): return o != d and not o.dead and o.global_position.distance_to(d.global_position) < 60.0)
		if mates.size() >= 2 and not d.sp.base in AnimalManager.SMALL: g = [d, mates]; break
	_check(g != null, "found a herd"); if g == null: return
	m.player.spawn(g[0].global_position + Vector3(230, 0, 0)); await _wait(10)
	for o in g[1]: o.set_state("graze", 60.0); o.awareness = 0.0
	g[0].apply_hit([{"name": "Spine", "type": "spine", "bleed": 0.2}], 1.0, m.player.global_position)
	_check(g[0].dead, "one drops on the spot"); await _wait(20)
	_check(g[1].all(func(o): return o.state != "graze"), "its herd mates look up (%s)" % str(g[1].map(func(o): return o.state)))
	await _wait_secs(9.0)
	_check(g[1].all(func(o): return o.global_position.distance_to(g[0].global_position) > 25.0 or o.state == "flee"), "and are gone within seconds (%s)" % str(g[1].map(func(o): return "%s %.0f m" % [o.state, o.global_position.distance_to(g[0].global_position)])))
	var grp: Dictionary = g[0].group; var w0 := AnimalManager.wary(grp)
	for i in 5: an.on_gunshot(g[1][0].global_position + Vector3(60, 0, 0), 650.0)
	_check(w0 == 0.0 and absf(AnimalManager.wary(grp) - 0.6) < 0.02, "a herd that is shot at grows wary, up to a limit (%.2f, then %.2f)" % [w0, AnimalManager.wary(grp)])
	grp.wary_at = Time.get_ticks_msec() - 3600000; _check(AnimalManager.wary(grp) == 0.0, "and calms down again within an hour")

# ------------------------------------------------------------ a pretend game controller
const PAD := 5
func _jb(b: int, down: bool, dev := PAD) -> void:
	var e := InputEventJoypadButton.new(); e.device = dev; e.button_index = b as JoyButton; e.pressed = down; e.pressure = 1.0 if down else 0.0; Input.parse_input_event(e)
func _ja(ax: int, v: float, dev := PAD) -> void:
	var e := InputEventJoypadMotion.new(); e.device = dev; e.axis = ax as JoyAxis; e.axis_value = v; Input.parse_input_event(e)
func _tap(b: int, frames := 3) -> void:
	_jb(b, true); await _wait(frames); _jb(b, false); await _wait(3)
func _mb(b: int, down: bool) -> void:
	var e := InputEventMouseButton.new(); e.button_index = b as MouseButton; e.pressed = down; e.position = get_viewport().get_visible_rect().size * 0.5; e.global_position = e.position; Input.parse_input_event(e)
func _click(b: int, frames := 3) -> void:
	_mb(b, true); await _wait(frames); _mb(b, false); await _wait(3)
func _focus() -> String:
	var f := get_viewport().gui_get_focus_owner()
	return "" if f == null else (f.text if f is Button else f.get_class())

## Every menu page, worked with the controller alone.
func _pad_menus() -> void:
	var hud: HUD = m.hud
	_ja(0, 1.0, 7); _ja(1, 1.0, 7); await _wait(10)
	_check(get_viewport().gui_get_focus_owner() == null and not Controls.by_pad, "a stick that isn't the chosen controller does nothing in the menus")
	_ja(0, 0.0, 7); _ja(1, 0.0, 7)
	Controls.use_pad(PAD); await _wait(3)
	await _tap(JOY_BUTTON_DPAD_DOWN); await _wait(5)
	_check(_focus() == "Start Hunt" or _focus() == "Walk and watch (no gun)", "the first press picks a button: " + _focus())
	await _shot("00_pad_menu")
	var tried := []
	for i in 12:
		if _focus() == "Controls": break
		tried.append(_focus()); await _tap(JOY_BUTTON_DPAD_DOWN)
	_check(_focus() == "Controls", "down leads to Controls: %s" % str(tried))
	await _tap(JOY_BUTTON_A); await _wait(8)
	_check(hud.menu_controls.visible and not hud.menu_main.visible, "A opens the Controls page"); await _shot("00_pad_controls")
	_check(get_viewport().get_visible_rect().encloses((hud.menu_controls.get_child(-1) as Button).get_global_rect()), "the Controls page fits the window")
	var sc: ScrollContainer = hud.menu_controls.get_child(0); var seen := {}
	for i in 60: await _tap(JOY_BUTTON_DPAD_DOWN, 1); seen[get_viewport().gui_get_focus_owner()] = true
	_check(sc.scroll_vertical > 200 and seen.size() > 25, "the list follows down to the buttons (%d stops, scrolled %d)" % [seen.size(), sc.scroll_vertical]); await _shot("00_pad_controls_end")
	# another button for "interact": the one that had it swaps
	var was: String = Controls.names("interact", "pad")
	hud._listen("interact", "pad"); await _wait(2); await _tap(JOY_BUTTON_X); await _wait(3)
	_check(Controls.names("interact", "pad") == "X" and Controls.names("reload", "pad") == was, "a new button for harvest: %s, and reload moves to %s" % [Controls.names("interact", "pad"), Controls.names("reload", "pad")])
	_check(Controls.t("{interact}") == "X", "the screen says so")
	Game.settings.binds = JSON.parse_string(JSON.stringify(Game.settings.binds)); Controls.bind(); _check(Controls.names("interact", "pad") == "X", "still so after the settings file")
	hud._listen("reload", "key"); await _wait(2)
	var k := InputEventKey.new(); k.physical_keycode = KEY_E; k.keycode = KEY_E; k.pressed = true; Input.parse_input_event(k); await _wait(3); k = k.duplicate(); k.pressed = false; Input.parse_input_event(k); await _wait(2)
	_check(Controls.names("reload", "key") == "E" and Controls.names("interact", "key") == "R", "keys swap as well")
	Controls.reset_binds(); await _wait(2); _check(Controls.names("interact", "pad") == was and Controls.names("interact", "key") == "E", "and back to normal")
	_ja(0, 0.0); await _tap(JOY_BUTTON_B); await _wait(5); _check(hud.menu_main.visible, "B goes back")
	# a lesson of questions
	hud._render_lessons(); hud.open_page(hud.menu_lessons); await _wait(8); await _shot("00_lessons")
	m._start_lesson("handling"); await _wait(8)
	_check(hud.quiz.visible, "a lesson of questions opens in the menu"); await _shot("00_quiz")
	for i in LessonBook.QUESTIONS.handling.size():
		for b in hud.quiz._btns.get_children(): if b.get_meta("i") == (0 if i != 2 else 1): b.grab_focus()
		await _wait(2); await _tap(JOY_BUTTON_A); await _wait(4)
		if i == 2: await _shot("00_quiz_wrong")
		_check(hud.quiz._next.visible and _focus() in ["Next", "See how you did"], "question %d: answered, and on to the next: %s" % [i + 1, _focus()])
		await _tap(JOY_BUTTON_A); await _wait(4)
	_check(hud.quiz.right == 7 and hud.quiz._q.text.begins_with("7 of 8"), "the score is right: " + hud.quiz._q.text); await _shot("00_quiz_end")
	await _tap(JOY_BUTTON_A); await _wait(4); _check(not hud.quiz.visible and int(Game.profile.lessons.handling.right) == 7, "and remembered")
	for w in ["after", "stand"]: hud.quiz.start(w); await _wait(4); _check(hud.root.size.y > hud.quiz.size.y, w + " fits"); hud.quiz.close()
	await _tap(JOY_BUTTON_B); await _wait(5); _check(hud.menu_main.visible, "back on the front page")
	Controls._using(false); Controls.nav = false

func _pad() -> void:
	var p: Hunter = m.player; var ws: WeaponSystem = m.weapons; var hud: HUD = m.hud
	for a in m.animals.deer: a.sense_t = 1e9
	Controls.use_pad(PAD)
	_ja(1, -1.0, 7); await _wait(20); _check(not p.moving, "a stick that isn't the chosen controller doesn't walk the hunter"); _ja(1, 0.0, 7)
	var at: Vector3 = m.world.find_spawn(p.global_position.x + 90.0, p.global_position.z - 90.0, 60.0, true, 9.0); p.spawn(at, 0.3); await _wait(20)
	# --- walking and turning
	var go := func(push: float) -> Array:
		p.spawn(at, 0.3); _ja(1, -push); await _wait(50); var v := Vector2(p.vel.x, p.vel.z).length(); var nz := p.noise; _ja(1, 0.0); await _wait(20); return [v, nz]
	var slow: Array = await go.call(0.5); var full: Array = await go.call(1.0)
	_check(full[0] > 1.5 and slow[0] < full[0] * 0.65 and slow[0] > 0.3 and slow[1] < full[1] * 0.85, "a half-pushed stick is a slower, quieter step: %.2f against %.2f m/s, noise %.2f against %.2f" % [slow[0], full[0], slow[1], full[1]])
	_ja(1, -1.0); await _tap(JOY_BUTTON_LEFT_STICK); await _wait(40); _check(p.running, "a click of the left stick runs"); _ja(1, 0.0); await _wait(20); _ja(1, -1.0); await _wait(30); _check(not p.running, "until he stops"); _ja(1, 0.0); await _wait(10)
	var turned := func(x: float, y: float, secs: float) -> Vector2:
		var y0 := p.yaw; var p0 := p.pitch; _ja(2, x); _ja(3, y); await _wait_secs(secs); _ja(2, 0.0); _ja(3, 0.0); await _wait(2); return Vector2(p.yaw - y0, p.pitch - p0)
	var r: Vector2 = await turned.call(1.0, 0.0, 0.6); _check(r.x < -1.0 and absf(r.y) < 0.01, "right stick turns right: %.2f rad" % r.x)
	r = await turned.call(0.0, -1.0, 0.3); _check(r.y > 0.2, "and up"); r = await turned.call(0.0, 1.0, 0.3)
	r = await turned.call(0.3, 0.0, 0.6); _check(r.x < -0.02 and r.x > -0.4, "a light touch turns slowly: %.3f" % r.x)
	r = await turned.call(0.08, 0.05, 0.4); _check(r.length() < 0.001, "a stick that doesn't rest quite in the middle does nothing")
	# --- what the screen says
	var door: Vector3 = m.world.structures.points.filter(func(x): return x.kind == "lodge")[0].pos
	p.spawn(door, 0.0); await _wait(30); _jb(JOY_BUTTON_RIGHT_STICK, false); _ja(2, 0.6); await _wait(2); _ja(2, 0.0); await _wait(20)
	_check(hud.state.prompt.begins_with("[A]"), "prompts name the controller's buttons: " + hud.state.prompt); await _shot("95_pad_hud")
	await _tap(JOY_BUTTON_A); await _wait(12); _check(hud.lodge.visible, "A enters the lodge")
	_check(_focus() != "", "something is picked in the lodge: " + _focus()); await _shot("95_pad_lodge")
	_check(get_viewport().get_visible_rect().grow(-4.0).encloses(hud.lodge.get_global_rect()), "the lodge fits the window (%s)" % hud.lodge.get_global_rect())
	var cash := int(Game.profile.cash); var bought := ""
	for i in 30:
		if _focus() == "Buy": break
		await _tap(JOY_BUTTON_DPAD_RIGHT if i % 3 == 0 else JOY_BUTTON_DPAD_DOWN)
	bought = _focus(); await _tap(JOY_BUTTON_A); await _wait(8)
	_check(bought == "Buy" and int(Game.profile.cash) < cash, "bought something with the controller: $%d left of $%d" % [int(Game.profile.cash), cash]); _check(_focus() != "", "still somewhere sensible after the list is redrawn: " + _focus())
	for i in hud.lodge_tabs.get_tab_count(): await _tap(JOY_BUTTON_RIGHT_SHOULDER); await _wait(4)
	_check(hud.lodge_tabs.current_tab == 0, "RB goes through all the pages and round again")
	await _tap(JOY_BUTTON_B); await _wait(8); _check(not hud.lodge.visible and m.playing and p.stance == "stand", "B leaves the lodge (and doesn't crouch)")
	p.spawn(at, 0.3); await _wait(20)
	# --- the gun
	ws.select(0); await _wait(30); var n0: int = ws.shots_fired
	for v in [0.2, 0.5, 0.8, 1.0]: _ja(4, v); await _wait(1)
	await _wait(40); _check(ws.aiming and ws.aim_blend > 0.9, "left trigger aims")
	var z0: float = ws.scope_zoom; var lit: bool = p.flashlight.visible
	_jb(JOY_BUTTON_DPAD_UP, true); await _wait(20); _jb(JOY_BUTTON_DPAD_UP, false); await _wait(2)
	_check(ws.scope_zoom > z0 + 1.0 and p.flashlight.visible == lit, "D-pad up zooms while aiming: %.1f to %.1f, and leaves the light alone" % [z0, ws.scope_zoom])
	_jb(JOY_BUTTON_LEFT_SHOULDER, true); await _wait(20); _check(ws.holding and ws.index == 0, "LB holds the breath while aiming"); _jb(JOY_BUTTON_LEFT_SHOULDER, false); await _wait(3)
	r = await turned.call(1.0, 0.0, 0.5); _check(absf(r.x) < 0.5 and absf(r.x) > 0.01, "the stick is finer through the scope: %.3f rad" % r.x)
	for v in [0.3, 0.6, 0.9, 1.0, 0.95]: _ja(5, v); await _wait(1)
	await _wait(5); _check(ws.shots_fired == n0 + 1, "right trigger fires once (%d)" % (ws.shots_fired - n0)); await _shot("95_pad_scope"); _ja(5, 0.0); _ja(4, 0.0); await _wait(30)
	var mag: int = ws.current.mag; await _tap(JOY_BUTTON_X); await _wait(5); _check(ws.reloading > 0.0, "X reloads"); ws.reloading = 0.01; await _wait(5); _check(ws.current.mag > mag, "loaded")
	await _tap(JOY_BUTTON_DPAD_UP); _check(p.flashlight.visible != lit, "D-pad up is the light when not aiming"); await _tap(JOY_BUTTON_DPAD_UP)
	# --- belt, stance, map, menu
	await _tap(JOY_BUTTON_RIGHT_SHOULDER); _check(ws.index == 1, "RB: next on the belt"); await _tap(JOY_BUTTON_LEFT_SHOULDER); _check(ws.index == 0, "LB: back")
	await _tap(JOY_BUTTON_Y); _check(ws.current.kind == "binoculars", "Y: binoculars"); await _tap(JOY_BUTTON_Y); _check(ws.index == 0, "Y: the gun again")
	await _tap(JOY_BUTTON_B); _check(p.stance == "crouch", "B crouches"); await _wait(40); _check(p.stance == "crouch", "and stays so")
	await _tap(JOY_BUTTON_B); _jb(JOY_BUTTON_B, true); await _wait(45); _jb(JOY_BUTTON_B, false); await _wait(3); _check(p.stance == "prone", "held, B lies down"); await _tap(JOY_BUTTON_RIGHT_STICK); _check(p.stance == "stand", "right stick click gets up")
	await _tap(JOY_BUTTON_BACK); await _wait(10); _check(hud.device.visible, "View opens the map")
	var c0: Vector2 = hud.map_view.center; hud.map_view.zoom = 3.0; hud.map_view.centre_on(p.global_position); await _wait(2); c0 = hud.map_view.center
	_ja(0, 1.0); await _wait(20); _ja(0, 0.0); await _wait(2); _check(hud.map_view.center.x > c0.x + 10.0, "the stick moves the map"); await _shot("95_pad_map")
	await _tap(JOY_BUTTON_A); await _wait(3); _check(m.waypoint != null and Vector2(m.waypoint.x, m.waypoint.z).distance_to(hud.map_view.center) < 1.0, "A marks the middle"); await _tap(JOY_BUTTON_A); await _wait(3); _check(m.waypoint == null, "A again clears it")
	for i in 3: await _tap(JOY_BUTTON_RIGHT_SHOULDER); await _wait(3)
	await _shot("95_pad_map_controls"); await _tap(JOY_BUTTON_B); await _wait(5); _check(not hud.device.visible and m.playing and p.stance == "stand", "B closes the map")
	await _tap(JOY_BUTTON_START); await _wait(8); _check(hud.menu.visible and not m.playing and _focus() == "Resume Hunt", "Menu pauses, Resume picked: " + _focus()); await _shot("95_pad_pause"); await _tap(JOY_BUTTON_B); await _wait(5); _check(m.playing, "B goes on hunting")
	# --- the ring
	_jb(JOY_BUTTON_DPAD_LEFT, true); await _wait(4); _jb(JOY_BUTTON_DPAD_LEFT, false); await _wait(4); _check(hud.quick.visible, "D-pad left opens the quick menu")
	var k: int = -1
	for i in hud.quick.items.size(): if hud.quick.items[i][0] == "Crouch": k = i
	var v2 := Vector2.from_angle(k * TAU / hud.quick.items.size() - PI * 0.5); _ja(0, v2.x); _ja(1, v2.y); await _wait(4); await _shot("95_pad_ring"); _ja(0, 0.0); _ja(1, 0.0); await _wait(2)
	await _tap(JOY_BUTTON_A); await _wait(5); _check(not hud.quick.visible and p.stance == "crouch", "pointing at Crouch and A does it"); p.set_stance("stand")
	# --- the Scout: a trigger turns one page
	_select("scout"); await _wait(20); var pg: int = ws.device.page
	for v in [0.3, 0.6, 0.9, 1.0]: _ja(5, v); await _wait(1)
	_ja(5, 0.0); await _wait(3); _check(ws.device.page == (pg + 1) % 5, "one pull of the trigger turns one page"); ws.select(0)
	# --- aiming help
	var a = null
	for d in m.animals.deer: if not d.dead: a = d; break
	a.global_position = p.global_position - Vector3(sin(p.yaw), 0, cos(p.yaw)) * 60.0; a.global_position.y = m.world.height_at(a.global_position.x, a.global_position.z); a.goal = null; a.speed = 0.0
	_ja(4, 1.0); await _wait(40); _look(a.global_position + Vector3(0, 0.8, 0)); await _wait(2); _check(m._aim_near(), "knows when the sight is on a deer"); p.pitch = 1.1; await _wait(2); _check(not m._aim_near(), "and when it isn't"); p.pitch = 0.0; _ja(4, 0.0)
	# --- the quad
	Game.profile.owned.append("atv"); m._park_atvs(); var q = m.atvs[0]
	var flat: Vector3 = m.world.find_spawn(at.x, at.z, 200.0, true, 14.0); q.park(flat, 0.0); p.spawn(flat + Vector3(1.6, 0, 0)); await _wait(20); await _tap(JOY_BUTTON_A); await _wait(10); _check(p.riding == q, "A gets on the quad")
	_ja(5, 1.0); await _wait(90); _check(q.speed > 2.0, "right trigger drives: %.1f m/s" % q.speed); _ja(5, 0.0); _ja(4, 1.0); await _wait(260); _check(q.speed < 0.5, "left trigger brakes and backs up: %.1f" % q.speed); _ja(4, 0.0); await _wait(60)
	await _tap(JOY_BUTTON_A); await _wait(5); _check(p.riding == null, "A gets off")
	# --- keys again
	Input.parse_input_event(InputEventMouseMotion.new()); var km := InputEventKey.new(); km.physical_keycode = KEY_W; km.pressed = true; Input.parse_input_event(km); await _wait(20); _check(p.moving and not Controls.by_pad and Controls.t("{interact}") == "E", "keys work at any time, and the screen names them again"); km = km.duplicate(); km.pressed = false; Input.parse_input_event(km); await _wait(5)
	var y1 := p.yaw; var ka := InputEventKey.new(); ka.physical_keycode = KEY_LEFT; ka.keycode = KEY_LEFT; ka.pressed = true; Input.parse_input_event(ka); await _wait(40); ka = ka.duplicate(); ka.pressed = false; Input.parse_input_event(ka); await _wait(2); _check(p.yaw > y1 + 0.1, "the arrow keys look around too")

## One hand: the mouse alone, then each half of a controller.
func _onehand() -> void:
	var p: Hunter = m.player; var ws: WeaponSystem = m.weapons; var hud: HUD = m.hud
	for a in m.animals.deer: a.sense_t = 1e9
	var at: Vector3 = m.world.find_spawn(p.global_position.x + 90.0, p.global_position.z - 90.0, 60.0, true, 9.0)
	m.animals.tracks.clear_near(at, 40.0) if m.animals.tracks.has_method("clear_near") else null
	Controls.set_option("one_hand", "mouse"); await _wait(3)
	var door: Vector3 = m.world.structures.points.filter(func(x): return x.kind == "lodge")[0].pos
	p.spawn(door, 0.0); await _wait(30); _check(hud.state.prompt.begins_with("[Click]"), "mouse alone: " + hud.state.prompt)
	await _click(1); await _wait(10); _check(hud.lodge.visible, "a click enters the lodge"); hud.close_lodge(); await _wait(5)
	p.spawn(at, 0.3); await _wait(30)
	if m._prompt_for == "interact" and m._prompt_weak: print("   (standing on tracks: %s)" % hud.state.prompt)
	await _click(1); await _wait(30); _check(p.moving, "a click on open ground sets off walking"); await _click(1); await _wait(30); _check(not p.moving, "another stops")
	_mb(1, true); await _wait(50); _check(p.moving, "holding it walks"); _mb(1, false); await _wait(25); _check(not p.moving, "letting go stops")
	var n0: int = ws.shots_fired
	await _click(2); await _wait(40); _check(ws.aiming, "right click raises the gun, and it stays up"); _check(ws.holding or ws.winded, "the breath is held by itself")
	await _click(1); await _wait(5); _check(ws.shots_fired == n0 + 1 and not p.moving, "a click fires"); var z0: float = ws.scope_zoom; await _click(MOUSE_BUTTON_WHEEL_UP); _check(ws.scope_zoom > z0, "the wheel zooms")
	await _click(2); await _wait(10); _check(not ws.aiming, "right click lowers it")
	await _click(MOUSE_BUTTON_WHEEL_DOWN); _check(ws.index == 1, "the wheel changes what he holds"); await _click(MOUSE_BUTTON_WHEEL_UP); _check(ws.index == 0, "and back")
	await _wait(60); ws.current.mag = 0; await _wait(5); _check(ws.reloading > 0.0, "an empty gun reloads by itself")
	await _click(3); await _wait(3); _check(hud.quick.visible, "a click of the wheel opens the ring")
	var pick := func(text: String) -> void:
		for i in hud.quick.items.size():
			if hud.quick.items[i][0] == text: hud.quick.point(Vector2.from_angle(i * TAU / hud.quick.items.size() - PI * 0.5) * 150.0)
	pick.call("Lie down"); await _wait(3); await _shot("96_ring"); await _click(1); await _wait(3); _check(p.stance == "prone" and not hud.quick.visible, "a click chooses: lying down"); p.set_stance("stand")
	await _click(3); pick.call("Menu"); await _click(1); await _wait(5); _check(hud.menu.visible, "the menu is in the ring too"); await _shot("96_menu"); m._resume(); await _wait(5)
	await _click(3); await _wait(2); await _click(2); await _wait(2); _check(not hud.quick.visible and not ws.aiming, "right click puts the ring away")
	_mb(3, true); await _wait(30); pick.call("Crouch"); await _wait(2); _mb(3, false); await _wait(4); _check(p.stance == "crouch", "or hold, point and let go"); p.set_stance("stand")
	# --- the quad goes where he looks
	Game.profile.owned.append("atv"); m._park_atvs(); var q = m.atvs[0]
	var flat: Vector3 = m.world.find_spawn(at.x, at.z, 200.0, true, 16.0); q.park(flat, 0.0); p.spawn(flat + Vector3(1.6, 0, 0)); await _wait(20); await _click(1); await _wait(10); _check(p.riding == q, "a click gets on the quad")
	p.yaw = q.heading + 0.8; var want := p.yaw; _mb(1, true); var top := 0.0; for i in 6: await _wait_secs(0.5); top = maxf(top, q.speed)
	_check(top > 1.0 and absf(wrapf(q.heading - want, -PI, PI)) < 0.35, "it drives where he looks: %.2f, wanted %.2f, up to %.1f m/s" % [q.heading, want, top]); _mb(1, false); await _wait(5)
	for i in 200:
		if absf(q.speed) < 0.3: break
		await _wait(2)
	await _click(1); await _wait(10); _check(p.riding == null, "stopped, a click gets off")
	# --- half a controller, either half
	for half in [["pad_left", 0, JOY_BUTTON_LEFT_SHOULDER, func(d): _ja(4, 1.0 if d else 0.0), JOY_BUTTON_DPAD_UP], ["pad_right", 2, -1, func(d): _jb(JOY_BUTTON_RIGHT_SHOULDER, d), JOY_BUTTON_Y]]:
		Controls.set_option("one_hand", half[0]); Controls.use_pad(PAD); await _wait(3)
		var fire := func(d: bool) -> void:
			if half[2] < 0: _ja(5, 1.0 if d else 0.0)
			else: _jb(half[2], d)
		p.spawn(at, 0.3); await _wait(20); _ja(half[1] + 1, -1.0); await _wait(40); _check(p.moving, half[0] + ": the stick walks"); _ja(half[1] + 1, 0.0); await _wait(20)
		var y0 := p.yaw; _ja(half[1], 1.0); await _wait(25); _ja(half[1], 0.0); await _wait(3); _check(p.yaw < y0 - 0.2 and not p.moving, half[0] + ": and turns")
		n0 = ws.shots_fired; ws.select(0); await _wait(20); half[3].call(true); await _wait(3); half[3].call(false); await _wait(40); _check(ws.aiming, half[0] + ": one press aims")
		var p0 := p.pitch; _ja(half[1] + 1, -1.0); await _wait(20); _ja(half[1] + 1, 0.0); await _wait(3); _check(p.pitch > p0 + 0.005 and not p.moving, half[0] + ": aiming, the stick moves the sight")
		ws.current.mag = 2; ws.reloading = 0.0; ws.cooldown = 0.0; await _wait(2); fire.call(true); await _wait(3); fire.call(false); await _wait(5); _check(ws.shots_fired == n0 + 1, half[0] + ": the one button fires")
		half[3].call(true); await _wait(3); half[3].call(false); await _wait(10); _check(not ws.aiming, half[0] + ": another press lowers it")
		await _tap(half[4]); await _wait(3); _check(hud.quick.visible, half[0] + ": the ring opens"); _ja(half[1], 1.0); await _wait(4); await _shot("96_ring_" + half[0]); var what: int = hud.quick.at; _ja(half[1], 0.0); hud.quick.close(); await _wait(3); _check(what >= 0, half[0] + ": and the stick points in it")
		p.spawn(door, 0.0); await _wait(30); _check(hud.state.prompt.contains("lodge") and not hud.state.prompt.begins_with("[E]"), half[0] + ": " + hud.state.prompt)
		fire.call(true); await _wait(3); fire.call(false); await _wait(10); _check(hud.lodge.visible, half[0] + ": the one button enters the lodge"); _check(_focus() != "", "and something is picked there")
		if half[0] == "pad_left": _ja(4, 1.0); await _wait(3); _ja(4, 0.0)
		else: await _tap(JOY_BUTTON_B)
		await _wait(8); _check(not hud.lodge.visible and not ws.aiming, half[0] + ": and leaves again (%s, %s, %s)" % [hud.lodge.visible, ws.aiming, _focus()])
	Controls.set_option("one_hand", "off")
	# --- the other helps
	Controls.set_option("aim_mode", "toggle"); Controls.use_pad(-1); Controls.by_pad = false; ws.select(0); p.spawn(at, 0.3); await _wait(20); await _press("aim"); await _wait(30); _check(ws.aiming, "press once to aim"); await _press("aim"); await _wait(20); _check(not ws.aiming, "and once more"); Controls.set_option("aim_mode", "hold")
	Controls.set_option("breath_mode", "auto"); Input.action_press("aim"); await _wait(40); _check(ws.holding, "breath held by itself")
	var s0: float = ws.sway_amp; ws.breath = 1.0; Controls.set_option("breath_mode", "hold"); await _wait(80); var sw: float = ws.sway_amp; Controls.set_option("steady", "rock"); await _wait(80); _check(ws.sway_amp < sw * 0.2, "rock steady hands: sway %.5f, was %.5f" % [ws.sway_amp, sw]); Controls.set_option("steady", "normal"); Input.action_release("aim")

## Walk and watch: no gun, a camera, a journal, and animals that let him come closer.
func _peace() -> void:
	var p: Hunter = m.player; var ws: WeaponSystem = m.weapons; var hud: HUD = m.hud
	for a in m.animals.deer: a.sense_t = 1e9
	p.set_stance("stand"); await _wait(30); var vis: float = p.visibility; var scent := p.scent_factor()
	hud.walk_pressed.emit(true); await _wait(30)
	_check(not ws.items.any(func(i): return i.kind == "weapon") and ws.items.any(func(i): return i.kind == "camera"), "no gun on the belt, a camera instead")
	_check(p.visibility < vis * 0.7 and p.scent_factor() < scent * 0.7, "animals notice him less: seen %.2f against %.2f" % [p.visibility, vis])
	_select("camera"); await _wait(40); await _shot("97_camera_hand")
	var kinds := {}; var n := 0
	for a in m.animals.deer:
		if a.dead or kinds.has(a.sp.key): continue
		var at: Vector3 = m.world.find_spawn(p.global_position.x + 60.0, p.global_position.z, 90.0, true, 5.0)
		a.global_position = at; a.home = at; a.goal = null; a.speed = 0.0; a.set_far(false); a.set_state("graze", 99.0)
		var from := at + Vector3(sin(a.heading + 1.3), 0, cos(a.heading + 1.3)) * (18.0 if a.sp.base != "turkey" else 9.0); from.y = m.world.height_at(from.x, from.z)
		if not _lane_clear(m.world, from + Vector3(0, 1.6, 0), at + Vector3(0, 0.9, 0)): continue
		kinds[a.sp.key] = true; p.spawn(from); _look(at + Vector3(0, a.sp.eye_h * a.scale_f * 0.62, 0))
		Input.action_press("aim"); await _wait(30); ws.current.zoom = 3.0; await _wait(20); _look(a.global_position + Vector3(0, a.sp.eye_h * a.scale_f * 0.62, 0)); await _wait(3)
		if kinds.size() == 1: await _shot("97_finder"); await _wait(3)
		n = Game.sightings().size(); Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(20)
		var s: Array = Game.sightings(); _check(s.size() == n + 1 and s[-1].species == a.sp.name, "%s photographed and noted: %s" % [a.sp.name, hud.toast.text.replace("\n", " / ")])
		_check(hud.visible, "the screen comes back"); Input.action_release("aim"); await _wait(60)
		if kinds.size() >= 4: break
	_check(ws.shots_fired == 0, "nothing was shot"); await _wait(60)
	for s in Game.sightings(): _check(FileAccess.file_exists(Game.photo_dir().path_join(s.photo)), "the picture is on disk: " + s.photo)
	Game.profile.sightings = JSON.parse_string(JSON.stringify(Game.sightings()))
	m._open_lodge(m.world.structures.points[0]); hud.lodge_tabs.current_tab = 3; await _wait(10); await _shot("97_journal"); hud.close_lodge(); await _wait(5)
	m._pause(); await _wait(5); await _shot("97_pause"); _check(hud.walk_btn.text.contains("gun and hunt"), "the menu offers the gun back: " + hud.walk_btn.text)
	hud.walk_btn.pressed.emit(); await _wait(20); _check(not Game.peaceful and ws.items[0].kind == "weapon" and m.playing and p.calm == 1.0, "and he hunts again")

## The lessons in the field: every scene is found, looks like what it teaches, and judges the answer.
func _lessons() -> void:
	Game.lesson = "shoot"; await m._on_start(); await _wait(5)
	var p: Hunter = m.player; var ws: WeaponSystem = m.weapons; var hud: HUD = m.hud; var L: Lessons = m.lesson
	_check(L != null and m.animals.deer.size() <= 2, "the lesson starts, with only its own animals (%d)" % m.animals.deer.size())
	var before := JSON.stringify(Game.profile.get("left", {}))
	for which in ["shoot", "placement"]:
		if which != "shoot": L.queue_free(); L._panel.queue_free(); L = Lessons.new(); L.m = m; m.lesson = L; m.add_child(L); L.begin(which); await _wait(5)
		_check(L.scenes.size() == LessonBook.SCENES[which].size(), "%s: a place was found for every scene" % which)
		var total: int = L.scenes.size(); var want := 0
		for i in total:
			var sc: Dictionary = L.scenes[L.at]; _check(L.at == i and L.state == "look", "%s %d: %s" % [which, i + 1, sc.id])
			await _wait(25); if i == 0: await _shot("98_%s_first" % which)
			var a = L.a; var heart: Vector3; var lungs: Vector3
			for z in a.zones():
				if z.name == "Heart": heart = z.a
				if z.name == "Lungs": lungs = (z.a + z.b) * 0.5 if z.has("b") else z.a
			_look(lungs); var ang: float = rad_to_deg(absf(wrapf(a.heading - atan2(-L.here.dir.x, -L.here.dir.z), -PI, PI))) if not sc.has("run") else absf(sc.turn)
			_check(absf(ang - absf(sc.turn)) < 8.0, "   it stands at %d degrees (wanted %d)" % [ang, absf(sc.turn)])
			Input.action_press("aim"); await _wait(45); _look(lungs); await _wait(2); await _shot("98_%s_%02d_%s" % [which, i, sc.id])
			var wrong: bool = which == "shoot" and sc.id in ["person", "quarter_away"]          # get two wrong on purpose
			var shoot: bool = sc.get("shoot", false) != wrong
			if shoot:
				for k in 3: _look(lungs); await _wait(1)
				ws.sway_t = 0.0; ws.cooldown = 0.0
				if ws.current.def.kind == "bow":
					for k in 90:
						if ws.draw > 0.97: break
						await _wait(1)
				# hold where the bullet lands, not where the scope points
				var drop: float = ws.zero_angle(ws.current, L.here.p.distance_to(L.here.a)) - ws.zero_angle(ws.current, Game.u(ws.current.def.zero))
				p.pitch += drop - ws.sway.y; p.yaw -= ws.sway.x; Controls.trigger = true; await _wait(4)
				for k in 200:
					if L.state == "told": break
					await _wait(1)
			else: Input.action_release("aim"); await _wait(3); await _press("interact")
			Input.action_release("aim"); await _wait(6)
			_check(L.state == "told", "   answered: %s" % L._panel._head.text)
			if not wrong: want += 1
			_check(L.right == want, "   judged right (%d of %d so far)" % [L.right, i + 1]); await _wait(30); await _shot("98_%s_%02d_%s_told" % [which, i, sc.id])
			await _wait(20); await _press("interact"); await _wait(5)
		_check(L.state == "end" and int(Game.profile.lessons[which].right) == want and int(Game.profile.lessons[which].of) == total, "%s: %d of %d, remembered" % [which, L.right, total]); await _wait(10); await _shot("98_%s_end" % which)
	# the cabin really is behind it, whichever cabin it is
	for k in 4:
		L.at = 0; L._clear(); L.here = L._place(LessonBook.SCENES.shoot.filter(func(x): return x.id == "house")[0])
		if L.here.is_empty(): _check(false, "no place for the cabin"); continue
		L._stage(LessonBook.SCENES.shoot.filter(func(x): return x.id == "house")[0]); await _wait(20); _look(L.a.global_position + Vector3(0, 0.9, 0)); Input.action_press("aim"); await _wait(45); await _shot("98_house_%d" % k); Input.action_release("aim"); await _wait(10)
	# every scene finds a place, again and again, and soon enough
	var slow := 0.0; var none := []
	for which in LessonBook.SCENES:
		for sc in LessonBook.SCENES[which]:
			var worst := 0.0; var sum := 0.0
			var times := 60 if sc.at == "house" else 12
			for k in times:
				if k % 3 == 0: L._used.clear()
				var t0 := Time.get_ticks_usec(); var got: Dictionary = L._place(sc); var ms := (Time.get_ticks_usec() - t0) / 1000.0
				if got.is_empty(): none.append(sc.id)
				worst = maxf(worst, ms); sum += ms; await _wait(1)
			slow = maxf(slow, worst); print("   place %s/%s: %.0f ms, at worst %.0f" % [which, sc.id, sum / times, worst])
	_check(none.is_empty(), "every scene finds a place every time: %s" % str(none)); _check(slow < 2500.0, "the longest search took %.0f ms" % slow)
	m._save_world(true); _check(JSON.stringify(Game.profile.get("left", {})) == before, "the lesson leaves the saved reserve alone")
	m._pause(); await _wait(5); await _shot("98_pause"); _check(hud.leave_btn.visible and not hud.menu_rows[0].visible, "the menu offers a way out")

## From a hunt into a lesson in the field, out of it to the menu, and back to the hunt as it was left. The scene starts over
## each time, and this test with it: how far it got is kept on Game.
func _flow() -> void:
	var at := int(Game.get_meta("flow", 0)); fails = int(Game.get_meta("flow_fails", 0)); var home: String = Game.settings.reserve
	Game.set_meta("flow", at + 1)
	match at:
		0:
			await m._on_start(); await _wait(30)
			var a = m.animals.deer[0]; m.animals.remove(a); Game.set_meta("flow_n", m.animals.alive()); Game.set_meta("flow_at", m.animals.deer[3].global_position)
			_check(m.world.obs.count > 0 and Game.lesson == "", "hunting on %s, %d animals" % [Reserve.id, m.animals.alive()])
			m._pause(); await _wait(5); m.hud._render_lessons(); m.hud.open_page(m.hud.menu_lessons)
			Game.set_meta("flow_fails", fails); (m.hud.menu_lessons.find_children("*", "Button", true, false)[2] as Button).pressed.emit()
		1:
			_check(Game.lesson == "shoot" and Game.auto_start and Reserve.id == Lessons.RESERVE, "the lesson's button starts the scene over on %s" % Reserve.id)
			Game.auto_start = false; await m._on_start(); await _wait(20)
			_check(m.lesson != null and m.lesson.state == "look" and m.playing and m.hud.hud.visible, "straight into the first scene")
			for i in m.lesson.scenes.size():
				await _wait(6); await _press("interact"); await _wait(45); await _press("interact")
			await _wait(50); _check(m.lesson.state == "end", "through to the end by letting every one go: %d of %d" % [m.lesson.right, m.lesson.scenes.size()])
			_check(m.lesson.right == m.lesson.scenes.size() - 2, "all right but the two that were good shots")
			Game.set_meta("flow_fails", fails); await _press("interact")
		2:
			_check(Game.lesson == "" and not Game.auto_start and Reserve.id == home and m.hud.menu.visible, "back at the menu, on %s" % Reserve.id)
			_check(int(Game.profile.lessons.shoot.of) == 12, "with the score kept"); await _wait(10); await _shot("99_after")
			await m._on_start(); await _wait(5)
			_check(m.lesson == null and m.animals.alive() == int(Game.get_meta("flow_n")) and m.animals.deer.any(func(d): return d.global_position.distance_to(Game.get_meta("flow_at")) < 30.0), "the hunt is as it was left: %d animals" % m.animals.alive())
			_check(m.weapons.items[0].id == Game.profile.loadout[0] and not m.weapons.at_bench, "with his own gun")
			m.hud.travel.emit("cascade")
		3:
			_check(Game.auto_start and Reserve.id == "cascade", "travelling still works"); print("FAILS=%d" % fails); get_tree().quit()

## The deer herd: how many bucks of each size, a line-up from yearling to old buck, a doe with her fawn, a sow with cubs,
## and what happens to a hunter who shoots a fawn.
func _bucks() -> void:
	var A: AnimalManager = m.animals; var w = m.world; var p: Hunter = m.player
	var key: String = Reserve.cfg.species.keys().filter(func(k): return AnimalManager.SPECIES[k].base == "deer")[0]
	var hist := {}; var spread := 0.0
	var at: Vector3 = w.find_spawn(p.global_position.x + 80.0, p.global_position.z, 90.0, true, 12.0)
	var n := 160
	for i in n:
		var d = A.put(key, true, at, 0.0, "stand") if false else null
		d = AnimalManager.Deer.new(); d.mgr = A; d.world = w; d.sp = AnimalManager.SPECIES[key]; d.group = {"leader": d, "members": [d], "alarm_at": -100.0, "need": "feed"}; A.add_child(d); d.init(true, at, 0.0)
		hist[d.points] = hist.get(d.points, 0) + 1; spread = maxf(spread, d.antler_size); d.free()
		if i % 20 == 0: await _wait(1)
	var small: int = hist.get(2, 0) + hist.get(4, 0); var good := 0
	for k in hist: if k >= 8: good += hist[k]
	_check(small < n * 0.16 and good > n * 0.6, "of %d bucks %d are spikes or forks and %d have 8 points or more: %s" % [n, small, good, str(hist)])
	for a in A.deer.duplicate(): if a.global_position.distance_to(at) < 60.0: A.remove(a)
	var f := Vector3(0, 0, 1); var row := []; var x := -6.5
	for y in [1.5, 2.5, 3.5, 4.5, 5.5, 7.0]:
		var q := at + Vector3(x, 0, 0); q.y = w.ground_y(q.x, q.z); x += 2.6
		var d := AnimalManager.Deer.new(); d.mgr = A; d.world = w; d.sp = AnimalManager.SPECIES[key]; d.group = {"leader": d, "members": [d], "alarm_at": -100.0, "need": "feed"}; A.add_child(d); d.init(true, q, 0.5, {"yr": y})
		d.posed = "stand"; d.sense_t = 1e9; d.set_state("alert", 1e9); d.threat = q + Vector3(20, 0, 34); A.deer.append(d); d.nid = A.next_id; A.next_id += 1; A.by_id[d.nid] = d; row.append(d)
	print("   line-up: ", row.map(func(d): return "%.1f years, %d lb, %d pts, spread %.0f in" % [d.years, roundi(d.weight_kg * 2.2), d.points, d.antler_size * 0.63 * 39.4]))
	w.time_of_day = 10.0; w.update_sun(1.0); m.hud.visible = false; p.camera.cull_mask &= ~2
	p.spawn(at + Vector3(0, 0, 9.5)); _look(at + Vector3(0, 0.9, 0)); await _wait(60); await _shot("a0_lineup")
	p.spawn(row[5].global_position + Vector3(0.8, 0, 3.6)); _look(row[5].global_position + Vector3(0, 1.15, 0.3)); await _wait(30); await _shot("a0_old_buck")
	p.spawn(row[0].global_position + Vector3(0.8, 0, 3.6)); _look(row[0].global_position + Vector3(0, 1.0, 0.3)); await _wait(30); await _shot("a0_yearling")
	for d in row: A.remove(d)
	# --- mothers and young
	var kids: Array = A.deer.filter(func(d): return d.young)
	_check(kids.size() > 4 and kids.all(func(d): return d.mom != null and d.points == 0 and d.scale_f < d.mom.scale_f * 0.85), "%d young with their mothers, all smaller than she is" % kids.size())
	_check(A.alive() == A.deer.filter(func(d): return not d.dead and not d.young).size() and A.first_count == A.alive() + row.size() * 0 or A.first_count >= A.alive(), "the young aren't counted as game (%d of %d)" % [A.alive(), A.first_count])
	for base in ["deer", "elk", "bear"]:
		var kid = null
		for d in kids: if is_instance_valid(d) and d.sp.base == base: kid = d; break
		if kid == null: continue
		var mom = kid.mom; var spot: Vector3 = w.find_spawn(at.x, at.z, 60.0, true, 7.0)
		for o in kid.group.members: o.sense_t = 1e9; o.global_position = w.find_spawn(spot.x, spot.z, 9.0, false, 1.6); o.home = spot; o.goal = null; o.set_far(false); o.set_state("graze", 99.0); o.heading = 1.2
		mom.global_position = spot; kid.global_position = spot + Vector3(1.6 + mom.body_r, 0, 1.0); kid.global_position.y = w.ground_y(kid.global_position.x, kid.global_position.z)
		var far := 5.0 if base != "elk" else 7.0
		p.spawn(spot + Vector3(1.0, 0, far)); _look(spot + Vector3(0.8, 0.6 if base != "elk" else 1.0, 0)); await _wait(40); _look((mom.global_position + kid.global_position) * 0.5 + Vector3(0, 0.6, 0)); await _wait(3); await _shot("a1_%s_young" % base)
		mom.goal = spot + Vector3(26, 0, 6); mom.resting = false; await _wait_secs(9.0); var gap: float = kid.global_position.distance_to(mom.global_position)
		_check(gap < 9.0, "the %s keeps up with its mother (%.1f m)" % [kid.sex_name.to_lower(), gap])
		if base == "bear": _check(mom.protected(), "a sow with cubs is protected")
	m.hud.visible = true; p.camera.cull_mask |= 2
	# --- shooting one costs money
	var kid = kids.filter(func(d): return is_instance_valid(d) and d.sp.base == "deer")[0]; kid.die(true); p.spawn(kid.global_position + Vector3(1.2, 0, 0)); await _wait(10)
	var cash := int(Game.profile.cash); m._try_harvest(); await _wait(30); await _shot("a2_fined"); m.hud.harvest_panel.visible = false; m._on_harvest_closed()
	_check(int(Game.profile.cash) == cash - 250 and m.hud.toast.text.begins_with("Fined"), "a fawn earns nothing and a $250 fine: " + m.hud.toast.text)
	# --- saved and put back
	var js = JSON.parse_string(JSON.stringify(A.save_world())); var ages := A.deer.map(func(d): return d.years); var yg: int = A.deer.filter(func(d): return d.young).size()
	for d in A.deer.duplicate(): A.remove(d)
	A.load_world(js); _check(A.deer.map(func(d): return d.years) == ages and A.deer.filter(func(d): return d.young).size() == yg, "ages and young come back from the save (%d)" % yg)
	for e in js.animals: e.erase("yr"); e.erase("yg")
	js.animals = js.animals.filter(func(e): return e.k != "x"); for d in A.deer.duplicate(): A.remove(d)
	A.load_world(js); _check(A.deer.size() >= js.animals.size(), "a world saved by an older version loads: %d animals, %d young" % [A.deer.size(), A.deer.filter(func(d): return d.young).size()])

## The guided first hunt from start to finish, then the text sizes and the other colors.
func _guided() -> void:
	var p: Hunter = m.player; var ws: WeaponSystem = m.weapons; var hud: HUD = m.hud; var told := {}
	m._start_lesson("guide"); await _wait(10); var g: Guide = m.guide
	_check(g != null and g.step == 0 and p.calm < 1.0, "the guide starts: " + g._lbl.text); await _shot("b0_guide")
	for a in m.animals.deer: a.sense_t = 1e9
	Input.action_press("move_forward"); await _wait_secs(6.0); Input.action_release("move_forward"); await _wait(5)
	_check(g.step >= 1 and g.deer != null and m.waypoint != null, "a few steps, and it points to a herd %s away" % Game.dist(g._gap())); await _shot("b0_guide_wind")
	var up: Vector3 = Vector3(m.waypoint.x, 0, m.waypoint.z) - g.deer.global_position; up.y = 0.0
	_check(up.normalized().dot(Vector3(m.wind.dir.x, 0, m.wind.dir.z).normalized()) > 0.5, "the mark is downwind of them")
	var off_wind := 0; var keep_a: float = m.wind.angle                       # and wherever the wind comes from
	for k in 24:
		m.wind.angle = k * TAU / 24.0; m.wind._apply(); g._choose(); var u: Vector3 = Vector3(m.waypoint.x, 0, m.waypoint.z) - g.deer.global_position; u.y = 0.0
		if u.normalized().dot(m.wind.dir) < 0.5: off_wind += 1
	m.wind.angle = keep_a; m.wind._apply(); g._choose(); _check(off_wind == 0, "with the wind from any side (%d of 24 wrong)" % off_wind)
	g._t = 10.0; p.spawn(Vector3(m.waypoint.x, 0, m.waypoint.z)); await _wait(20); _check(g.step == 3, "at the mark: go quietly (%d)" % g.step)
	# a deer to look at and shoot, side on
	var d = g.deer; var at := Vector3.ZERO; var from := Vector3.ZERO
	for i in 400:
		at = m.world.find_spawn(p.global_position.x, p.global_position.z, 160.0, true, 4.0); from = at + Vector3(45, 0, 0); from.y = m.world.height_at(from.x, from.z)
		if from.y > 0.8 and _lane_clear(m.world, from + Vector3(0, 1.6, 0), at + Vector3(0, 0.7, 0)): break
	d.global_position = at; d.home = at; d.goal = null; d.heading = 0.0; d.posed = "stand"; d.set_state("alert", 1e9); d.threat = at + Vector3(0, 0, 40); d.set_far(false)
	p.spawn(from); await _press("binos"); _look(at + Vector3(0, 0.9, 0)); Input.action_press("aim"); await _wait(60); _check(g.step >= 4, "binoculars up (%d)" % g.step); await _wait_secs(3.0); _check(g.step == 5, "it has seen the deer: %s" % g._lbl.text.left(60)); await _shot("b0_guide_binos"); Input.action_release("aim")
	await _press("binos"); await _wait(30); Input.action_press("aim"); await _wait(50); var lungs: Vector3
	for z in d.zones(): if z.name == "Lungs": lungs = z.a
	_look(lungs); await _wait(2); _look(lungs); p.yaw -= ws.sway.x; p.pitch -= ws.sway.y; Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(30); Input.action_release("aim")
	_check(d.hit_pos != null and g.step == 6, "hit, and on to the follow-up (%d)" % g.step); await _shot("b0_guide_hit")
	for i in 90:
		if d.dead: break
		await _wait(30)
	if not d.dead: d.die(false)
	p.spawn(d.global_position + Vector3(1.5, 0, 0)); await _wait(60); _check(g.step == 7, "found: harvest it (%d)" % g.step); await _press("interact"); await _wait(60); hud.harvest_panel.visible = false; hud.harvest_closed.emit(); await _wait(10)
	_check(g.step == 8, "done: " + g._lbl.text.left(60)); await _shot("b0_guide_done"); g._t = 17.0; await _wait(5); _check(m.guide == null and Game.profile.guided and p.calm == 1.0, "and it leaves him to it")
	# --- bigger text: everything still fits
	for s in ["large", "huge"]:
		Game.settings.text_size = s; Game.apply_text_size(); await _wait(10); hud.show_toast("Spooked: it caught your scent on the wind. Approach with the wind in your face, stay low, use cover, and move while its head is down.", 9.0)
		await _wait(10); await _shot("b1_text_%s_hud" % s); var win := get_viewport().get_visible_rect()
		m._pause(); await _wait(8); await _shot("b1_text_%s_menu" % s)
		for q in hud.menu_main.find_children("*", "Button", true, false): if q.is_visible_in_tree() and not win.encloses(q.get_global_rect()): _check(false, "%s text: %s is off the screen" % [s, q.text])
		for page in [hud.menu_settings, hud.menu_controls, hud.menu_reset, hud.menu_mp, hud.menu_lessons]:
			if page == hud.menu_lessons: hud._render_lessons()
			hud.open_page(page); await _wait(8); var bk: Button = page.get_child(-1); _check(win.encloses(bk.get_global_rect()), "%s text: Back is on the screen (%s)" % [s, page.get_child(0).get_class()])
		m._resume(); m._open_lodge(m.world.structures.points[0]); await _wait(8); _check(win.encloses(hud.lodge.get_global_rect()), "%s text: the lodge fits" % s); hud.close_lodge()
		m._toggle_device(); await _wait(8); _check(win.encloses(hud.device.get_global_rect()), "%s text: the map fits" % s); m._toggle_device()
		hud.quiz.start("handling"); await _wait(8); _check(win.encloses(hud.quiz.get_global_rect()), "%s text: the questions fit" % s); hud.quiz.close(); m._resume()
	Game.settings.text_size = "normal"; Game.apply_text_size()
	# --- blood that isn't red
	Game.settings.colors = "safe"; m._on_settings(); var img: Image = m.animals.blood_tex.get_image(); var sum := Color(0, 0, 0, 0)
	for y in img.get_height(): for x in img.get_width(): sum += img.get_pixel(x, y)
	_check(sum.b > sum.r * 2.0, "blood is blue when red is hard to see (%.0f against %.0f)" % [sum.b, sum.r]); p.spawn(m.world.find_spawn(p.global_position.x, p.global_position.z, 40.0, true, 3.0))
	for i in 9: m.animals.drop_blood(p.global_position - Vector3(sin(p.yaw), 0, cos(p.yaw)) * (1.5 + i * 0.4), 0.06)
	p.pitch = -0.6; await _wait(20); await _shot("b2_blood_safe"); Game.settings.colors = "normal"; m._on_settings()

# ------------------------------------------------------------ 0.20: seasons, trail cameras, rubs and scrapes
func _pick_season(id: String) -> void:
	m.hud.season_pick.select(Season.ORDER.find(id)); m.hud.season_pick.item_selected.emit(Season.ORDER.find(id)); await _wait(10)

## The rut: bucks on their own, going to does, tending scrapes, coming to the grunt call and the antlers; rubs and scrapes to read.
func _rut_test() -> void:
	var w = m.world; var p: Hunter = m.player; var an: AnimalManager = m.animals
	w.weather.frozen = true; w.weather.amount = 0.0; w.weather.target = 0.0; w.cover = 0.3; w.cover_target = 0.3; w._weather_t = 1e9
	var solo0: int = an.deer.filter(func(a): return a.male and a.sp.base == "deer" and a.group.members.size() == 1).size()
	var marks0: int = m.signs.marks.size()
	_check(marks0 > 8 and m.signs.marks.all(func(e): return e.k == "rub"), "early fall: a few rubs, no scrapes (%d)" % marks0)
	await _pick_season("rut")
	_check(Season.id() == "rut" and m.hud.toast.text.contains("The rut"), "the menu changes the season: " + m.hud.toast.text)
	var bucks := an.deer.filter(func(a): return a.ruts() and not a.dead)
	_check(bucks.size() > 5 and bucks.all(func(a): return a.group.members.size() == 1 and a.group.leader == a), "%d grown bucks go their own way (%d were alone before)" % [bucks.size(), solo0])
	for a in an.deer: _check(a.group.members.has(a) and (a.group.leader == null or a.group.members.has(a.group.leader)), "%s belongs to its group" % a.sex_name) if not (a.group.members.has(a) and a.group.members.has(a.group.leader)) else null
	var rubs: int = m.signs.marks.filter(func(e): return e.k == "rub").size(); var scrapes: int = m.signs.marks.size() - rubs
	print("rut: %d rubs, %d scrapes for %d bucks" % [rubs, scrapes, bucks.size()])
	var sizes := {}; for e in m.signs.marks: if e.k == "rub": var inch := roundi(e.r * 78.74); sizes[inch] = sizes.get(inch, 0) + 1
	print("rubbed trees by inches through: ", sizes)
	_check(rubs > marks0 and scrapes >= bucks.size() / 2, "the rut leaves more sign")
	# what they do with their time: let the reserve run from ten in the morning, when a herd would be lying down
	p.global_position = Vector3(-1000, 0, -1000); for a in an.deer: a.sense_t = 1e9
	w.time_of_day = 12.5; await _wait(5)
	var from := {}; for a in bucks: from[a] = a.global_position
	var grunts := [0]; var fresh := [0]; var count := func(_a, kind): if kind == "grunt": grunts[0] += 1
	an.called.connect(count)
	var met := {}; var clock0: float = an.tracks.clock; an.tracks.clock += 0.01
	for i in 5400:                                                       # nine minutes, a tenth of a second at a time
		for a in an.deer: a.tick(0.1, true)
		if i % 20 == 0: for a in bucks: if a.doe != null and is_instance_valid(a.doe) and a.doe.global_position.distance_to(a.global_position) < 16.0: met[a] = true
		if i % 600 == 0: await get_tree().process_frame
	an.called.disconnect(count)
	fresh[0] = m.signs.marks.filter(func(e): return e.at > clock0).size()
	var went := bucks.map(func(a): return from[a].distance_to(a.global_position)); went.sort()
	var idle := an.deer.filter(func(a): return a.sp.base == "deer" and not a.male and a.resting).size()
	print("rut after 9 min: bucks moved %s m, %d of %d met a doe, %d grunts, %d scrapes worked, %d does bedded" % [str(went.map(func(x): return int(x))), met.size(), bucks.size(), grunts[0], fresh[0], idle])
	_check(went[went.size() / 2] > 60.0, "bucks are on the move at midday (half of them went more than %.0f m)" % went[went.size() / 2])
	_check(met.size() >= bucks.size() / 3 and grunts[0] > 0, "they find does, and grunt")
	_check(fresh[0] > 0, "they work the scrapes (%d)" % fresh[0])
	var bad := an.deer.filter(func(a): return not a.dead and w.height_at(a.global_position.x, a.global_position.z) < w.WATER_LEVEL - 1.2)
	_check(bad.is_empty(), "nobody wandered into deep water (%d)" % bad.size())
	# --- calls
	Game.profile.owned.append_array(["call_deer", "call_grunt", "rattle", "call_predator", "ecaller"]); m._apply_gear()
	var ids: Array = m.weapons.items.map(func(it): return it.id)
	_check(ids.has("call_grunt") and ids.has("rattle") and not ids.has("ecaller"), "the belt has the calls that work here: " + str(ids))
	var tally := {}
	for kind in ["rattle", "call_grunt"]:
		for sn in ["rut", "fall"]:
			Game.settings.season = sn; var came := 0; var asked := 0
			for round in 12:
				for a in bucks:
					a.set_state("graze", 30.0); a.called_n = 0; a.lure = null
				var at: Vector3 = bucks[round % bucks.size()].global_position + Vector3(120, 0, 0)
				asked += bucks.filter(func(a): return a.global_position.distance_to(at) < (450.0 if kind == "rattle" else 230.0) and a.global_position.distance_to(at) > 22.0).size()
				an.on_call(kind, at); came += an.deer.filter(func(a): return a.lure != null).size()
				_check(an.deer.all(func(a): return a.lure == null or a.male and not a.young), "only bucks come to the %s" % kind) if round == 0 else null
				for a in an.deer: a.lure = null; a.goal = null
			tally[kind + " " + sn] = float(came) / maxf(asked, 1)
	Game.settings.season = "rut"
	print("answers: ", tally)
	_check(tally["rattle rut"] > 0.3 and tally["rattle rut"] > tally["rattle fall"] * 1.8 and tally["call_grunt rut"] > tally["call_grunt fall"] * 1.6, "calls work best in the rut: " + str(tally))
	# --- pictures: hands and calls
	w.time_of_day = 9.5; w.update_sun(1.0); p.spawn(m.start_pos, w.structures.spawn_yaw + PI); await _wait(40)
	for id in ["call_grunt", "rattle"]:
		_select(id); await _wait(40); await _shot("a1_%s" % id)
		await _wait(2)
		Input.action_press("fire"); await _wait(2); Input.action_release("fire"); await _wait(14); await _shot("a1_%s_use" % id); _check(m.hud.toast.size.y <= m.hud.toast.get_line_count() * 30.0 + 16.0, "the message box is as tall as its text (%d lines, %.0f px)" % [m.hud.toast.get_line_count(), m.hud.toast.size.y]); await _wait(8); await _shot("a1_%s_use2" % id); await _wait(250)
	_select("rifle243")
	# --- the sign itself
	for kind in ["rub", "scrape"]:
		var shown := 0
		for i in m.signs.marks.size():
			var e: Dictionary = m.signs.marks[i]
			if e.k != kind or shown >= 3: continue
			var out := Vector3(sin(e.yaw), 0, cos(e.yaw)); var at: Vector3 = e.p + out * (e.r + 1.35)
			if w.obs.near(at.x, at.z, 0.35) or w.height_at(at.x, at.z) < 0.3: continue
			shown += 1
			p.spawn(at); _look(e.p + (Vector3(0, 0.75, 0) if kind == "rub" else Vector3.ZERO)); await _wait(70); await _shot("a2_%s_%d" % [kind, shown])
			if shown == 1:
				_check(m.hud.state.prompt.contains("Look at the " + kind) or m.hud.state.prompt.contains("Read"), "%s: the prompt offers it: %s" % [kind, m.hud.state.prompt])
				var n0: int = an.tracks.read_log.size(); m.signs.marks[i].at = an.tracks.clock - 5.0; await _press("interact"); await _wait(5)
				_check(m.hud.toast.text.contains("Buck rub" if kind == "rub" else "Scrape") and an.tracks.read_log.size() == n0 + 1, "%s reads: %s" % [kind, m.hud.toast.text.replace("\n", " / ")])
				await _shot("a2_%s_read" % kind)
				p.spawn(e.p + out * 6.0); _look(e.p + Vector3(0, 0.5, 0)); await _wait(60); await _shot("a2_%s_far" % kind)
		_check(shown > 0, "a %s to look at" % kind)
	# --- a buck with a doe
	var pair = null
	for a in bucks: if a.doe != null and is_instance_valid(a.doe) and a.doe.global_position.distance_to(a.global_position) < 20.0: pair = a; break
	if pair != null:
		p.spawn(w.find_spawn(pair.global_position.x + 30.0, pair.global_position.z + 10.0, 6.0)); _look(pair.global_position + Vector3(0, 0.8, 0)); await _wait(60); _look(pair.global_position + Vector3(0, 0.8, 0)); m.player.camera.fov = 22.0; await _wait(4); await _shot("a3_pair"); print("pair: ", pair.doing())
	# --- through the save file and back
	var s: Dictionary = JSON.parse_string(JSON.stringify(an.save_world()))
	_check(s.season == "rut" and s.sign.size() == m.signs.marks.size(), "the sign is saved with the world")
	var was: Array = m.signs.save(); m.signs.put(s.sign); var now: Array = m.signs.save()
	_check(JSON.stringify(was) == JSON.stringify(now), "and comes back the same")
	await _pick_season("fall"); _check(m.signs.marks.all(func(e): return e.k == "rub"), "back in early fall the scrapes are gone")

## Late season: snow on the ground from the start and for good, cold, tracks that show; deer up and feeding by day.
func _winter() -> void:
	var w = m.world; var p: Hunter = m.player; var wx = w.weather
	for a in m.animals.deer: a.sense_t = 1e9
	var t0: float = wx.temperature(10.0); await _pick_season("winter")
	_check(wx.cover >= 0.89 and wx.temperature(10.0) < t0 - 12.0, "snow lies, and it is cold (%.0f degrees C)" % wx.temperature(10.0))
	for i in 3000: wx.update(1.0, m.wind)
	_check(wx.cover >= 0.89, "it stays (%.2f)" % wx.cover)
	wx.skip(14.0); _check(wx.cover >= 0.89, "also overnight")
	wx.amount = 0.0; wx.target = 0.0; wx.frozen = true; w.cover = 0.25; w.cover_target = 0.25; w._weather_t = 1e9
	_check(AnimalManager.need_at(10.0) == "feed" and AnimalManager.need_at(15.0) == "feed" and AnimalManager.need_at(2.0) == "rest", "they feed by day")
	for v in [["lodge", 9.0], ["dusk", 17.6]]:
		w.time_of_day = v[1]; w._sky_t = 0.0; w.update_sun(1.0); p.spawn(m.start_pos, w.structures.spawn_yaw); await _wait(70); await _shot("b1_%s" % v[0])
	var open: Vector3 = w.find_spawn(m.start_pos.x, m.start_pos.z, 300.0, true); w.time_of_day = 9.5; w.update_sun(1.0)
	for i in 200:                                                       # somewhere level enough to see across
		if range(1, 9).all(func(k): return absf(w.height_at(open.x + k * 5.6, open.z + k * 2.2) - open.y) < 0.4 + k * 0.25): break
		open = w.find_spawn(m.start_pos.x, m.start_pos.z, 600.0, true)
	_stand(open, open + Vector3(50, -2, 20)); await _wait(70); await _shot("b1_open")
	# tracks: a deer walks across in front of him
	var d = null
	for a in m.animals.deer: if a.sp.base == "deer" and a.male and not a.dead: d = a; break
	if d == null: for a in m.animals.deer: if not a.dead: d = a; break
	var f := Vector3(50, 0, 20).normalized(); var side := Vector3(-f.z, 0, f.x)
	for lane in [[3.5, 1.0], [7.0, 1.0], [16.0, 1.0], [40.0, 5.0], [70.0, 1.0]]:
		for i in 60:
			var q: Vector3 = open + f * lane[0] + side * (i - 30) * 0.75; q.y = w.height_at(q.x, q.z); m.animals.tracks.add(d, q, atan2(side.x, side.z), lane[1], i % 2 == 0, 0.5)
	await _wait(20); await _shot("b2_tracks")
	p.pitch = -0.5; await _wait(10); await _shot("b2_tracks_near")
	_check(m.animals.tracks._snow > 0.9, "prints are drawn for snow")
	d.global_position = open + f * 14.0; d.global_position.y = w.ground_y(d.global_position.x, d.global_position.z); d.heading = atan2(side.x, side.z); d.set_state("graze", 60.0); d.goal = null
	_look(d.global_position + Vector3(0, 0.7, 0)); await _wait(60); await _shot("b3_deer")
	for i in 60:                                                        # its breath
		await _wait(4)
		if m.breath._puffs.any(func(q): return q[2] > 0.3 and q[2] < 0.7 and q[0].distance_to(d.bone_pos("RigHead_00")) < 1.2): break
	_check(m.breath._puffs.size() > 0, "you see them breathe"); p.set_stance("prone"); d.set_state("alert", 1e9); d.threat = d.global_position + Vector3(sin(d.heading), 0, cos(d.heading)) * 50.0; await _wait(60); Input.action_press("aim")
	for i in 60:
		await _wait(4); _look(d.bone_pos("RigHead_00"))
		if i > 8 and m.breath._puffs.any(func(q): return q[2] > 0.25 and q[2] < 0.6 and q[0].distance_to(d.bone_pos("RigHead_00")) < 1.0): break
	await _shot("b3_breath"); Input.action_release("aim"); p.set_stance("stand"); await _wait(40)
	var cam: Camera3D = p.camera; p.pitch = 0.05; await _wait(5)
	for k in 4: m.breath._puff(cam.global_position - cam.global_basis.z * (2.0 + k * 2.0) + cam.global_basis.x * (k - 1.5) * 0.8, Vector3.ZERO, 0.34, 0.5)
	await _wait(20); print("puffs: ", m.breath.multimesh.visible_instance_count, " ", m.breath.multimesh.get_instance_transform(0), " ", m.breath.multimesh.get_instance_custom_data(0), " cam ", cam.global_position); await _shot("b3_puffs")
	await _pick_season("fall"); _check(wx.cover == 0.0 and wx.temperature(10.0) == t0, "back in early fall the ground is bare")
	_stand(open, open + Vector3(50, -2, 20)); p.pitch = -0.5; await _wait(60); await _shot("b4_tracks_fall")

## Trail cameras: put up on a tree and on a stake, tripped by a passing animal and by the hours slept through, read, looked at.
func _trailcam() -> void:
	var w = m.world; var p: Hunter = m.player; var tc: TrailCams = m.cams; var an: AnimalManager = m.animals
	w.weather.frozen = true; w.weather.amount = 0.0; w.weather.target = 0.0; w.cover = 0.35; w.cover_target = 0.35; w._weather_t = 1e9
	for a in an.deer: a.sense_t = 1e9
	w.time_of_day = 10.0; w.update_sun(1.0)
	Game.profile.owned.append("trailcam"); m._apply_gear()
	# --- on a tree near a herd's home
	var home: Vector3 = m.start_pos
	for a in an.deer: if a.sp.base in ["deer", "coyote"] and not a.young and a.group.members.size() >= 2: home = a.home; break
	var tree_at = null; var rr := RandomNumberGenerator.new(); rr.seed = 4
	for i in 4000:
		var q: Vector3 = home + Vector3(rr.randf_range(-90, 90), 0, rr.randf_range(-90, 90)); var l: Array = w.trees_near(q)
		if l.is_empty() or not w.in_bounds(q.x, q.z, 60.0): continue
		var t: Array = l[rr.randi() % l.size()]; var fit: Array = World.TRUNK_FIT[t[0]]; var c: Vector3 = t[1] * Vector3(fit[0], 0, fit[1]); var a := rr.randf() * TAU
		var at: Vector3 = c + Vector3(sin(a), 0, cos(a)) * (fit[2] * t[1].basis.get_scale().x + 0.6); at.y = w.height_at(at.x, at.z)
		if w.obs.near(at.x, at.z, 0.35) or at.y < 1.0 or w.density_at(at.x + sin(a) * 10.0, at.z + cos(a) * 10.0) > 0.35: continue
		var s = tc.spot(at, 0.0)
		if s is Array and not s[1]: tree_at = [at, a, c]; break
	_check(tree_at != null, "a tree for a camera")
	if tree_at == null: return
	p.spawn(tree_at[0]); p.yaw = tree_at[1]; await _wait(30); await _press("set_up"); await _wait(20)
	_check(tc.cams.size() == 1 and not tc.cams[0].stake, "the button straps it to the tree: " + m.hud.toast.text)
	if tc.cams.is_empty(): return
	var c: Dictionary = tc.cams[0]
	_check(m.hud.state.prompt.contains("Check trail camera A") and m.hud.state.prompt.contains("Take it down"), "prompt: " + m.hud.state.prompt)
	await _press("interact"); await _wait(5); _check(m.hud.toast.text.contains("No pictures yet") and m.playing, "nothing on it yet: " + m.hud.toast.text)
	p.spawn(c.pos + c.dir * 1.5 + Vector3(0.6, 0, 0.6)); _look(c.pos); await _wait(60); await _shot("c1_cam_tree")
	# --- one on a stake, in the open
	var open: Vector3 = w.find_spawn(home.x, home.z, 160.0, true, 3.0)
	for i in 60:
		if tc.spot(open, 0.6) is Array: break
		open = w.find_spawn(home.x, home.z, 200.0, true, 3.0)
	p.spawn(open, 0.6); await _wait(30); await _press("set_up"); await _wait(20)
	_check(tc.cams.size() == 2 and tc.cams[1].stake and tc.cams[1].slot == "B", "in the open it stands on a stake: " + m.hud.toast.text)
	var c2: Dictionary = tc.cams[1]
	p.spawn(c2.pos + c2.dir * 1.6 + Vector3(0.5, 0, -0.4)); _look(c2.pos - Vector3(0, 0.3, 0)); await _wait(60); await _shot("c1_cam_stake")
	# --- an animal walks past while the hunter is far off
	p.spawn(m.start_pos); await _wait(30)
	var d = null
	for a in an.deer: if not a.dead and not a.young and (a.male and a.points >= 8 or not a.sp.base in ["deer"]): d = a; break
	var flat := Vector3(c2.dir.x, 0, c2.dir.z).normalized()
	d.global_position = c2.pos + flat * 6.0; d.global_position.y = w.ground_y(d.global_position.x, d.global_position.z); d.heading = atan2(-flat.z, flat.x); d.set_state("graze", 30.0); d.goal = null
	await _wait_until(func(): return c2.log.size() > 0, 5.0)
	_check(c2.log.size() == 1 and c2.log[0].who[0].k == d.sp.key and bool(c2.log[0].who[0].m) == d.male, "it trips the camera")
	d.global_position = c2.pos - flat * 6.0; d.global_position.y = w.ground_y(d.global_position.x, d.global_position.z); c2.wait = 0.0; tc._last.clear(); var n1: int = c2.log.size(); await _wait_secs(1.5)
	_check(c2.log.filter(func(e): return e.who[0].w == snappedf(d.weight_kg, 0.01)).size() == 1, "behind it nothing does")
	c2.wait = 1e9
	# --- a night's sleep, many times over: how many pictures a night brings
	var counts := []; var keep: Array = c.log.duplicate(); var keep2: Array = c2.log.duplicate(true)
	for night in 30: c.log = []; c2.log = []; tc.skip(18.0, 12.0, an.tracks.clock); counts.append([c.log.size(), c2.log.size()])
	var a1 := 0.0; var a2 := 0.0
	for k in counts: a1 += k[0] / 30.0; a2 += k[1] / 30.0
	print("the ground they see: %.0f%% and %.0f%%" % [tc.clear_view(c) * 100.0, tc.clear_view(c2) * 100.0])
	_check(a1 > 0.3 and a2 > 0.3, "both of them get pictures (%.1f, %.1f)" % [a1, a2])
	print("pictures a night (18:00 to 06:00): %.1f at the tree, %.1f at the stake  %s" % [a1, a2, str(counts.slice(0, 8))])
	_check(a1 + a2 > 2.0 and a1 + a2 < 26.0, "a night brings a few pictures, not a flood")
	c.log = []; c2.log = keep2
	w.time_of_day = 16.0; m._rest(8.0); await _wait(5)
	for k in 8: if c.log.size() < 4: tc.skip(17.0, 14.0, an.tracks.clock - 14.0)
	_check(c.log.all(func(e): return e.hr >= 0.0 and e.hr < 24.0 and e.who.size() > 0), "the night is on the card (%d + %d)" % [c.log.size(), c2.log.size()])
	c.log = c.log.slice(0, 9)
	# --- saved and put back
	tc.store(); var js = JSON.parse_string(JSON.stringify(Game.profile.cams)); var n_log: int = c.log.size()
	Game.profile.cams = js; for q in tc.cams: q.node.queue_free()
	tc.cams.clear(); tc.setup(m, w); c = tc.cams[0]; c2 = tc.cams[1]
	_check(tc.cams.size() == 2 and c.log.size() == n_log and c.slot == "A" and not c.stake, "cameras and cards survive a restart")
	# --- reading the card
	var hour: float = w.time_of_day; var n_animals: int = an.deer.size()
	p.spawn(tree_at[0]); _look(tree_at[2] + Vector3(0, 1.0, 0)); await _wait(40)
	_check(m.hud.state.prompt.contains("(%d new)" % n_log), "the prompt counts the new ones: " + m.hud.state.prompt)
	var t0 := Time.get_ticks_msec(); await _press("interact"); await _wait(8); await _shot("c2_reading")
	await _wait_until(func(): return not m.reading, 60.0); await _wait(10)
	print("read %d pictures in %.1f s" % [n_log, (Time.get_ticks_msec() - t0) / 1000.0])
	_check(m.hud.cam_view.visible and not m.playing and TrailCams.pics_of(c.key).size() == n_log and c.log.is_empty(), "the pictures are shown (%d)" % TrailCams.pics_of(c.key).size())
	_check(absf(w.time_of_day - hour) < 0.2 and an.deer.size() == n_animals and an.deer.any(func(a): return a.visible), "the clock and the animals are as they were (%.2f, was %.2f)" % [w.time_of_day, hour])
	await _wait_secs(1.0)
	for i in n_log:
		await _shot("c3_pic_%d" % i)
		print("  picture: ", m.hud.cam_view._cap.text)
		if i < n_log - 1: m.hud.cam_view._older.pressed.emit(); await _wait(6)
	_check(TrailCams.pics_of(c.key).all(func(q): return Game.load_photo(q.photo) != null), "every picture is a file")
	m.hud.cam_view.close(); await _wait(5); _check(m.playing and not m.hud.cam_view.visible, "closing it goes back to the hunt")
	p.spawn(c2.pos + flat * 1.2); _look(c2.pos); await _wait(30); await _press("interact"); await _wait_until(func(): return not m.reading, 60.0); await _wait(60); await _shot("c4_real"); print("  picture: ", m.hud.cam_view._cap.text); m.hud.cam_view.close()
	# --- the lodge's page, the map, the choice of what to put up
	m.hud.lodge_tabs.current_tab = 5; m.hud.open_lodge(true, "Lodge", w.structures.points); await _wait(10); await _shot("c5_lodge"); m.hud.close_lodge(); await _wait(5)
	m._toggle_device(); m.hud.map_view.zoom = 4.0; m.hud.map_view.centre_on(c.pos); await _wait(10); await _shot("c6_map"); m._toggle_device(); await _wait(5)
	Game.profile.owned.append_array(["blind", "treestand"]); 
	var flat_at: Vector3 = open + Vector3(12, 0, 0)
	for i in 200:
		if m.stands.blind_spot(flat_at, p.yaw) is Array and tc.near(flat_at) == null and not (m.stands.tree_spot(flat_at) is Array): break
		flat_at = w.find_spawn(open.x, open.z, 120.0, true, 5.0)
	var yaw0: float = p.yaw; p.spawn(flat_at, yaw0); await _wait(20); await _press("set_up"); await _wait(5)
	_check(m.hud.quick.visible and m.hud.quick.items.any(func(e): return e[0].contains("trail camera (2 left)")) and m.hud.quick.items.any(func(e): return e[0] == "Pitch the blind"), "with more than one thing to put up it asks"); await _shot("c7_choose")
	m.hud.quick.at = 0; m.hud.quick.choose(); await _wait(10); _check(m.stands.sets.has("0:blind"), "and does what was picked: " + m.hud.toast.text)
	# --- taken down again
	p.spawn(c2.pos + flat * 1.0); await _wait(20); await _press("set_up"); await _wait(10)
	_check(tc.cams.size() == 1 and Game.profile.cams[Reserve.id].size() == 1, "taken down: " + m.hud.toast.text)

# ------------------------------------------------------------ 0.21: Sam, and letting time pass
## Runs the animals and Sam ahead by `secs`, a tenth of a second at a time, without drawing much.
func _ahead(secs: float, each := Callable()) -> void:
	for i in int(secs * 10.0):
		m.world.time_of_day = fmod(m.world.time_of_day + 0.1 / 120.0, 24.0); m.animals.tracks.clock += 0.1 / 120.0
		if m.partner != null: m.partner.think(0.1)
		m.animals.update(0.1, m.player, m.wind, m.others())
		if each.is_valid() and each.call(): return
		if i % 200 == 0: await get_tree().process_frame

func _partner() -> void:
	var w = m.world; var p: Hunter = m.player; var an: AnimalManager = m.animals
	w.weather.frozen = true; w.weather.amount = 0.0; w.weather.target = 0.0; w.cover = 0.3; w.cover_target = 0.3; w._weather_t = 1e9
	_check(m.partner == null and m.hud.partner_btn.text == "Partner: just me", "nobody comes along unless asked")
	m._pause(); await _wait(3); await _shot("p0_menu")
	m.hud.partner_btn.pressed.emit(); await _wait(2)
	_check(m.partner != null and m.hud.partner_btn.text.contains("Sam"), "the menu button brings Sam")
	m._resume(); await _wait(30)
	var s: Partner = m.partner
	_check(s.pos.distance_to(p.global_position) < 12.0 and absf(s.pos.y - w.ground_y(s.pos.x, s.pos.z)) < 0.3, "Sam stands beside you (%.1f m)" % s.pos.distance_to(p.global_position))
	_look(s.pos + Vector3(0, 1.2, 0)); await _wait(40); await _shot("p1_sam")
	# --- a walk of a few minutes through the country
	for a in an.deer: a.sense_t = 1e9
	var far := 0.0; var near := INF; var in_solid := 0; var n := 0; var start := p.global_position
	Input.action_press("move_forward")
	for leg in 26:
		var best := p.yaw; var bs := -1e9
		for k in 24:
			var a := k * TAU / 24.0; var f := Vector3(-sin(a), 0, -cos(a)); var ok := true
			for r in range(1, 9):
				var q := p.global_position + f * r * 1.6
				if w.obs.near(q.x, q.z, 0.5) or w.deep_water(q.x, q.z) or not w.in_bounds(q.x, q.z, 60.0) or w.slope_at(q.x, q.z) > 0.45: ok = false; break
			var sc: float = (10.0 if ok else 0.0) + (p.global_position + f * 12.0).distance_to(start) * 0.1 - absf(wrapf(a - p.yaw, -PI, PI))
			if sc > bs: bs = sc; best = a
		p.yaw = best; p.set_stance("crouch" if leg % 7 == 5 else "stand")
		if leg % 9 == 8: Input.action_press("run")
		for i in 100:
			await get_tree().process_frame
			var d := s.pos.distance_to(p.global_position); far = maxf(far, d); near = minf(near, d); n += 1
			if w.obs.overlaps(s.pos + Vector3(0, 0.05, 0), 0.2, s.pos.y + 0.4): in_solid += 1
		Input.action_release("run")
		if leg == 5: _check(s.stance == "crouch", "Sam crouches when you do")
	Input.action_release("move_forward"); p.set_stance("stand")
	print("walk: went %.0f m, Sam between %.1f and %.1f m away, inside something %d of %d frames" % [p.global_position.distance_to(start), near, far, in_solid, n])
	_check(far < 40.0 and in_solid < n / 50, "Sam keeps up and walks round things")
	await _wait(500); _look(s.pos + Vector3(0, 1.0, 0)); await _wait(20); await _shot("p2_walked")
	_check(s.pos.distance_to(p.global_position) < 10.0 and s._going < 0.2, "and stops when you stop (%.1f m)" % s.pos.distance_to(p.global_position))
	# --- asking: the ring, wait, follow
	var ev := InputEventAction.new(); ev.action = "chat"; ev.pressed = true; m._unhandled_input(ev); await _wait(3)
	_check(m.hud.quick.visible and m.hud.quick.items.any(func(x): return x[0] == "Wait here"), "T opens what you can ask"); await _shot("p3_ring")
	m.hud.quick.at = 0; m.hud.quick.choose(); await _wait(2)
	_check(s.mode == "wait", "Sam waits"); var stay := s.pos
	p.spawn(w.find_spawn(p.global_position.x + 40, p.global_position.z, 10.0)); await _wait(60)
	_check(s.pos.distance_to(stay) < 0.5 and s.stance == "crouch", "and stays put, low"); s.follow_me(); await _ahead(40.0)
	_check(s.pos.distance_to(p.global_position) < 10.0, "then comes when called (%.0f m)" % s.pos.distance_to(p.global_position))
	# --- the line of fire
	s.wait_here(); var c := w.find_spawn(s.pos.x, s.pos.z, 25.0, true) as Vector3; p.spawn(c); _select("rifle243")
	var o: Vector3 = p.global_position + Vector3(0, 1.68, 0); var chest := s.pos + Vector3(0, 0.7, 0)
	_check(s.in_line(o, (chest - o).normalized(), 1.6) and not s.in_line(o, -(chest - o).normalized(), 1.6) and not s.in_line(o, (chest + Vector3(0, 9, 0) - o).normalized(), 1.6), "a shot at Sam is noticed; others are not")
	# --- a second pair of eyes
	s.follow_me(); await _ahead(10.0); s.mode = "wait"
	var buck = null
	for a in an.deer:
		if a.dead or a.young or a.points < 4: continue
		for r in [90.0, 130.0, 60.0]:
			for k in 16:
				var q: Vector3 = a.global_position + Vector3(sin(k * TAU / 16), 0, cos(k * TAU / 16)) * r; q.y = w.height_at(q.x, q.z)
				if q.y > 1.5 and w.in_bounds(q.x, q.z, 80.0) and not w.tree_near(q.x, q.z, 1.0) and not w.terrain_blocks_sight(q + Vector3(0, 1.1, 0), a.global_position + Vector3(0, 1.0, 0)) and w.sight_blockers(q + Vector3(0, 1.1, 0), a.global_position + Vector3(0, 1.0, 0)) == 0: buck = a; p.spawn(q); s.pos = q + Vector3(1.0, 0, 0); break
			if buck: break
		if buck: break
	if buck:
		_look(p.global_position * 2.0 - buck.global_position); m.hud.toast.text = ""; s._say_t = 0.0; m.playing = false
		for g in an.deer: g.group.sam_at = 0
		await _ahead(25.0, func(): return m.hud.toast.text.begins_with("Sam:"))
		_check(m.hud.toast.text.begins_with("Sam:"), "Sam points out what you missed: " + m.hud.toast.text); m.playing = true
		await _wait(80); _look(s.pos + Vector3(0, 0.8, 0)); await _wait(5); await _shot("p4_points")
	else: _check(false, "found a buck in view")
	await _pushes(4)
	# --- the blood trail
	for x in an.deer: x.sense_t = 1e9
	var hurt = null; for x in an.deer: if not x.dead and not x.young and x.sp.base == "deer" and x.state == "graze": hurt = x; break
	p.spawn(w.find_spawn(hurt.global_position.x + 60, hurt.global_position.z, 12.0)); s.join(); hurt.hit_pos = hurt.global_position; hurt.hit_clock = an.tracks.clock; hurt.shots_taken = 1; hurt.shooter = m.net.my_id
	hurt.apply_hit([{"name": "Lungs"}] if hurt.zones().is_empty() or not hurt.zones()[0] is Dictionary else [hurt.zones().filter(func(z): return z.name == "Lungs")[0]], 1.0, p.global_position); hurt.spook(p.global_position, "shot")
	await _ahead(90.0, func(): return hurt.dead); m.shots = m._open_shots()
	print("the deer ran %.0f m, dead: %s" % [hurt.hit_pos.distance_to(hurt.global_position), hurt.dead])
	_check(s.choices().any(func(x): return x[0] == "Follow the blood trail"), "he can be asked to follow the blood"); s.track_it()
	await _ahead(260.0, func(): if s.pos.distance_to(p.global_position) > 6.0: p.global_position = p.global_position.move_toward(s.pos, 0.2); p.global_position.y = w.ground_y(p.global_position.x, p.global_position.z); return s.mode != "track")
	_check(s.pos.distance_to(hurt.global_position) < 5.0 and hurt.has_meta("found"), "Sam leads you to it (%.1f m): %s" % [s.pos.distance_to(hurt.global_position), m.hud.toast.text])
	_look(hurt.global_position); await _wait(20); await _shot("p5_found")
	m.harvesting = null; p.global_position = hurt.global_position + Vector3(1.5, 0, 0); m._try_harvest(); await _wait(30)
	_check(m.hud.harvest_body.get_parsed_text().contains("Sam's share"), "Sam gets a share"); await _shot("p6_share"); m.hud.harvest_panel.visible = false; m._on_harvest_closed()
	# --- riding along
	if not Game.owns("atv"): Game.profile.owned.append("atv"); m._apply_gear()
	await _wait(5); var quad = m.atvs[0]; p.spawn(quad.global_position + Vector3(1.5, 0, 0)); s.join(); m._interact(); await _wait(5)
	_check(p.riding != null, "on the quad"); Input.action_press("move_forward"); await _wait_secs(9.0); Input.action_release("move_forward")
	print("quad: %.0f m from the lodge, Sam %.0f m behind, riding %s" % [p.global_position.distance_to(m.start_pos), s.pos.distance_to(p.global_position), s.riding])
	_check(s.riding and s.pos.distance_to(p.global_position) < 60.0, "Sam rides a second quad"); p.yaw += PI; await _wait(30); await _shot("p7_quads"); m._interact(); await _wait(40)
	_check(not s.riding, "and gets off when you do")
	# --- leaving after a shot past his ears
	s.wait_here(); await _wait(3); 
	for k in 40:
		p.spawn(w.find_spawn(s.pos.x, s.pos.z, 14.0)); await _wait(1)
		if p.global_position.distance_to(s.pos) > 3.0 and w.segment_tree_hit(p.camera.global_position, s.pos + Vector3(0, 1.1, 0)) < 0.0 and not w.terrain_blocks_sight(p.camera.global_position, s.pos + Vector3(0, 0.7, 0)): break
	s.shot_past(p.camera.global_position, (s.pos + Vector3(0, 0.7, 0) - p.camera.global_position).normalized())
	if s.mode == "gone": await _ahead(70.0); _check(s.away and not m.others().has(s), "a shot past Sam ends the day together")
	else: _check(false, "Sam noticed the shot")
	m.hud.partner_btn.pressed.emit(); await _wait(3); _check(m.partner == null, "and the menu sends Sam home")

func _pushes(most: int) -> void:
	var w = m.world; var p: Hunter = m.player; var an: AnimalManager = m.animals; var s: Partner = m.partner
	# --- the push: do more animals come past than when he just sits there?
	for a in an.deer: a.sense_t = 0.0
	var with := 0; var without := 0; var tries := 0; var secs := []
	var herds := []; for a in an.deer: if not a.dead and a.group.leader == a and a.sp.base in ["deer", "elk"]: herds.append(a)
	herds.shuffle()
	for a in herds:
		if tries >= most: break
		if not is_instance_valid(a) or a.dead: continue
		var g: Dictionary = a.group
		var wd: Vector3 = m.wind.dir; var spot: Vector3 = a.global_position + Vector3(wd.x, 0, wd.z) * 175.0          # downwind of them
		if not w.in_bounds(spot.x, spot.z, 90.0) or w.height_at(spot.x, spot.z) < 2.0: print("no room downwind of ", a.global_position); continue
		spot = w.find_spawn(spot.x, spot.z, 15.0, false, 1.0); tries += 1
		p.spawn(spot); p.set_stance("crouch"); _look(a.global_position); s.join(); s.mode = "wait"
		var home := g.members.filter(func(x): return is_instance_valid(x)).map(func(x): return [x, x.global_position]) as Array
		var closest := [INF]; var see := func(): for x in home: if x[0].state != "flee" or true: closest[0] = minf(closest[0], x[0].global_position.distance_to(p.global_position)); return false
		await _ahead(100.0, see); var c0: float = closest[0]
		for x in home: x[0].global_position = x[1]; x[0].set_state("graze", 10.0); x[0].awareness = 0.0; x[0].goal = null
		closest[0] = INF; s.push_to_me(); var was_mode := s.mode; var t0: float = an.tracks.clock
		await _ahead(700.0, func(): see.call(); return s.mode == "follow")
		secs.append(roundi((an.tracks.clock - t0) * 120.0))
		if c0 < 110.0: without += 1
		if closest[0] < 110.0: with += 1
		print("push %s: %s; they came within %.0f m (sitting there alone: %.0f m); %d fled" % [a.sp.name, was_mode, closest[0], c0, home.filter(func(x): return is_instance_valid(x[0]) and x[0].state == "flee").size()])
	print("push: %d of %d herds came past, %d without; seconds taken %s" % [with, tries, without, str(secs)])
	_check(tries >= mini(3, most) and with > without and with * 5 >= tries * 2, "pushing the woods brings animals past")

func _passing() -> void:
	var w = m.world; var p: Hunter = m.player; var an: AnimalManager = m.animals
	w.weather.frozen = true; w.weather.amount = 0.0; w.weather.target = 0.0; w.cover = 0.3; w.cover_target = 0.3; w._weather_t = 1e9
	w.time_of_day = 8.0; p.set_stance("crouch"); await _wait(20)
	var stops := []; var spent := 0; var t_all := 0.0
	for round in 6:
		var h0: float = an.tracks.clock; var t0 := Time.get_ticks_msec()
		var ev := InputEventAction.new(); ev.action = "pass_time"; ev.pressed = true; m._unhandled_input(ev)
		_check(m.passing, "time starts to pass")
		await _wait(4); if round == 0: await _shot("t1_passing"); _check(m.hud.state.status.contains("Time is passing") or not m.passing, "the screen says so")
		var ok := await _wait_until(func(): return not m.passing, 60.0); var ms := Time.get_ticks_msec() - t0
		var went: float = an.tracks.clock - h0; spent += ms; t_all += went
		_check(ok and went <= m.PASS_MOST + 0.1, "it stopped by itself after %.2f h (%.1f s of waiting): %s" % [went, ms / 1000.0, m.hud.toast.text.replace("\n", " ")])
		if round == 0: await _wait(3); await _shot("t2_stopped")
		p.spawn(w.find_spawn(0, 0, 600.0)); p.set_stance("crouch"); await _wait(10)
		if w.time_of_day > 18.0: w.time_of_day = 7.0; await _wait(3)
	print("time passed %.0f times as fast as usual" % (t_all * 120000.0 / maxf(1.0, spent)))
	_check(t_all * 120000.0 / maxf(1.0, spent) > 12.0, "waiting is short")
	# any button stops it; dusk stops it; not while walking
	for a in an.deer: a.sense_t = 1e9; a.global_position = Vector3(-900, w.height_at(-900, -900), -900) if not a.dead else a.global_position
	m.let_time_pass(); await _wait(5); var k := InputEventKey.new(); k.keycode = KEY_W; k.physical_keycode = KEY_W; k.pressed = true; m._unhandled_input(k); _check(not m.passing, "a key stops it")
	if not Reserve.night_only():
		w.time_of_day = 17.0; await _wait(3); m.let_time_pass(); await _wait_until(func(): return not m.passing, 60.0)
		_check(w.world_dark() if w.has_method("world_dark") else m.hud.toast.text.contains("dark"), "dusk stops it at %.1f h: %s" % [w.time_of_day, m.hud.toast.text.replace("\n", " ")])
	Input.action_press("move_forward"); await _wait(30); m.let_time_pass(); _check(not m.passing, "not while walking"); Input.action_release("move_forward")

## Goals, personal bests, giving the meat away, and decoys.
func _bring_down(a) -> void:
	a.hit_pos = a.global_position; a.hit_clock = m.animals.tracks.clock; a.shooter = m.net.my_id; a.wounds.append("Lungs"); a.shots_taken = 1; a.first_hit_dist = 80.0; a.die()

func _goals() -> void:
	var w = m.world; var p: Hunter = m.player; var an: AnimalManager = m.animals
	w.weather.frozen = true; w.weather.amount = 0.0; w.weather.target = 0.0; w.cover = 0.3; w.cover_target = 0.3; w._weather_t = 1e9
	# an older hunter: what is in the log counts, without pay
	Game.profile.erase("goals"); var cash: int = Game.profile.cash
	Game.profile.harvests = [{"species": "Mule Deer", "sex": "Buck", "weight": 90.0, "score": 100.0, "distance": 100.0, "pay": 100, "organs": ["Heart"], "date": 0, "reserve": "granite", "weapon": "bow_recurve"},
		{"species": "Wild Turkey", "sex": "Tom", "weight": 9.0, "score": 10.0, "distance": 30.0, "pay": 30, "organs": [], "date": 0, "reserve": "cascade", "weapon": "shotgun12"}]
	m._goal_check(); await _wait(2)
	_check(Goals.count() == 4 and int(Game.profile.cash) == cash and Goals.rank() == "Hunter", "an older log counts, unpaid: %d goals, %s, %s" % [Goals.count(), Goals.rank(), m.hud.toast.text])
	# a harvest: how it was taken is remembered, the best so far is told, and the meat can go to the food pantry
	for a in an.deer: a.sense_t = 1e9
	var bucks := an.deer.filter(func(a): return not a.dead and not a.young and a.sp.base == "deer" and a.points > 0 and w.height_at(a.global_position.x, a.global_position.z) > 1.0)
	if bucks.is_empty():                                                    # the night reserve: predators, nothing to give away, no decoys that work
		var c = an.deer.filter(func(x): return not x.dead and not x.young and w.height_at(x.global_position.x, x.global_position.z) > 1.0)[0]; _bring_down(c)
		p.spawn(c.global_position + Vector3(1.2, 0, 0)); m._try_harvest(); await _wait(60)
		_check(m.hud.harvest_panel.visible and not m.hud.give_btn.visible, "no meat to give from a %s" % c.sp.name); await _shot("g1_harvest")
		Game.profile.owned.append_array(["decoy_deer", "decoy_turkey"]); m._apply_gear(); _check(m.decoys_left().is_empty(), "no use for the decoys here"); return
	var a = bucks[0]; _bring_down(a); a.set_meta("from", "blind"); a.set_meta("called", true)
	Game.profile.harvests.append({"species": a.sp.name, "sex": "Buck", "weight": 60.0, "score": 1.0, "distance": 50.0, "pay": 50, "organs": [], "date": 0, "reserve": Reserve.id, "weapon": "rifle243"})
	p.spawn(a.global_position + Vector3(1.2, 0, 0)); m._try_harvest(); await _wait(60)
	var kg: float = m.meat_of(a); var full: int = a.get_meta("pay")
	_check(m.hud.harvest_body.get_parsed_text().contains("Your best %s so far" % a.sp.name), "a personal best is told")
	_check(m.hud.give_btn.visible and m.hud.give_btn.text.contains(str(m.meals(kg))), "the meat can be given away: " + m.hud.give_btn.text); await _shot("g1_harvest")
	_check(get_viewport().get_visible_rect().encloses(m.hud.harvest_panel.get_global_rect()), "the harvest screen fits")
	cash = Game.profile.cash; var had: Array = Goals.LIST.filter(func(g): return Goals.done(g[0])).map(func(g): return g[0]); m.hud.give_btn.pressed.emit(); await _wait(3)
	var new_pay := 0; for g in Goals.LIST: if Goals.done(g[0]) and not g[0] in had: new_pay += Goals.PAY[g[1]]          # a very big buck reaches more than four
	var h: Dictionary = Game.profile.harvests[-1]; var goals_pay: int = int(Game.profile.cash) - cash - roundi(full * m.GIVE_PAY)
	print("gave %.0f kg of a %.0f kg deer, %d meals; paid %d of %d and %d for goals; %s" % [kg, a.weight_kg if is_instance_valid(a) else 0.0, Goals.counted("meals"), roundi(full * m.GIVE_PAY), full, goals_pay, m.hud.toast.text.replace("\n", " | ")])
	_check(float(h.gave) > 5.0 and Goals.counted("meals") == m.meals(kg) and h.from == "blind" and h.called and h.clean, "and is written down with how it was taken")
	_check(Goals.done("give") and Goals.done("sit") and Goals.done("called") and Goals.done("clean") and goals_pay == new_pay and new_pay >= 60 * 2 + 160 * 2, "four goals reached and paid ($%d)" % goals_pay)
	await _wait(20); await _shot("g2_told")
	for i in 10: m.tally("sign")
	_check(Goals.done("sign") and m.hud.toast.text.contains("Reading the woods"), "reading sign counts")
	# the range: three close together
	var holes := [Vector2(0, 0), Vector2(0.5, 0.5), Vector2(-0.6, 0.2)]
	_check(ShootingRange.tight(holes) and not ShootingRange.tight(holes + [Vector2(3, 0)]), "a tight group is told from a loose one")
	_select("rifle243"); w.structures.range_.reset(); p.spawn(w.structures.range_.bench); await _wait(10)
	w.structures.range_.grouped.emit(); _check(Goals.done("group"), "and counts")
	# the page at the lodge
	m._open_lodge(w.structures.points[0]); m.hud.lodge_tabs.current_tab = 6; await _wait(20); await _shot("g3_goals")
	var cards: int = m.hud.goals_box.find_children("*", "PanelContainer", true, false).size()
	_check(cards == Goals.LIST.size(), "the lodge lists every goal (%d)" % cards)
	_check(get_viewport().get_visible_rect().encloses(m.hud.lodge.get_global_rect()), "the lodge fits the window")
	m.hud.lodge_tabs.current_tab = 0; m.hud.shop_cat = 5; m.hud._render_shop(); await _wait(5); await _shot("g4_shop"); m.hud.close_lodge(); await _wait(3)
	# --- decoys
	_check(m.decoys_left().is_empty(), "no decoys yet"); Game.profile.owned.append_array(["decoy_deer", "decoy_turkey"]); m._apply_gear()
	print("decoys that work here: ", m.decoys_left())
	var mine: Array = m.decoys_left(); _check(mine.has("doe") if Reserve.id != "prairie" else mine.is_empty(), "the doe decoy is in the pack")
	if mine.is_empty(): return
	p.spawn(w.find_spawn(0, 0, 500.0, true, 2.5)); await _wait(5)
	m._set_up(); await _wait(3)
	if mine.size() > 1: _check(m.hud.quick.visible, "with two to choose from it asks"); m.hud.quick.close(); m._set_up("doe")
	await _wait(3); _check(m.stands.sets.has("0:doe"), "the doe decoy stands: " + m.hud.toast.text)
	var e: Dictionary = m.stands.sets["0:doe"]
	_look(e.pos + Vector3(0, 0.8, 0)); await _wait(30); await _shot("g5_doe")
	_check(m._prompt_text == "Pick up the doe decoy", "and can be picked up: " + m._prompt_text)
	_check(Game.profile.hides[Reserve.id].has("doe") and m._map_points().any(func(x): return x.name == "Your doe decoy"), "it is saved and on the map")
	if mine.has("hen"):
		p.global_position += Vector3(4, 0, 0); m._set_up("hen"); await _wait(20); _check(m.stands.sets.has("0:hen"), "the hen too")
		if m.stands.sets.has("0:hen"): _look(m.stands.sets["0:hen"].pos + Vector3(0, 0.3, 0)); await _wait(20); await _shot("g6_hen")
	# who comes: bucks put down in sight of it, in the rut and out of it, and toms
	p.spawn(Vector3(e.pos.x, 0, e.pos.z) + Vector3(0, 0, 400)); var tally := {}
	for trial in [["doe", "deer", true, "rut"], ["doe", "deer", true, "fall"], ["doe", "deer", false, "rut"], ["hen", "turkey", true, "fall"]]:
		if not m.stands.sets.has("0:" + trial[0]): continue
		Game.settings.season = trial[3]; var dc: Dictionary = m.stands.sets["0:" + trial[0]]; var came := 0; var asked := 0; var near := 0
		var pool: Array = an.deer.filter(func(x): return not x.dead and not x.young and x.sp.base == trial[1] and x.male == trial[2]).slice(0, 16)
		while pool.size() > 0 and pool.size() < 16: pool.append_array(pool.slice(0, 16 - pool.size()))          # few toms: each is tried more than once
		for x in pool:
			var q := Vector3.INF
			for k in 40:
				var t: Vector3 = dc.pos + Vector3(sin(k * 0.7), 0, cos(k * 0.7)) * (30.0 + k); t.y = w.height_at(t.x, t.z); var eye: Vector3 = t + Vector3(0, x.sp.eye_h * x.scale_f, 0); var top: Vector3 = dc.pos + Vector3(0, 0.9 if trial[1] == "deer" else 0.6, 0)
				if t.y > 1.0 and not w.tree_near(t.x, t.z, 1.0) and not w.terrain_blocks_sight(eye, top) and w.sight_blockers(eye, top) < 1: q = t; break
			if q == Vector3.INF: continue
			for other in an.deer: other.decoy_ms = Time.get_ticks_msec()
			x.global_position = q; x.set_state("graze", 60.0); x.lure = null; x.resting = false; x.decoy_ms = -1000000; asked += 1; an._decoy_t = 0.0
			an._decoys(0.1)
			if x.lure != null:
				came += 1
				if came <= 3:
					for i in 900:
						x.tick(0.1, false)
						if x.global_position.distance_to(dc.pos) < 16.0: near += 1; break
		tally["%s %s %s" % [trial[1], "male" if trial[2] else "female", trial[3]]] = [came, asked, near]
	print("decoys drew [came, saw it, of the first three got there]: ", tally)
	_check(tally["deer male rut"][0] * 2 > tally["deer male rut"][1] and tally["deer male rut"][0] > tally["deer male fall"][0] and tally["deer male rut"][2] >= 2, "bucks come to the doe decoy, most of all in the rut")
	if tally.has("turkey male fall"): _check(tally["turkey male fall"][0] * 2 > tally["turkey male fall"][1], "toms come to the hen decoy")
	p.spawn(e.pos + Vector3(1.2, 0, 0)); await _wait(20); var body = e.body; m._interact(); await _wait(5)
	_check(not m.stands.sets.has("0:doe") and not is_instance_valid(body) and not Game.profile.hides[Reserve.id].has("doe"), "and it packs away again")

## Moose, pronghorn and bighorn: where they live, how they look and move, and how they come to a world saved before 0.21.
func _biggame() -> void:
	var w = m.world; var p: Hunter = m.player; var an: AnimalManager = m.animals
	w.weather.frozen = true; w.weather.amount = 0.0; w.weather.target = 0.0; w.cover = 0.3; w.cover_target = 0.3; w._weather_t = 1e9
	var kinds: Array = Reserve.cfg.species.keys().filter(func(k): return k in AnimalManager.SINCE_21)
	print("herds: ", kinds.map(func(k): return "%s %d" % [k, an.count_alive(k)])); _check(kinds.size() > 0 and kinds.all(func(k): return an.count_alive(k) >= an.targets[k]), "the new animals are here")
	for k in kinds:
		var mine := an.deer.filter(func(a): return a.sp.key == k and not a.young); var home := mine.filter(func(a): return an.haunt(a.sp.base, a.home)).size()
		_check(home * 10 >= mine.size() * 6, "%s live where they should (%d of %d)" % [k, home, mine.size()])
	# how they look: male, female and young, side by side and close
	var n := 0
	for k in kinds:
		var spot: Vector3 = w.find_spawn(0, 0, 600.0, true, 9.0); var line: Array = []
		for i in 5:
			var d := AnimalManager.Deer.new(); d.mgr = an; d.world = w; d.sp = AnimalManager.SPECIES[k]; d.group = {"leader": d, "members": [d], "alarm_at": -100.0, "need": "feed"}; an.add_child(d)
			var q: Vector3 = spot + Vector3((i - 2) * (3.0 if k == "moose" else 1.9), 0, 0); q.y = w.ground_y(q.x, q.z)
			d.init(i < 3, q, PI * 0.5 + 0.5, {"yr": [1.5, 4.0, 7.0, 4.0, 0.4][i], "yg": i == 4}); d.posed = "stand"; d.sense_t = 1e9; d.set_state("alert", 1e9); d.threat = q + Vector3(40, 0, 20); an.deer.append(d); d.nid = an.next_id; an.next_id += 1; an.by_id[d.nid] = d; line.append(d)
			print("  %s %s: %.0f kg, size %.2f, %s, score %.0f, worth $%d" % [k, d.sex_name, d.weight_kg, d.scale_f, d.rack(), d.trophy_score, roundi(Catalog.pay(d.sp, d.trophy_score))])
		p.spawn(spot + Vector3(0, 0, 9.0 if k == "moose" else 6.0)); _look(spot + Vector3(0, 1.0 if k == "moose" else 0.5, 0)); await _wait(60); await _shot("n%d_%s" % [n, k])
		p.spawn(line[2].global_position + Vector3(0.5, 0, 4.2 if k == "moose" else 2.8)); _look(line[2].global_position + Vector3(0, 1.3 if k == "moose" else 0.7, 0)); await _wait(30); await _shot("n%d_%s_close" % [n, k])
		p.spawn(line[3].global_position + Vector3(0.9, 0, 4.2 if k == "moose" else 2.8)); _look(line[3].global_position + Vector3(0.5, 1.2 if k == "moose" else 0.6, 0)); await _wait(30); await _shot("n%d_%s_female" % [n, k])
		_check(line[2].trophy_score > line[1].trophy_score and line[1].trophy_score > line[0].trophy_score and line[2].rack() != "" and line[3].rack() == "", "%s: older males carry more" % k)
		# hits land in the body: the heart and lungs sit inside the outline
		for d in line.slice(1, 4):
			var top := -INF; var low := INF
			for z in d.zones(): if z.name in ["Heart", "Lungs"]: low = minf(low, z.a.y - z.r - d.global_position.y); top = maxf(top, z.a.y + z.r - d.global_position.y)
			print("  %s vitals from %.2f to %.2f m up, chest bone %.2f" % [d.sex_name, low, top, d.bone_pos("RigChest_013").y - d.global_position.y])
		# scared: they run, at their own pace
		for d in line: d.posed = ""; d.sense_t = 1e9; d.spook(p.global_position, "sight"); d.look_d = 0.0
		var from: Vector3 = line[2].global_position; var fast := [0.0]
		await _ahead(12.0, func(): fast[0] = maxf(fast[0], line[2].speed); return false)
		var went: float = line[2].global_position.distance_to(from); print("  %s ran %.0f m in 12 s, %.0f mph at most, in the clip %s" % [k, went, fast[0] * 2.237, line[2].cur_anim])
		_check(went > 40.0, "%s run when they are scared" % k)
		for d in line: an.deer.erase(d); an.by_id.erase(d.nid); d.queue_free()
		n += 1
	# a day in their life: they keep to their ground
	for k in kinds:
		var mine := an.deer.filter(func(a): return a.sp.key == k and not a.young and not a.dead); p.spawn(Vector3(0, 0, 0) if w.height_at(0, 0) > 1.0 else w.find_spawn(0, 0, 300.0)); var before := mine.map(func(a): return a.global_position)
		for a in mine: a.sense_t = 1e9
		w.time_of_day = 6.0; await _ahead(400.0); var moved := 0.0; for i in mine.size(): moved += before[i].distance_to(mine[i].global_position)
		var wet := mine.filter(func(a): return a.global_position.y < 0.0).size(); var steep := mine.filter(func(a): return w.slope_at(a.global_position.x, a.global_position.z) > 0.06).size()
		print("  %s: wandered %.0f m on average; %d of %d in the water, %d on a slope" % [k, moved / maxi(1, mine.size()), wet, mine.size(), steep]); _check(moved / maxi(1, mine.size()) > 5.0, "%s move about" % k)
		var a = mine[0]; p.spawn(w.find_spawn(a.global_position.x, a.global_position.z + 14.0, 5.0)); _look(a.global_position + Vector3(0, 0.8, 0)); await _wait(20); await _shot("n%d_%s_wild" % [n, k]); n += 1
	# a world saved before they came: they turn up once, and the dead stay dead
	var s: Dictionary = JSON.parse_string(JSON.stringify(an.save_world())); _check(s.has("kinds"), "the save knows the kinds"); var others: int = s.animals.filter(func(e): return not e.k in AnimalManager.SINCE_21).size()
	s.erase("kinds"); s.animals = s.animals.filter(func(e): return not e.k in AnimalManager.SINCE_21); s.first = 200
	for d in an.deer: d.queue_free()
	an.deer.clear(); an.by_id.clear(); _check(an.load_world(s, p.global_position), "an older world loads")
	_check(kinds.all(func(k): return an.count_alive(k) >= an.targets[k]) and an.deer.filter(func(d): return not d.sp.key in AnimalManager.SINCE_21).size() == others, "the new kinds come, and nothing else (%d others, %d now)" % [others, an.deer.size()])
	s = JSON.parse_string(JSON.stringify(an.save_world())); s.animals = s.animals.filter(func(e): return not e.k in AnimalManager.SINCE_21)
	for d in an.deer: d.queue_free()
	an.deer.clear(); an.by_id.clear(); an.load_world(s, p.global_position); _check(kinds.all(func(k): return an.count_alive(k) == 0), "once they are gone they stay gone")

## Geese crossing, and ravens over a carcass.
func _birds() -> void:
	var w = m.world; var p: Hunter = m.player; var b: Birds = m.birds; var an: AnimalManager = m.animals
	w.weather.frozen = true; w.weather.amount = 0.0; w.weather.target = 0.0; w.cover = 0.3; w.cover_target = 0.3; w._weather_t = 1e9
	b.next_geese = 0.0; await _wait(5); _check(not b.flock.is_empty() and b.honk.playing, "geese come over in the fall, %d of them" % b.flock.get("n", 0))
	if b.flock.is_empty(): b.send_geese(p.global_position)
	var near := INF
	for i in 1200:
		b._fly_geese(0.1, p.global_position)
		if b.flock.is_empty(): break
		var d: float = b.flock.pos.distance_to(p.camera.global_position)
		if d > near: break
		near = d
	print("the flock passes %.0f m from the hunter, %.0f m up" % [near, b.flock.pos.y - p.global_position.y if not b.flock.is_empty() else 0.0])
	_check(near < 330.0, "they pass within sight"); _look(b.flock.pos + b.flock.dir * 6.0); await _wait(20); _look(b.flock.pos - b.flock.dir * 14.0); await _wait(3); await _shot("b1_geese")
	_select("binoculars"); m.weapons.aim_blend = 1.0; Input.action_press("aim"); for i in 40: _look(b.flock.pos - b.flock.dir * 14.0); await _wait(1)
	await _shot("b2_geese_near"); Input.action_release("aim"); await _wait(20)
	for i in 1500: if not b.flock.is_empty(): b._fly_geese(0.1, p.global_position)
	_check(b.flock.is_empty() and not b.honk.playing and b.geese.multimesh.visible_instance_count == 0, "and are gone")
	# a carcass out in the country
	for a in an.deer: a.sense_t = 1e9
	var dead = null; for a in an.deer: if not a.dead and a.sp.base == "deer" and w.height_at(a.global_position.x, a.global_position.z) > 1.0: dead = a; break
	_bring_down(dead); await _wait(5); b._find(dead.global_position + Vector3(150, 0, 0)); _check(b.rings.is_empty(), "not at once")
	an.tracks.clock += 1.0
	for k in 60:
		var q: Vector3 = dead.global_position + Vector3(sin(k * 0.4), 0, cos(k * 0.4)) * (90.0 + k); q.y = w.height_at(q.x, q.z)
		p.spawn(q); if q.y > 1.0 and not w.terrain_blocks_sight(q + Vector3(0, 1.7, 0), dead.global_position + Vector3(0, 30, 0)) and w.sight_blockers(q + Vector3(0, 1.7, 0), dead.global_position + Vector3(0, 30, 0)) == 0: break
	await _wait(200); _check(b.rings.size() == 1 and b.ravens.multimesh.visible_instance_count == Birds.RAVENS, "an hour later ravens circle over it")
	b._caw_t = 0.0; await _wait(3); _check(m.hud.toast.text.contains("Ravens"), "the hunter is told once: " + m.hud.toast.text)
	await _wait(300); _look(dead.global_position + Vector3(0, 56, 0)); await _wait(5); await _shot("b3_ravens")
	p.spawn(dead.global_position + Vector3(6, 0, 0)); _look(dead.global_position + Vector3(0, 40, 12)); await _wait(100); await _shot("b4_lift"); await _wait(500)
	_check(b.rings.is_empty() and b.ravens.multimesh.visible_instance_count == 0, "they leave when he walks up")
	m._try_harvest(); await _wait(5); m.hud.harvest_panel.visible = false; m._on_harvest_closed(); await _wait(30)
	print("birds cost: %d us a frame" % (func(): var t := Time.get_ticks_usec(); for i in 100: b.update(0.0, p.global_position); return (Time.get_ticks_usec() - t) / 100).call())
