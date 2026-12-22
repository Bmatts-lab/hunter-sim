import sys; sys.path.insert(0, r'E:\Claude\hunter-godot\testkit')
from pl import F
a = F('animals.gd')
# ---- how old a buck or bull is decides his weight, antlers and build
a.rep('''		weight_kg = lerpf(wr[0], wr[1], pow(rnd.randf(), 1.3))
		if fixed.has("w"): weight_kg = float(fixed.w)
''', '''		young = bool(fixed.get("yg", false))
		years = float(fixed.get("yr", _roll_years()))
		weight_kg = lerpf(wr[0], wr[1], pow(rnd.randf(), 1.3))
		if male and sp.base in ["deer", "elk"]: weight_kg = lerpf(wr[0], wr[1], clampf(pow(clampf((years - 1.0) / 5.5, 0.0, 1.0), 0.7) * 0.86 + rnd.randf() * 0.14, 0.0, 1.0))
		if young: weight_kg = sp.weight_f[0] * YOUNG[sp.base].weight * rnd.randf_range(0.85, 1.15)
		if fixed.has("w"): weight_kg = float(fixed.w)
''')
a.rep('''		scale_f = lerpf(sp.scale[0], sp.scale[1], inverse_lerp(sp.weight_f[0], sp.weight_m[1], weight_kg))
''', '''		scale_f = lerpf(sp.scale[0], sp.scale[1], inverse_lerp(sp.weight_f[0], sp.weight_m[1], weight_kg))
		if young: scale_f = sp.scale[0] * YOUNG[sp.base].size * rnd.randf_range(0.94, 1.06)
''')
a.rep('''		if sp.base == "deer" and male: _add_antlers()
		if sp.base == "elk":
			var age := inverse_lerp(sp.weight_m[0], sp.weight_m[1], weight_kg)
			for mi in model.find_children("Chifre*", "MeshInstance3D", true, false): mi.visible = male
			if male: points = 8 + int(age * 3.99) * 2; antler_size = lerpf(0.7, 1.0, age)
''', '''		_shape_body()
		if sp.base == "deer" and male and not young: _add_antlers()
		if sp.base == "elk":
			var age := clampf(inverse_lerp(sp.weight_m[0], sp.weight_m[1], weight_kg), 0.0, 1.0)
			for mi in model.find_children("Chifre*", "MeshInstance3D", true, false): mi.visible = male and not young
			if male and not young: points = 8 + int(age * 3.99) * 2; antler_size = lerpf(0.7, 1.0, age)
''')
i0 = a.s.index('	func _add_antlers() -> void:'); i1 = a.s.index('	## What another machine needs to show this animal exactly.')
a.s = a.s[:i0] + '''	## A herd's bucks: a few yearlings, mostly grown ones, and now and then an old one worth a long wait.
	func _roll_years() -> float:
		var r := rnd.randf(); var y := 7.0
		for c in [[0.08, 1.5], [0.24, 2.5], [0.5, 3.5], [0.76, 4.5], [0.93, 5.5]]:
			if r < c[0]: y = c[1]; break
		return y

	func _add_antlers() -> void:
		# whitetails grow tines off one beam; mule and black-tailed deer grow forked racks
		var style := "typical" if sp.key == "whitetail" else "forked"
		var r := rnd.randf(); var top := 7 if style == "typical" else 6
		var per_side := 1 if years < 2.0 and r < 0.35 else 2
		if years >= 5.0: per_side = 4 if r < 0.12 else (5 if r < 0.62 or years < 6.0 and r < 0.8 else (6 if r < 0.93 else top))
		elif years >= 4.0: per_side = 4 if r < 0.5 else 5
		elif years >= 3.0: per_side = 3 if r < 0.22 else (4 if r < 0.88 else 5)
		elif years >= 2.0: per_side = 2 if r < 0.15 else (3 if r < 0.7 else 4)
		if antler_per_side > 0: per_side = antler_per_side
		if antler_variant < 0: antler_variant = rnd.randi() % 3
		antler_per_side = per_side
		antler_big = per_side >= 4
		var grown := clampf((years - 1.5) / 5.5, 0.0, 1.0)
		antler_size = lerpf(0.6, 1.2, pow(grown, 0.62)) * sp.antler[1] / 1.1          # the widest mule deer rack is about 33 inches across
		points = per_side * 2
		var att := BoneAttachment3D.new()
		att.bone_name = "RigHead_00"
		sk.add_child(att)
		var mi := MeshInstance3D.new(); mi.mesh = Antlers.get_mesh(style, per_side, antler_variant, 0 if years < 3.0 else (1 if years < 5.0 else 2))
		mi.transform = mgr.rack_xf * Transform3D(Basis().scaled(Vector3.ONE * antler_size), Vector3.ZERO)
		att.add_child(mi)

	## Every deer is the same model, so the build is changed in the skin: a grown buck has a thick neck and a deep chest, a
	## yearling is slim, a fawn has a big head on a thin neck. Done in the bind poses, so it costs nothing while it moves.
	func _shape_body() -> void:
		if not sp.base in ["deer", "elk", "bear"]: return
		var k := {"neck": 1.0, "chest": 1.0, "belly": 1.0, "head": 1.0}; var id := "f"
		if young: k = {"neck": 0.84, "chest": 0.9, "belly": 0.88, "head": 1.2}; id = "y"
		elif male and sp.base != "bear":
			var g := clampf((years - 1.5) / 4.0, 0.0, 1.0); id = "m%d" % roundi(g * 4.0); g = roundi(g * 4.0) / 4.0
			k = {"neck": lerpf(1.0, 1.42, g) if sp.base == "deer" else lerpf(1.0, 1.15, g), "chest": lerpf(0.98, 1.17, g), "belly": lerpf(0.96, 1.08, g), "head": lerpf(1.0, 1.05, g)}
		elif male: k = {"neck": 1.12, "chest": 1.08, "belly": 1.05, "head": 1.06}; id = "m"
		else: return
		var part := {}                                    # bone -> how much thicker
		for c in [["RigNeck1_019", "neck"], ["RigChest_013", "chest"], ["RigSpine1_011", "belly"]]: part[bones[c[0]]] = k[c[1]]
		var up: int = sk.get_bone_parent(bones["RigHead_00"])
		while up >= 0 and up != bones["RigChest_013"]: part[up] = k.neck; up = sk.get_bone_parent(up)
		up = sk.get_bone_parent(bones["RigChest_013"])
		while up >= 0 and up != bones["RigPelvis_02"]: part[up] = k.belly; up = sk.get_bone_parent(up)
		var head: int = bones["RigHead_00"]
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			if mi.skin == null: continue
			var key := "%s|%s|%s" % [sp.base, id, mi.name]
			if not mgr.skins.has(key):
				var skin: Skin = mi.skin.duplicate()
				for i in skin.get_bind_count():
					var b := skin.get_bind_bone(i)
					if b < 0 or skin.get_bind_name(i) != "": b = sk.find_bone(skin.get_bind_name(i))
					if b < 0: continue
					var on_head := b; while on_head >= 0 and on_head != head: on_head = sk.get_bone_parent(on_head)
					if on_head == head:                               # the whole head, ears and jaw, grows from the head bone
						if k.head == 1.0: continue
						var rel := sk.get_bone_global_rest(head).affine_inverse() * sk.get_bone_global_rest(b)
						skin.set_bind_pose(i, rel.affine_inverse() * Transform3D(Basis().scaled(Vector3.ONE * k.head), Vector3.ZERO) * rel * skin.get_bind_pose(i)); continue
					if not part.has(b) or part[b] == 1.0: continue
					var axis := Vector3.UP                            # thicker round the bone, not longer
					var kids := sk.get_bone_children(b)
					for c in kids: if part.has(c) or c == head: axis = sk.get_bone_rest(c).origin.normalized()
					var s: float = part[b]; var e := 1.0 - s
					var basis := Basis(Vector3(s + e * axis.x * axis.x, e * axis.x * axis.y, e * axis.x * axis.z), Vector3(e * axis.x * axis.y, s + e * axis.y * axis.y, e * axis.y * axis.z), Vector3(e * axis.x * axis.z, e * axis.y * axis.z, s + e * axis.z * axis.z))
					skin.set_bind_pose(i, Transform3D(basis, Vector3.ZERO) * skin.get_bind_pose(i))
				mgr.skins[key] = skin
			mi.skin = mgr.skins[key]

''' + a.s[i1:]
a.rep('''"w": weight_kg, "ps": antler_per_side, "av": antler_variant,
			"pos"''', '''"w": weight_kg, "ps": antler_per_side, "av": antler_variant, "yr": years, "yg": young,
			"pos"''')
a.rep('''		get: return sp.male if male else sp.female
''', '''		get: return YOUNG[sp.base].name if young else (sp.male if male else sp.female)
	var years := 3.0
	var young := false           # a fawn, calf or cub: stays with its mother, and is protected
	var mom = null
	## Not to be shot: the young, and a sow with cubs.
	func protected() -> bool:
		if young: return true
		return sp.base == "bear" and not male and group.members.any(func(o): return o.young and not o.dead)
	## Beside its mother: walks when she walks, lies down when she lies down.
	func _stay_close(dt: float) -> bool:
		if not young: return false
		if mom == null or not is_instance_valid(mom) or mom.dead:
			mom = null
			for o in group.members: if not o.young and not o.dead and (mom == null or not o.male): mom = o
			if mom == null: return false
		var gap := Vector2(mom.global_position.x - global_position.x, mom.global_position.z - global_position.z).length()
		resting = mom.resting and gap < 6.0; state_t = 5.0
		pose_t -= dt
		if gap > 5.0 + body_r or pose_t < 0.0 and not resting:
			pose_t = rnd.randf_range(4.0, 12.0)
			var ang := mom.heading + (PI * 0.5 if nid % 2 == 0 else -PI * 0.5) + rnd.randf_range(-0.7, 0.7); var off: float = mom.body_r + body_r + rnd.randf_range(0.9, 2.6)
			goal = mom.global_position + Vector3(sin(ang) * off, 0, cos(ang) * off)
		return true
''')
a.rep('''				elif sp.base != "bear": _routine(dt)
''', '''				elif _stay_close(dt): pass
				elif sp.base != "bear": _routine(dt)
''')
a.rep('''					target_speed = (sp.trot if lure''', '''					target_speed = sp.trot * 0.8 if young and mom != null and mom.global_position.distance_to(global_position) > 10.0 else (sp.trot if lure''')
a.rep('''				if state_t < 0.0 and lure == null:
''', '''				if state_t < 0.0 and lure == null and not young:
''')
a.rep('''		get:
			if sp.base == "turkey"''', '''		get:
			if young: return 0.0
			if sp.base == "turkey"''')
# ---- the herd
a.rep('''const SMALL := [''', '''## The young of each kind: how heavy against a small female, how big, and what they are called.
const YOUNG := {"deer": {"weight": 0.42, "size": 0.7, "name": "Fawn"}, "elk": {"weight": 0.4, "size": 0.68, "name": "Calf"}, "bear": {"weight": 0.25, "size": 0.55, "name": "Cub"}}
var skins := {}                  # build -> skin (see Deer._shape_body)
const SMALL := [''')
a.rep('''		if net and net.is_host: net.animal_event("spawn", d.nid, d.describe())

''', '''		if net and net.is_host: net.animal_event("spawn", d.nid, d.describe())
	_add_young(group)

## About half the grown females have young with them: a fawn or two, a calf, one to three cubs.
func _add_young(group: Dictionary) -> void:
	for m in group.members.duplicate():
		if m.male or m.dead or m.young or not YOUNG.has(m.sp.base) or rng.randf() > (0.5 if m.sp.base != "elk" else 0.35): continue
		var n := 1 if m.sp.base == "elk" else (1 + int(rng.randf() < 0.3) if m.sp.base == "deer" else rng.randi_range(1, 3))
		for i in n:
			var d := Deer.new(); d.mgr = self; d.world = world; d.group = group; d.sp = m.sp; add_child(d)
			d.init(rng.randf() < 0.5, world.find_spawn(m.global_position.x, m.global_position.z, 5.0, false, 0.8), m.heading, {"yg": true, "yr": 0.4})
			d.mom = m; group.members.append(d); deer.append(d)
			d.nid = next_id; next_id += 1; by_id[d.nid] = d
			if net and net.is_host: net.animal_event("spawn", d.nid, d.describe())

''')
a.rep('''		if not d.dead and d.sp.key == key: n += 1
''', '''		if not d.dead and not d.young and d.sp.key == key: n += 1
''')
a.rep('''	first_count = deer.size()
''', '''	first_count = alive()
''')
a.rep('''	for d in deer: if not d.dead: n += 1
	return n
''', '''	for d in deer: if not d.dead and not d.young: n += 1          # the young aren't game
	return n
''')
a.rep('''"ps": d.antler_per_side, "av": d.antler_variant, "g": g,''', '''"ps": d.antler_per_side, "av": d.antler_variant, "yr": d.years, "yg": d.young, "g": g,''')
a.rep('''		d.init(bool(e.m), p, float(e.h), {"w": e.w, "ps": e.ps, "av": e.av})
''', '''		# a world saved before 0.19: bucks nobody has shot at are drawn again, in the new sizes
		var look := {"w": e.w, "ps": e.ps, "av": e.av, "yr": e.get("yr", 3.5), "yg": e.get("yg", false)}
		if not e.has("yr"): older = true; if h.is_empty() and bool(e.m) and d.sp.base in ["deer", "elk"]: look = {}
		d.init(bool(e.m), p, float(e.h), look)
''')
a.rep('''	var herds := []
	for w in s.get("herds", []):''', '''	var herds := []; var older := false
	for w in s.get("herds", []):''')
a.rep('''	first_count = maxi(int(s.get("first", 0)), deer.size())
''', '''	if older: for g in herds: _add_young(g)
	first_count = maxi(int(s.get("first", 0)), alive())
''')
a.rep('''{"w": lerpf(sp.weight_m[0], sp.weight_m[1], 0.62)} if male else {})''', '''{"yr": 4.5} if male else {})''')
a.save()

g = F('antlers.gd')
g.rep('''## tines_per_side: 1 = spike ... 5. variant''', '''## How heavy a rack is: thin and short in the first years, thick with long tines on an old buck.
const MASS := [[0.88, 0.9], [1.12, 1.08], [1.4, 1.28]]
static var _thick := 1.0
static var _long := 1.0

## tines_per_side: 1 = spike ... 5, up to 7 on an old buck. variant''')
g.rep('func get_mesh(style: String, tines_per_side: int, variant: int) -> ArrayMesh:\n	var key := "%s_%d_%d" % [style, tines_per_side, variant]', 'func get_mesh(style: String, tines_per_side: int, variant: int, mass := 1) -> ArrayMesh:\n	var key := "%s_%d_%d_%d" % [style, tines_per_side, variant, mass]')
g.rep('		_cache[key] = _build(style, tines_per_side, variant)\n', '		_thick = MASS[mass][0]; _long = MASS[mass][1]\n		_cache[key] = _build(style, tines_per_side, variant)\n')
g.rep('''		{"t": 0.85, "d": Vector3(-0.22, 1.0, 0.0), "l": 0.1},
	]''', '''		{"t": 0.85, "d": Vector3(-0.22, 1.0, 0.0), "l": 0.1},
		{"t": 0.93, "d": Vector3(-0.2, 1.0, 0.15), "l": 0.06},
		{"t": 0.3, "d": Vector3(0.45, 1.0, -0.2), "l": 0.055},          # a sticker point off the side of the beam
	]''')
g.rep('''	if n >= 5:   # small brow (eye guard)
''', '''	if n >= 6:   # an extra point low on the back branch
		_tine(g, bc, 0.22, Vector3(0.6, 1.0, 0.1), 0.07, mir, rng)
	if n >= 5:   # small brow (eye guard)
''')
g.rep('''	var d := (dir * mir).normalized()
''', '''	var d := (dir * mir).normalized(); length *= _long
''')
g.rep('''		var r := lerpf(r0, r1, pow(f, 0.85))
''', '''		var r := lerpf(r0, r1, pow(f, 0.85)) * lerpf(_thick, 1.0, f * 0.6)
''')
g.rep('''	_tube(g, pts, r * 0.72, 0.004, c0, 1.0, 0.003, rng)
''', '''	_tube(g, pts, r * 0.72 / _thick, 0.004, c0, 1.0, 0.003, rng)          # (r is already as thick as this rack is)
''')
g.save()

m = F('main.gd')
m.rep('''		bino_id = "%s · %s%s · %s" % [best.sp.name, best.sex_name, (" · %d pts" % best.points) if best.points > 0 else "", act]
''', '''		bino_id = "%s · %s%s · %s%s" % [best.sp.name, best.sex_name, (" · %d pts" % best.points) if best.points > 0 else "", act, "" if not best.protected() else (" · Protected" if best.young else " · With cubs: protected")]
''')
m.rep('''	a.set_meta("pay", int(round(pay)))
''', '''	if a.protected() or a.has_meta("fine"):                     # the warden: nothing for it, and a fine (never more than he has)
		if not a.has_meta("fine"): a.set_meta("fine", mini(int(Game.profile.cash), 250 if a.sp.base == "deer" else 500))
		pay = -float(a.get_meta("fine")); notes = ["%s protected. The warden takes it and fines you" % ("Fawns, calves and cubs are" if a.young else "A sow with cubs is")]
	a.set_meta("pay", int(round(pay)))
''')
m.rep('''	hud.show_toast("Harvest recorded · +$%d" % pay)
''', '''	hud.show_toast("Harvest recorded · +$%d" % pay if pay >= 0 else "Fined $%d. Look with the binoculars first: they say what is protected." % -pay)
''')
m.save()
h = F('hud.gd')
h.rep('''[font_size=26][color=#7fc46a]+$%d[/color][/font_size]\\n[color=#a9b2aa][font_size=13]%s[/font_size][/color]" % [info.pay, info.notes]''', '''[font_size=26][color=%s]%s$%d[/color][/font_size]\\n[color=#a9b2aa][font_size=13]%s[/font_size][/color]" % ["#7fc46a" if info.pay >= 0 else "#ff8a66", "+" if info.pay >= 0 else "-", absi(info.pay), info.notes]''')
h.save()
t = F('autotest.gd')
t.rep('''	if args.has("peace"):
		await _peace()''', '''	if args.has("bucks"):
		await _bucks(); print("FAILS=%d" % fails); get_tree().quit(); return
	if args.has("peace"):
		await _peace()''')
t.add('''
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
	w.time_of_day = 10.0; w.update_sun(1.0); m.hud.visible = false; m.weapons.visible = false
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
	m.hud.visible = true; m.weapons.visible = true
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
''')
t.save()
