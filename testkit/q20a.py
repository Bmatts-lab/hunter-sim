from pl import F
# ---------------------------------------------------------------- weather: colder, and snow that stays
f = F('weather.gd')
f.rep('return float(Reserve.cfg.air.temp) + 7.0 *', 'return float(Reserve.cfg.air.temp) + float(Season.def().temp) + 7.0 *')
f.rep('''	if not Game.testing and Game.settings.get("precip", true) and rng.randf() < chance: begin(rng.randf_range(0.4, 0.9), true)
''', '''	if not Game.testing and Game.settings.get("precip", true) and rng.randf() < chance: begin(rng.randf_range(0.4, 0.9), true)
	new_season()

## The ground as this time of year leaves it.
func new_season() -> void:
	cover = float(Season.def().snow)
	if cover > 0.0: wet = 0.0
	snow = temperature(world.time_of_day) < FREEZE
	_look_t = 0.0
''')
f.rep('''		elif temperature(world.time_of_day) > FREEZE: cover = maxf(0.0, cover - dt / 900.0)
''', '''		elif temperature(world.time_of_day) > FREEZE: cover = maxf(0.0, cover - dt / 900.0)
		cover = maxf(cover, float(Season.def().snow))                # late in the season it lies until spring
''')
f.rep('cover = maxf(0.0, cover - hours * 0.12 * float(temperature(world.time_of_day) > FREEZE))', 'cover = maxf(float(Season.def().snow), cover - hours * 0.12 * float(temperature(world.time_of_day) > FREEZE))')
f.save()

# ---------------------------------------------------------------- net: everyone hunts in the host's season
f = F('net.gd')
f.rep('"wx": w.weather.pack()}', '"wx": w.weather.pack(), "season": Season.id()}')
f.rep('''	w.weather.unpack(ws.get("wx", []))
''', '''	w.weather.unpack(ws.get("wx", []))
	if Season.host != str(ws.get("season", "")): Season.host = str(ws.get("season", "")); m.new_season()
''')
f.save()

# ---------------------------------------------------------------- animals: the rut, and feeding by day in the snow
f = F('animals.gd')
f.rep('''static func need_at(hr: float) -> String:
''', '''static func need_at(hr: float) -> String:
	if Season.winter():                                             # cold and short of food: on their feet most of the day
		if hr >= 11.0 and hr < 12.0: return "drink"
		return "feed" if (hr >= 6.0 and hr < 11.0) or (hr >= 13.5 and hr < 22.5) else "rest"
''')
f.rep('''## What an undisturbed herd wants at this hour.
''', '''## The season turned, or the hunt begins: for the rut every grown buck goes his own way.
func new_season() -> void:
	if puppets or not Season.rut(): return
	for d in deer.duplicate():
		if not d.ruts() or d.dead: continue
		d.resting = false; d.roam_t = rng.randf_range(0.0, 30.0)
		var g: Dictionary = d.group
		if g.members.size() < 2: continue
		g.members.erase(d)
		if g.leader == d:
			g.leader = g.members[0]
			for o in g.members: if not o.dead and not o.young: g.leader = o; break
		d.group = {"leader": d, "members": [d], "alarm_at": -100.0, "need": "feed", "wary": wary(g), "wary_at": Time.get_ticks_msec()}

## A doe for a rutting buck to look up: one of the nearest few, not the one he has just left.
func doe_for(buck, last):
	var near := []
	for d in deer:
		if d.sp.base == "deer" and not d.male and not d.young and not d.dead and d != last and d.state == "graze":
			var gap: float = d.global_position.distance_to(buck.global_position)
			if gap < 900.0: near.append([gap, d])
	near.sort_custom(func(a, b): return a[0] < b[0])
	return near[rng.randi() % mini(near.size(), 4)][1] if near.size() else null

## What an undisturbed herd wants at this hour.
''')
# calls
f.rep('"call_predator": "predator", "ecaller": "predator"}.get(id, "deer")', '"call_predator": "predator", "ecaller": "predator", "call_grunt": "grunt", "rattle": "rattle"}.get(id, "deer")')
f.rep('"predator": 600.0 if id == "ecaller" else 400.0}[base]', '"predator": 600.0 if id == "ecaller" else 400.0, "grunt": 230.0, "rattle": 450.0}[base]')
f.rep('''		if a.sp.base != base and not (base == "predator" and a.sp.base in ["coyote", "fox", "bobcat"]): continue
		var d: float = a.global_position.distance_to(pos)
		if d > reach: continue
''', '''		var fight: bool = base in ["grunt", "rattle"] and a.sp.base == "deer"        # a rival: talk between bucks
		if a.sp.base != base and not fight and not (base == "predator" and a.sp.base in ["coyote", "fox", "bobcat"]): continue
		var d: float = a.global_position.distance_to(pos)
		if d > reach: continue
		if fight and (not a.male or a.young):
			if base == "rattle" and d < 90.0 and not a.young: a.awareness = maxf(a.awareness, 0.4); a.threat = pos; a.set_state("alert", 5.0)      # does want no part of it
			continue
''')
f.rep('''		if base == "predator": chance = {"coyote": 0.75''', '''		if base == "deer" and Season.rut() and a.male: chance = 0.8                 # a doe's voice, in November
		if fight: chance = a.answers(base)
		if base == "predator": chance = {"coyote": 0.75''')
# the buck
f.rep('''	var years := 3.0
	var young := false''', '''	var years := 3.0
	# the rut
	var roam_t := 0.0            # seconds until he looks for another doe, or walks to a scrape
	var doe = null               # the one he is after
	var scrape := -1             # or the scrape he is on his way to (BuckSign.marks)
	var chase_t := 8.0
	var hurry := 0.0             # walks (or trots) to where he is going at this speed; 0: at his ease
	func ruts() -> bool: return Season.rut() and male and not young and sp.base == "deer" and years >= 1.5 and posed == ""

	## How likely a buck is to come to a grunt or to antlers rattled together: in the rut the big ones want to know who it is.
	func answers(kind: String) -> float:
		if kind == "grunt": return (0.75 if years >= 2.5 else 0.5) if Season.rut() else 0.25
		if Season.rut(): return 0.7 if years >= 3.5 else (0.45 if years >= 2.5 else 0.15)
		return 0.18 if years >= 2.5 else 0.05

	## November: from doe to doe, and past the scrapes in between. He hardly lies down. False: nothing to do, he wanders.
	func _rut(dt: float) -> bool:
		if not ruts(): return false
		resting = false; roam_t -= dt; home = global_position
		if doe != null and (not is_instance_valid(doe) or doe.dead or doe.state in ["flee", "wounded"]): doe = null; roam_t = minf(roam_t, 5.0)
		if roam_t <= 0.0:
			var last = doe; doe = null; scrape = -1; hurry = 0.0; goal = null
			roam_t = rnd.randf_range(100.0, 260.0)
			if rnd.randf() < 0.45 and mgr.signs != null: scrape = mgr.signs.scrape_for(global_position)
			if scrape < 0: doe = mgr.doe_for(self, last)
		if doe == null and scrape < 0: return false
		var to: Vector3 = doe.global_position if doe != null else mgr.signs.marks[scrape].p
		var gap := Vector2(to.x - global_position.x, to.z - global_position.z).length()
		if scrape >= 0 and gap < 2.5:                                 # paws it over, and stands about there
			mgr.signs.freshen(scrape); scrape = -1; goal = null; hurry = 0.0; roam_t = rnd.randf_range(12.0, 30.0); state_t = roam_t; return true
		if doe != null and gap < 14.0:                                # with her: he stays close, and now and then pushes her on
			hurry = 0.0; chase_t -= dt
			if gap > 7.0 and goal == null: goal = to + (global_position - to).normalized() * 4.5; hurry = sp.walk
			if chase_t < 0.0:
				chase_t = rnd.randf_range(10.0, 30.0)
				if rnd.randf() < 0.7: mgr.called.emit(self, "grunt")
				if rnd.randf() < 0.6 and doe.state == "graze" and not doe.resting: doe.pushed_from(global_position); hurry = sp.trot * 0.8
			return true
		if goal == null:
			goal = _toward(to, gap); hurry = sp.trot * 0.75 if gap > 150.0 else sp.walk * 1.2
			if goal == null: roam_t = minf(roam_t, 4.0)
		return true

	## A stretch of the way there, over dry and not too steep ground: the nearest heading that has one.
	func _toward(to: Vector3, gap: float):
		var ang := atan2(to.x - global_position.x, to.z - global_position.z); var step := minf(gap - 1.5, rnd.randf_range(30.0, 65.0))
		for k in 11:
			var a := ang + 0.3 * ((k + 1) / 2) * (1.0 if k % 2 == 0 else -1.0)
			var q := global_position + Vector3(sin(a), 0, cos(a)) * step
			if world.height_at(q.x, q.z) > 0.6 and world.slope_at(q.x, q.z) < 0.2 and world.in_bounds(q.x, q.z, 80.0): return q
		return null

	## A buck bothers her: she trots off a little way.
	func pushed_from(p: Vector3) -> void:
		var g = _toward(global_position + (global_position - p).normalized() * rnd.randf_range(25.0, 45.0), rnd.randf_range(25.0, 45.0))
		if g != null: goal = g; hurry = sp.trot * 0.8; resting = false; state_t = 12.0

	var young := false''')
f.rep('''				elif _stay_close(dt): pass
''', '''				elif _stay_close(dt) or _rut(dt): pass
''')
f.rep('''				if goal != null and not resting:
					target_speed = sp.trot * 0.8 if young''', '''				if goal == null: hurry = 0.0
				if goal != null and not resting:
					target_speed = hurry if hurry > 0.0 and lure == null else (sp.trot * 0.7 if lure != null and ruts() and lure.distance_squared_to(global_position) > 900.0 else 0.0)
					if target_speed == 0.0: target_speed = sp.trot * 0.8 if young''')
f.rep('''					state_t = 6.0 + rnd.randf() * 18.0
					if not resting and rnd.randf() < 0.55: _pick_goal()''', '''					state_t = 6.0 + rnd.randf() * 18.0
					if not resting and doe == null and scrape < 0 and rnd.randf() < 0.55: _pick_goal()''')
f.rep('''		if s != "graze": resting = false; lure = null
''', '''		if s != "graze": resting = false; lure = null; hurry = 0.0; roam_t = minf(roam_t, 40.0)
''')
f.rep('''		stim *= 1.0 + AnimalManager.wary(group)
''', '''		stim *= 1.0 + AnimalManager.wary(group)
		if doe != null: stim *= 0.6                                       # his mind is on her
''')
f.rep('''		if lure != null: return "Coming to the call"
''', '''		if lure != null: return "Coming to the call"
		if state == "graze" and doe != null and is_instance_valid(doe): return "Following a doe"
		if state == "graze" and scrape >= 0: return "On the move"
''')
f.rep('''var tracks = null              # TrackSystem
''', '''var tracks = null              # TrackSystem
var signs = null               # BuckSign: rubs and scrapes
''')
f.rep('''	return {"v": 1, "clock":''', '''	return {"v": 1, "season": Season.id(), "sign": signs.save() if signs != null else [], "clock":''')
f.save()

# ---------------------------------------------------------------- tracks: in snow they show from farther off
f = F('tracks.gd')
f.rep('''varying float hl;
''', '''uniform float snow = 0.0;
varying float hl;
''')
f.rep('''	float fade = 1.0 - smoothstep(mix(22.0, 60.0, hl), mix(32.0, 80.0, hl), dist);
	float a = max(max(hole * 0.9, rim * 0.45), halo) * a0 * fade;
''', '''	float fade = 1.0 - smoothstep(mix(mix(22.0, 60.0, hl), 75.0, snow), mix(mix(32.0, 80.0, hl), 110.0, snow), dist);
	hole = mix(hole, 1.0 - smoothstep(0.95, 1.25, d), snow);        // punched through the snow, one ragged hole
	float a = max(max(hole * 0.9, rim * mix(0.45, 0.3, snow)), halo) * a0 * fade;
''')
f.rep('''	ALBEDO = mix(dirt, vec3(0.95, 0.62, 0.15), hl * 0.6);
''', '''	dirt = mix(dirt, mix(vec3(0.5, 0.54, 0.6), vec3(0.17, 0.2, 0.26), hole), snow);
	ALBEDO = mix(dirt, vec3(0.95, 0.62, 0.15), hl * 0.6);
''')
f.rep('''func add(d, p: Vector3,''', '''## How much snow lies: prints in it are bigger, blue-grey holes you can see from much farther off.
var _snow := -1.0
func set_snow(cover: float) -> void:
	var s := smoothstep(0.35, 0.7, cover)
	if absf(s - _snow) < 0.02: return
	_snow = s; (material_override as ShaderMaterial).set_shader_parameter("snow", s)

func add(d, p: Vector3,''')
f.rep('''	var s: float = (1.18 if big else (1.05 if d.male else 0.92)) * d.sp.print
''', '''	var s: float = (1.18 if big else (1.05 if d.male else 0.92)) * d.sp.print * (1.0 + 0.5 * maxf(_snow, 0.0))
''')
f.save()
