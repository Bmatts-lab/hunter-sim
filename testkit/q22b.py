P='project/scripts/'
def sub(f,a,b,n=1):
    s=open(P+f,encoding='utf-8').read()
    assert s.count(a)>=1,(f,a[:70],s.count(a))
    s=s.replace(a,b,n); open(P+f,'w',encoding='utf-8',newline='\n').write(s)
A='animals.gd'
sub(A,'''			floating = not puppet            # the host's copy drifts; joined players follow its stream''','''			floating = not puppet            # the host's copy drifts; joined players follow its stream''')
sub(A,'''		if sp.base == "turkey" or SIMPLE.has(sp.base):         # no death clip: it stops and tips over
			_collapse(); return''','''		if not floating and not puppet and world.slope_at(global_position.x, global_position.z) > SLIDE_FROM: sliding = true; slide_v = 0.4; slide_wait = 1.0
		if sp.base == "turkey" or SIMPLE.has(sp.base):         # no death clip: it stops and tips over
			_collapse(); return''')
sub(A,'''	# --------------------------------------------------------- behaviour
	func tick(dt: float, far: bool) -> void:''','''	## Nothing stays lying on a cliff: it slides down until the ground levels out, or until a rock or a tree stops it.
	const SLIDE_FROM := 0.2                # 1 - cos of the slope: about 37 degrees
	var sliding := false
	var slide_v := 0.0
	var slide_wait := 0.0
	var _smear := 0.0
	func slide(dt: float) -> void:
		slide_wait -= dt
		if slide_wait > 0.0: return
		var p := global_position; var n: Vector3 = world.normal_at(p.x, p.z); var down := Vector3(n.x, 0, n.z)
		slide_v = minf(slide_v + 9.8 * (down.length() - 0.62 * n.y) * dt, 8.0)
		var stop := slide_v <= 0.05 or down.length() < 0.05
		if not stop:
			var q := p + down.normalized() * slide_v * n.y * dt; q.y = world.height_at(q.x, q.z)
			if not world.in_bounds(q.x, q.z, 10.0) or (world.obs.overlaps(q, 0.4) and not world.obs.overlaps(p, 0.4)): stop = true
			else:
				global_position = q; lie_along(1.0 - exp(-dt * 6.0))
				_smear += slide_v * dt
				if _smear > 1.6: _smear = 0.0; mgr.drop_blood(q, 0.02)
				if q.y < world.WATER_LEVEL - 0.35:
					sliding = false; floating = true; global_position.y = float_y(); set_meta("sent_dead", false); mgr.floated.emit(self); return
		if stop: sliding = false; slide_v = 0.0; set_meta("sent_dead", false)          # one last update to joined players: where it came to rest

	## Turns the carcass to lie along the ground it is on now (k: how much of the way).
	func lie_along(k: float) -> void:
		var n: Vector3 = world.normal_at(global_position.x, global_position.z)
		var f := global_transform.basis.z; f = f - n * f.dot(n)
		if f.length_squared() < 1e-4: return
		f = f.normalized()
		quaternion = quaternion.slerp(Basis(n.cross(f).normalized(), n, f).get_rotation_quaternion(), k)

	# --------------------------------------------------------- behaviour
	func tick(dt: float, far: bool) -> void:''')
sub(A,'''		if d.floating: d.drift(dt)''','''		if d.floating: d.drift(dt)
		elif d.sliding: d.slide(dt)''')
sub(A,'''d.get_meta("sent_dead", false) and not d.floating: continue''','''d.get_meta("sent_dead", false) and not d.floating and not d.sliding: continue''')
sub(A,'''			d.global_position = d.global_position.lerp(d.net_pos, 1.0 - exp(-dt * 3.0))''','''			d.global_position = d.global_position.lerp(d.net_pos, 1.0 - exp(-dt * 3.0))
			if d.global_position.y > world.WATER_LEVEL and world.height_at(d.global_position.x, d.global_position.z) > world.WATER_LEVEL - 0.3: d.lie_along(1.0 - exp(-dt * 5.0))          # it slid down a slope''')
M='main.gd'
sub(M,'''	if clipped and player.perch == null: status.append(''','''	if playing and lesson == null and weapons.aiming and weapons.current.kind == "weapon" and not Game.peaceful:          # the sight rests on something the law protects
		_law_t -= dt
		if _law_t < 0.0:
			_law_t = 0.15; var on = _animal_at(0.008); _law_n = _law_n + 1 if on != null and not on.dead and on.protected() else 0
			if _law_n > 0: _law = "DON'T SHOOT: %s. Protected, and the fine is $%d" % ["this is a %s" % on.sex_name.to_lower() if on.young else "she has cubs with her", 250 if on.sp.base == "deer" else 500]
		if _law_n >= 2: status.append(_law)
	else: _law_n = 0
	if clipped and player.perch == null: status.append(''')
sub(M,'''var _prompt_for := ""         #''','''var _law := ""                # what the sight is on, if it is protected
var _law_n := 0
var _law_t := 0.0
var _prompt_for := ""         #''')
# ------------------------------------------------------- tests
T='autotest.gd'
sub(T,'''	if args.has("trophy"):''','''	if args.has("photos"):
		await _photos(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("cliff"):
		await _cliff(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("trophy"):''')
sub(T,'''func _trophy() -> void:''','''## The trophy photo at the places where real hunts ended (testkit/data/spots.json), and at others that are hard to photograph:
## in the reeds, in the water, on a slope, among trees. Saves every picture; checks that the way from the lens is clear.
func _photos() -> void:
	var w = m.world; var p: Hunter = m.player; var list := []; var rnd := RandomNumberGenerator.new(); rnd.seed = 5
	for a in m.animals.deer: a.sense_t = 1e9
	if args.has("spots"):
		for s in JSON.parse_string(FileAccess.get_file_as_string(args.spots)): if s.r == Reserve.id: list.append([s.key, s.male, s.x, s.z, s.yg])
	var keys: Array = Reserve.cfg.species.keys(); var want := int(args.get("more", "8")); var k := 0
	for i in 4000:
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
		if img != null: img.save_jpg(str(args.get("out", "user://")) + "/ph_%02d_%s.jpg" % [n, s[0]], 0.9)
		m.animals.remove(a); n += 1
	_check(m.get_children().filter(func(c): return c is SubViewport or c is RemoteHunter or (c is CanvasLayer and c.layer == -5)).is_empty(), "the camera, the posed hunter and the held picture are gone")

## What dies on a cliff slides down it, comes to rest somewhere gentler or against something, and can be reached. And the
## sight warns about a protected animal before the shot.
func _cliff() -> void:
	var w = m.world; var p: Hunter = m.player; var rnd := RandomNumberGenerator.new(); rnd.seed = 9; var done := 0; var far := []
	for a in m.animals.deer: a.sense_t = 1e9
	var keys: Array = Reserve.cfg.species.keys()
	for i in 60000:
		if done >= 10: break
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
	p.spawn(at2 + Vector3(18, 0, 0)); m.weapons.equip(0); await _wait(40)
	Controls.press("aim") if Controls.has_method("press") else Input.action_press("aim")
	for i in 90: _look(mom.global_position + Vector3(0, 0.8, 0)); await _wait(1)
	_check(m.hud.status_lbl.text.contains("DON'T SHOOT"), "the sight on a %s warns: %s" % [mom.sex_name, m.hud.status_lbl.text]); await _shot("72_protected")
	_look(mom.global_position + Vector3(0, 12.0, 0)); await _wait(30)
	_check(not m.hud.status_lbl.text.contains("DON'T SHOOT"), "and stops when it is off it")
	Input.action_release("aim")

func _trophy() -> void:''')
