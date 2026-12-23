exec(open("E:/Claude/hunter-godot/testkit/q21a.py").read().split("# ---- partner:")[0])
A = "animals.gd"
sub(A, 'const BEAR_SCENE := preload(', '## Moose, pronghorn and bighorn (0.21): the same skeleton and clips as the elk, prepared by tools/build_big_game.py\nconst MOOSE_SCENE := preload("res://assets/sketchfab/moose.glb")\nconst PRONGHORN_SCENE := preload("res://assets/sketchfab/pronghorn.glb")\nconst BIGHORN_SCENE := preload("res://assets/sketchfab/bighorn.glb")\nconst BEAR_SCENE := preload(')
sub(A, '	"bear": {"key": "bear", "base": "bear",', '''	"moose": {"key": "moose", "base": "moose", "name": "Moose", "male": "Bull", "female": "Cow", "base_pay": 1000, "head": "RigHead_00", "tough": 2.0,
		"weight_m": [320.0, 560.0], "weight_f": [270.0, 390.0], "scale": [0.96, 1.18], "zone": 1.6, "offset_z": 0.0, "eye_h": 1.6, "tint_f": Color(1.3, 1.2, 1.06), "cover": 0.5,
		"walk": 1.3, "trot": 4.5, "run": 13.0, "sight": 110.0, "hearing": 1.2, "smell": 170.0, "group": 1.0, "male_ratio": 0.5, "print": 2.0},
	"pronghorn": {"key": "pronghorn", "base": "pronghorn", "name": "Pronghorn", "male": "Buck", "female": "Doe", "base_pay": 290, "head": "RigHead_00", "tough": 0.9,
		"weight_m": [42.0, 62.0], "weight_f": [34.0, 50.0], "scale": [0.58, 0.68], "zone": 1.3, "offset_z": 0.0, "eye_h": 1.65, "cover": -1.2, "herd_min": 4,
		"walk": 1.3, "trot": 5.0, "run": 19.0, "sight": 260.0, "hearing": 0.8, "smell": 110.0, "group": 10.0, "male_ratio": 0.3, "print": 0.92},
	"bighorn": {"key": "bighorn", "base": "bighorn", "name": "Bighorn Sheep", "male": "Ram", "female": "Ewe", "base_pay": 1150, "head": "RigHead_00", "tough": 1.2,
		"weight_m": [75.0, 135.0], "weight_f": [50.0, 80.0], "scale": [0.55, 0.72], "zone": 1.35, "offset_z": 0.0, "eye_h": 1.6, "cover": -0.4, "up": 1.6, "steep": 0.26, "herd_min": 4,
		"walk": 1.1, "trot": 3.8, "run": 11.0, "sight": 230.0, "hearing": 0.9, "smell": 130.0, "group": 8.0, "male_ratio": 0.4, "print": 1.05},
	"bear": {"key": "bear", "base": "bear",''')
sub(A, 'const SCENES := {"deer": DOE_SCENE, "elk": ELK_SCENE,', '''## Kinds built on the same skeleton that carry antlers or horns: the males' weight goes by age, all of them stamp and look back.
const HOOFED := ["deer", "elk", "moose", "pronghorn", "bighorn"]
## Came with 0.21: put out once in a world saved before that.
const SINCE_21 := ["moose", "pronghorn", "bighorn"]
const SCENES := {"moose": MOOSE_SCENE, "pronghorn": PRONGHORN_SCENE, "bighorn": BIGHORN_SCENE, "deer": DOE_SCENE, "elk": ELK_SCENE,''')
sub(A, '"bear": {"weight": 0.25, "size": 0.55, "name": "Cub"}}', '"bear": {"weight": 0.25, "size": 0.55, "name": "Cub"},\n	"moose": {"weight": 0.32, "size": 0.62, "name": "Calf"}, "pronghorn": {"weight": 0.42, "size": 0.68, "name": "Fawn"}, "bighorn": {"weight": 0.38, "size": 0.66, "name": "Lamb"}}')
sub(A, 'for key in ["elk", "bear"]:\n		var m: Node3D = SCENES[key]', 'for key in ["elk", "bear", "moose", "pronghorn", "bighorn"]:\n		var m: Node3D = SCENES[key]')
sub(A, 'const BODY_R := {', 'const BODY_R := {"moose": 0.42, "pronghorn": 0.36, "bighorn": 0.38, ')
sub(A, 'const SPAWN_CLEAR := {', 'const SPAWN_CLEAR := {"moose": 2.3, "pronghorn": 1.3, "bighorn": 1.3, ')
sub(A, '	if sp.base == "elk": size = maxi(size, 3)\n', '	if sp.base == "elk": size = maxi(size, 3)\n	size = maxi(size, int(sp.get("herd_min", 1)))\n')
sub(A, 'var n := 1 if m.sp.base == "elk" else (1 + int(rng.randf() < 0.3) if m.sp.base == "deer" else rng.randi_range(1, 3))', 'var n := rng.randi_range(1, 3) if m.sp.base == "bear" else (1 + int(rng.randf() < 0.3) if m.sp.base in ["deer", "pronghorn"] else 1)')
sub(A, '''	for i in 60:
		# deer: half the herds on open feeding ground; elk like meadows; bears keep to timber
		var base: String = SPECIES[key].base
		var open: bool = base == "elk" or (base == "deer" and rng.randf() < 0.5)
		var p: Vector3 = world.find_spawn(0, 0, 900.0, open)
		if p.distance_to(avoid) < min_dist or p.y > float(Reserve.cfg.treeline) + 45.0: continue
''', '''	var base: String = SPECIES[key].base; var picky: bool = base in ["moose", "pronghorn", "bighorn"]
	for i in (500 if picky else 60):
		# deer: half the herds on open feeding ground; elk like meadows; bears keep to timber
		var open: bool = base in ["elk", "pronghorn"] or (base == "deer" and rng.randf() < 0.5)
		var p: Vector3 = world.find_spawn(0, 0, 900.0, open)
		if p.distance_to(avoid) < min_dist or p.y > float(Reserve.cfg.treeline) + (110.0 if base == "bighorn" else 45.0): continue
		if picky and i < 440 and not haunt(base, p): continue
''')
sub(A, 'func count_alive(key: String) -> int:', '''## Is this the kind of place it lives in? Moose keep by the water, pronghorn out in the wide open, bighorn beside steep ground.
func haunt(base: String, p: Vector3) -> bool:
	var wet := 0; var steep := 0; var bare := 0
	for k in 16:
		var a := k * TAU / 8.0; var r := 45.0 if k < 8 else 85.0; var x := p.x + sin(a) * r; var z := p.z + cos(a) * r
		if world.height_at(x, z) < world.WATER_LEVEL: wet += 1
		elif world.density_at(x, z) < 0.22: bare += 1
		if world.slope_at(x, z) > 0.17: steep += 1
	match base:
		"moose": return wet >= 1
		"pronghorn": return bare >= 13 and steep <= 2
		"bighorn": return steep >= 5
	return true

func count_alive(key: String) -> int:''')
sub(A, 'func populate(avoid: Vector3, _groups := 0) -> void:\n	for key in targets:\n', 'func populate(avoid: Vector3, only := []) -> void:\n	for key in targets:\n		if only.size() and not key in only: continue\n')
sub(A, 'tries += 1; _place(key, avoid, 200.0)\n	first_count = alive()\n', 'tries += 1; _place(key, avoid, 200.0)\n	if only.is_empty(): first_count = alive()\n')
sub(A, 'func load_world(s: Dictionary) -> bool:', 'func load_world(s: Dictionary, avoid := Vector3.ZERO) -> bool:')
sub(A, '	first_count = maxi(int(s.get("first", 0)), alive())\n', '''	# kinds that came to this reserve with a later version of the game are put out once; nothing else comes back
	var known: Array = s.get("kinds", targets.keys().filter(func(k): return not k in SINCE_21)); var fresh := targets.keys().filter(func(k): return not k in known); var had := alive()
	if fresh.size(): populate(avoid, fresh)
	first_count = maxi(int(s.get("first", 0)) + alive() - had, alive())
''')
sub(A, 'return {"v": 1, "season": Season.id(),', 'return {"v": 1, "kinds": targets.keys(), "season": Season.id(),')
sub(A, 'if male and sp.base in ["deer", "elk"]: weight_kg = lerpf', 'if male and sp.base in HOOFED: weight_kg = lerpf')
sub(A, 'if sp.has("tint"): m.albedo_color = sp.tint                     # coat colour of this kind', 'if sp.has("tint"): m.albedo_color = sp.tint                     # coat colour of this kind\n					if sp.has("tint_f") and not male: m.albedo_color = sp.tint_f')
sub(A, '		heading = h\n		home = pos\n', '''		if sp.base in SINCE_21:
			var grown := clampf((years - 1.5) / 5.0, 0.0, 1.0); var old := male and not young; climb = sp.has("steep")
			for mi in model.find_children("Horn*", "MeshInstance3D", true, false):
				var full := str(mi.name).begins_with("HornM"); mi.visible = old if full else (not old and (sp.base == "pronghorn" or not young))
				if full and sp.base != "pronghorn": mi.transform = mi.transform.scaled_local(Vector3.ONE * (lerpf(0.5, 1.0, pow(grown, 0.7)) if sp.base == "moose" else lerpf(0.55, 1.0, pow(grown, 0.7))))
			if old:
				antler_size = lerpf(0.5, 1.0, pow(grown, 0.7)); var bit := fposmod(weight_kg * 7.31, 1.0)              # the same on every PC
				if sp.base == "moose": points = 6 + int(grown * 5.5 + bit * 1.4) * 2
				elif sp.base == "bighorn": horn = lerpf(17.0, 37.0, pow(grown, 0.7)) + bit * 4.0
				else: horn = lerpf(9.0, 14.0, pow(grown, 0.7)) + bit * 2.5
		heading = h
		home = pos
''')
sub(A, '	var points := 0\n', '	var points := 0\n	var horn := 0.0               # horns that are measured, not counted: inches along the curve\n	## What it carries, in the words the binoculars and the harvest screen use.\n	func rack() -> String: return "%d pts" % points if points > 0 else ("horns %d in" % roundi(horn) if horn > 0.0 else "")\n')
sub(A, 'if not sp.base in ["deer", "elk", "bear"]: return', 'if not sp.base in HOOFED and sp.base != "bear": return')
sub(A, '"neck": lerpf(1.0, 1.42, g) if sp.base == "deer" else lerpf(1.0, 1.15, g)', '"neck": lerpf(1.0, {"deer": 1.42, "bighorn": 1.2, "pronghorn": 1.08}.get(sp.base, 1.15), g)')
sub(A, '			if male: return snappedf(points * 9.0 + antler_size', '''			if sp.base == "moose": return snappedf(points * 9.0 + antler_size * 110.0 + weight_kg * 0.2, 0.1) if male else snappedf(weight_kg * 0.3, 0.1)
			if horn > 0.0: return snappedf(horn * (4.4 if sp.base == "bighorn" else 5.2), 0.1)
			if male: return snappedf(points * 9.0 + antler_size''')
sub(A, 'elif sp.base in ["deer", "elk"] and rnd.randf() < 0.45', 'elif sp.base in HOOFED and rnd.randf() < 0.45')
sub(A, 'if sp.base in ["deer", "elk"] and rnd.randf() < odds', 'if sp.base in HOOFED and rnd.randf() < odds')
sub(A, '''					elif sp.base == "deer":
						call_t = rnd.randf_range(240.0, 700.0)''', '''					elif sp.base == "moose":
						call_t = rnd.randf_range(60.0, 160.0) if male and rut else rnd.randf_range(300.0, 800.0)
						if male and rut: mgr.called.emit(self, "moose")
					elif sp.base == "deer":
						call_t = rnd.randf_range(240.0, 700.0)''')
sub(A, 'if (ha < world.WATER_LEVEL - (1.1 if lure != null else 0.2)', 'if (ha < world.WATER_LEVEL - (1.1 if lure != null or sp.base == "moose" else 0.2)')
sub(A, 'if world.in_bounds(c.x, c.z, 90.0) and world.slope_at(c.x, c.z) < 0.13 and', 'if world.in_bounds(c.x, c.z, 90.0) and world.slope_at(c.x, c.z) < float(sp.get("steep", 0.13)) and')
sub(A, '			if world.height_at(g.x, g.z) > 1.0 and world.slope_at(g.x, g.z) < 0.13 and', '			if world.height_at(g.x, g.z) > (-0.7 if sp.base == "moose" else 1.0) and world.slope_at(g.x, g.z) < float(sp.get("steep", 0.13)) and')
sub(A, '''		var h: float = world.height_at(p.x, p.z); var d: float = world.density_at(p.x, p.z)
		match need:
''', '''		var h: float = world.height_at(p.x, p.z); var d: float = world.density_at(p.x, p.z)
		if sp.base == "moose" and need == "feed": return h > -0.7 and h < 1.6                              # water plants and willows, belly deep if need be
		if sp.base == "pronghorn" and need == "rest": return h > 1.5 and d < 0.15                          # in the open, where they see anything coming
		if sp.base == "bighorn" and need == "rest": return h > 1.5 and d < 0.4 and world.slope_at(p.x, p.z) > 0.06          # on the slope
		match need:
''')
sub(A, 'var score: float = world.density_at(q.x, q.z) * 0.8 + cos(off) * 1.0\n', 'var score: float = world.density_at(q.x, q.z) * float(sp.get("cover", 0.8)) + cos(off) * 1.0          # pronghorn trust their legs, and keep to the open\n						if sp.has("up"): score += clampf((world.height_at(q.x, q.z) - global_position.y) / 30.0, -0.6, 0.6) * float(sp.up)          # sheep go up\n')
sub(A, 'var fight: bool = base in ["grunt", "rattle"] and a.sp.base == "deer"        # a rival: talk between bucks', 'var fight: bool = base in ["grunt", "rattle"] and a.sp.base == "deer" or base == "grunt" and a.sp.base == "moose"        # a rival: talk between bucks (or bulls)')
sub(A, 'if fight: chance = a.answers(base)', 'if fight: chance = a.answers(base) if a.sp.base == "deer" else (0.7 if Season.rut() else 0.3)')
# ---- the rest of the game
sub("anim_rig.gd", 'const ALIAS := {"fox": "coyote", "elk": "deer", "bear": "deer"}', 'const ALIAS := {"fox": "coyote", "elk": "deer", "bear": "deer", "moose": "deer", "pronghorn": "deer", "bighorn": "deer"}')
sub("audio.gd", 'var big: bool = base in ["elk", "bear"]', 'var big: bool = base in ["elk", "bear", "moose"]')
sub("audio.gd", '		"bear": play_at("snort", pos, -8.0, 200.0, 0.0, 14.0, 0.6)\n', '		"bear": play_at("snort", pos, -8.0, 200.0, 0.0, 14.0, 0.6)\n		"moose": play_at("snort", pos, -7.0, 260.0, 0.0, 16.0, 0.68)\n		"bighorn": play_at("snort", pos, -9.0, 250.0, 0.0, 14.0, 1.12)\n		"pronghorn": play_at("snort", pos, -8.0, 300.0, 0.0, 16.0, 1.4)\n')
sub("audio.gd", '-10.0 if key == "deer" else -6.0, 200.0, t', '-10.0 if key in ["deer", "pronghorn", "bighorn"] else -6.0, 200.0, t')
sub("audio.gd", '		"yip": play_at("coyote"', '		"moose": play_at("grunt_%d" % (rng.randi() % 3), pos, -3.0, 500.0, 0.0, 34.0, rng.randf_range(0.5, 0.58))\n		"yip": play_at("coyote"')
sub("main.gd", '"grunt": 130.0, "yip": 1500.0', '"grunt": 130.0, "moose": 380.0, "yip": 1500.0')
sub("main.gd", '"grunt": "Buck grunting", "yip"', '"grunt": "Buck grunting", "moose": "Bull moose grunting", "yip"')
sub("main.gd", '(" · %d pts" % best.points) if best.points > 0 else ""', '(" · " + best.rack()) if best.rack() != "" else ""')
sub("main.gd", '("%s · %d pts" % [str(a.trophy_score), a.points]) if a.points > 0 else str(a.trophy_score)', '("%s · %s" % [str(a.trophy_score), a.rack()]) if a.rack() != "" else str(a.trophy_score)')
sub("main.gd", '"Fawns, calves and cubs are"', '"Fawns, calves, lambs and cubs are"')
sub("main.gd", '"moose": 0.38, "bear": 0.3', '"moose": 0.38, "pronghorn": 0.36, "bighorn": 0.36, "bear": 0.3')
sub("main.gd", 'if not animals.load_world(saved): saved', 'if not animals.load_world(saved, player.global_position): saved')
sub("breath.gd", '1.4 if a.sp.base == "elk" else 1.0', '1.4 if a.sp.base in ["elk", "moose"] else 1.0')
sub("trailcam.gd", 'if sp.base in ["deer", "elk", "turkey"] else sp.name', 'if sp.base in AnimalManager.HOOFED or sp.base == "turkey" else sp.name')
sub("weapons.gd", '"call_grunt": ["deer"]', '"call_grunt": ["deer", "moose"]')
sub("catalog.gd", 'at other times only now and then."}', 'at other times only now and then. Bull moose answer it too."}')
sub("partner.gd", '	return "%s, %s" % [a.sp.name, a.sex_name.to_lower()]\n', '	if a.horn > 0.0: return "%s, %s, horns about %d inches" % [a.sp.name, a.sex_name.to_lower(), roundi(a.horn / 2.0) * 2]\n	return "%s, %s" % [a.sp.name, a.sex_name.to_lower()]\n')
sub("goals.gd", '[28, "Master hunter"]', '[30, "Master hunter"]')
sub("goals.gd", '	["bow", 1, "Close enough"', '	["moose", 1, "North woods giant", "Harvest a moose.", 1],\n	["bow", 1, "Close enough"')
sub("goals.gd", '	["recurve", 2, "Stick and string"', '	["ram", 2, "High country", "Harvest a bighorn ram.", 1],\n	["recurve", 2, "Stick and string"')
sub("goals.gd", '		"turkey", "elk", "bear": return', '		"ram": return int(hs.any(func(h): return _base(h) == "bighorn" and str(h.sex) == "Ram"))\n		"turkey", "elk", "bear", "moose": return')
sub("goals.gd", '_base(h) in ["elk", "bear"]))', '_base(h) in ["elk", "bear", "moose"]))')
sub("goals.gd", '"Harvest an elk or bear with the muzzleloader."', '"Harvest an elk, moose or bear with the muzzleloader."')
sub("goals.gd", '_base(h) in ["deer", "elk"]))', '_base(h) in AnimalManager.HOOFED))')
sub("reserve.gd", 'steep timbered benches. Long shots, big elk."', 'steep timbered benches. Long shots, big elk, bighorn on the slopes and pronghorn in the open."')
sub("reserve.gd", 'Whitetails slip along every shoreline."', 'Whitetails slip along every shoreline, and moose wade in the bogs."')
sub("reserve.gd", '{"mule": 48, "rm_elk": 24, "grizzly": 3, "bear": 3}', '{"mule": 42, "rm_elk": 20, "grizzly": 3, "bear": 3, "bighorn": 10, "pronghorn": 12}')
sub("reserve.gd", '{"whitetail": 66, "bear": 7, "rm_elk": 9, "turkey": 18}', '{"whitetail": 62, "bear": 7, "rm_elk": 8, "turkey": 18, "moose": 6}')
# ---- tests
T = "autotest.gd"
sub(T, 'for key in ["deer", "mule", "whitetail", "elk", "rm_elk", "coyote"]:', 'for key in ["deer", "mule", "whitetail", "elk", "rm_elk", "coyote", "moose", "pronghorn", "bighorn"]:')
sub(T, '	if args.has("goals"):\n', '	if args.has("biggame"):\n		await _biggame(); print("FAILS=%d" % fails); get_tree().quit(); return\n	if args.has("goals"):\n')
sub(T, '## Geese crossing, and ravens over a carcass.\n', '''## Moose, pronghorn and bighorn: where they live, how they look and move, and how they come to a world saved before 0.21.
func _biggame() -> void:
	var w = m.world; var p: Hunter = m.player; var an: AnimalManager = m.animals
	w.weather.frozen = true; w.weather.amount = 0.0; w.weather.target = 0.0; w.cover = 0.3; w.cover_target = 0.3; w._weather_t = 1e9
	var kinds := Reserve.cfg.species.keys().filter(func(k): return k in AnimalManager.SINCE_21)
	print("herds: ", kinds.map(func(k): return "%s %d" % [k, an.count_alive(k)])); _check(kinds.size() > 0 and kinds.all(func(k): return an.count_alive(k) >= an.targets[k]), "the new animals are here")
	for k in kinds:
		var mine := an.deer.filter(func(a): return a.sp.key == k and not a.young); var home := mine.filter(func(a): return an.haunt(a.sp.base, a.home)).size()
		_check(home * 10 >= mine.size() * 6, "%s live where they should (%d of %d)" % [k, home, mine.size()])
	# how they look: male, female and young, side by side and close
	var n := 0
	for k in kinds:
		var spot: Vector3 = w.find_spawn(0, 0, 600.0, true, 9.0); var line := []
		for i in 5:
			var a = an.put(k, i < 3, spot + Vector3(0, 0, 0), 0.0, "stand"); a.queue_free(); an.deer.erase(a)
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
''')
for f, s in files.items(): open(R + f, "w", encoding="utf-8", newline="\n").write(s)
print("ok", list(files))
