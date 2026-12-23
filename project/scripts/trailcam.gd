extends Node3D
class_name TrailCams
## The hunter's trail cameras: strapped to a tree, or on a stake where there is none. Each notes every animal that walks
## past its lens, also while the hunter sleeps. The pictures themselves are taken when he reads the card: the animals are
## put back in front of the lens as they stood, in that hour's light. He stands beside the camera then, so the country
## round it is drawn in full, whichever way he was when the shutter went.

const MOST := 4                  # how many he owns
const REACH := 17.0              # metres the sensor covers
const HALF := 0.4                # radians either side of straight ahead
const FULL := 40                 # pictures on a card
const KEEP := 150                # pictures kept for each reserve, the oldest go first
const WAIT := 20.0               # seconds before it fires again, and before it takes the same animal again
const AGAIN := 75.0

var m                            # the main scene
var world
var cams := []                   # {slot, key, at: [x, z, yaw], stake, pos (the lens), dir, node, log, wait}
var dirty := false
var _t := 0.0
var _last := {}                  # camera and animal -> when it was last taken (seconds)
var _now := 0.0
var _grain: ImageTexture

func setup(main, w) -> void:
	m = main; world = w
	for c in Game.profile.get("cams", {}).get(Reserve.id, []):
		if c is Dictionary and c.get("at") is Array and c.at.size() == 3: _place(str(c.slot), int(c.key), [float(c.at[0]), float(c.at[1]), float(c.at[2])], bool(c.stake), c.get("log", []))

## Into the hunter's profile (written to disk with it).
func store() -> void:
	if not Game.profile.has("cams"): Game.profile.cams = {}
	Game.profile.cams[Reserve.id] = cams.map(func(c): return {"slot": c.slot, "key": c.key, "at": c.at, "stake": c.stake, "log": c.log})

# ------------------------------------------------------------ putting one up
## Where one would go for a hunter at p facing yaw: [[x, z, yaw], stake], or why not.
func spot(p: Vector3, yaw: float):
	var best = null; var bd := 1.3
	for t in world.trees_near(p):
		var fit: Array = World.TRUNK_FIT[t[0]]; var s: float = t[1].basis.get_scale().x
		var c: Vector3 = t[1] * Vector3(fit[0], 0.0, fit[1]); var d: float = Vector2(c.x - p.x, c.z - p.z).length() - fit[2] * s
		if d < bd: bd = d; best = c
	var at: Array; var stake := best == null
	if stake: at = [p.x - sin(yaw) * 0.9, p.z - cos(yaw) * 0.9, yaw]
	else: at = [best.x, best.z, atan2(best.x - p.x, best.z - p.z)]                    # on the side he stands, looking out past him
	if world.height_at(at[0], at[1]) < World.WATER_LEVEL + 0.1: return "Too wet here for a camera."
	if not world.in_bounds(at[0], at[1], 30.0) or ShootingRange.in_lane(at[0], at[1], 1.0): return "A camera can't go here."
	if stake and world.obs.near(at[0], at[1], 0.2): return "No room for the stake here: something solid is in the way."
	for c in cams: if Vector2(c.pos.x - at[0], c.pos.z - at[1]).length() < 4.0: return "There is already a camera here."
	var lens := _lens(at, stake); var f := Vector3(-sin(at[2]), 0, -cos(at[2]))
	if world.obs.ray(lens + f * 0.15, lens + f * 3.0, Obstacles.SIGHT | Obstacles.SHOT) >= 0.0: return "Something is right in front of the lens here. Try another side."
	if world.terrain_blocks_sight(lens, lens + f * 5.0 + Vector3.UP * 0.3): return "The camera would look into the hillside. Turn round."
	var aim := lens + f * 9.0; aim.y = clampf(world.height_at(aim.x, aim.z) + 0.65, lens.y - 3.0, lens.y + 3.0)
	if clear_view({"pos": lens, "dir": (aim - lens).normalized()}) < 0.35: return "From here the camera would see hardly any ground: a bank, a trunk or water is in the way. Try another side."
	return [at, stake]

## How much of the ground in front of the lens an animal could be seen on: 0 to 1.
func clear_view(c: Dictionary) -> float:
	var flat := Vector3(c.dir.x, 0, c.dir.z).normalized(); var n := 0
	for i in 8:
		for j in 5:
			var p: Vector3 = c.pos + flat.rotated(Vector3.UP, (j - 2) * 0.13) * (3.2 + i * 0.9); p.y = world.ground_y(p.x, p.z)
			if p.y > World.WATER_LEVEL - 0.2 and _sees(c, p) and not world.obs.overlaps(p, 0.3): n += 1
	return n / 40.0

func add(at: Array, stake: bool) -> Dictionary:
	var slot := ""
	for s in ["A", "B", "C", "D"]: if slot == "" and not cams.any(func(c): return c.slot == s): slot = s
	Game.profile.cam_n = int(Game.profile.get("cam_n", 0)) + 1
	var c := _place(slot, int(Game.profile.cam_n), at, stake, []); store(); Game.save_profile()
	return c

func take(c: Dictionary) -> void:
	c.node.queue_free(); cams.erase(c); store(); Game.save_profile()

func near(p: Vector3, r := 1.7):
	var best = null; var bd := r
	for c in cams:
		var d: float = Vector2(c.pos.x - p.x, c.pos.z - p.z).length()
		if d < bd: bd = d; best = c
	return best

func _lens(at: Array, stake: bool) -> Vector3:
	var p := Vector3(at[0], world.height_at(at[0], at[1]) + 0.95, at[1])
	return p if stake else p + Vector3(-sin(at[2]), 0, -cos(at[2])) * (_trunk(at)[1] + 0.06)

## The trunk it hangs on, a metre up: [middle, radius].
func _trunk(at: Array) -> Array:
	for t in world.trees_near(Vector3(at[0], 0, at[1])):
		var fit: Array = World.TRUNK_FIT[t[0]]; var c: Vector3 = t[1] * Vector3(fit[0], 0.0, fit[1])
		if Vector2(c.x - at[0], c.z - at[1]).length() > 0.6: continue
		if Stands.TREES.has(t[0]): return m.stands._trunk(Stands.TREES[t[0]], t[1], world.height_at(c.x, c.z) + 0.95)
		return [c, fit[2] * t[1].basis.get_scale().x]
	return [Vector3(at[0], 0, at[1]), 0.0]

func _place(slot: String, key: int, at: Array, stake: bool, log: Array) -> Dictionary:
	var tr := _trunk(at)
	if not stake and tr[1] == 0.0: stake = true                    # another graphics quality grows other trees: put it on a stake
	var lens := _lens(at, stake); var f := Vector3(-sin(at[2]), 0, -cos(at[2]))
	var far := lens + f * 9.0; far.y = clampf(world.height_at(far.x, far.z) + 0.65, lens.y - 3.0, lens.y + 3.0)
	var node := Node3D.new(); add_child(node); node.global_position = lens; node.rotation.y = at[2]
	_build(node, stake, tr, lens)
	for mi in node.find_children("*", "MeshInstance3D", true, false): mi.visibility_range_end = 120.0
	var c := {"slot": slot, "key": key, "at": at, "stake": stake, "pos": lens, "dir": (far - lens).normalized(), "node": node, "log": log, "wait": 0.0}
	cams.append(c); return c

## A camouflaged box with a lens, a grid of infra-red lamps and a sensor. Local -Z looks out.
func _build(r: Node3D, stake: bool, trunk: Array, lens: Vector3) -> void:
	var camo := ViewModels.mat(Color(0.19, 0.18, 0.12), 0.85); var dark := ViewModels.mat(Color(0.03, 0.03, 0.03), 0.4); var glass := ViewModels.mat(Color(0.02, 0.03, 0.06), 0.08, 0.3)
	var st: Stands = m.stands
	st._slab(r, Vector3(0.11, 0.15, 0.065), Vector3(0, 0, 0.0), camo)
	st._slab(r, Vector3(0.095, 0.062, 0.006), Vector3(0, 0.035, -0.034), dark)
	for i in 5: for j in 3: st._slab(r, Vector3(0.009, 0.009, 0.004), Vector3(-0.034 + i * 0.017, 0.02 + j * 0.016, -0.038), glass)
	st._rod(r, Vector3(0, -0.012, -0.03), Vector3(0, -0.012, -0.042), 0.014, glass); st._rod(r, Vector3(0, -0.048, -0.03), Vector3(0, -0.048, -0.038), 0.017, ViewModels.mat(Color(0.5, 0.5, 0.48), 0.6))
	if stake: st._rod(r, Vector3(0, -1.15, 0.045), Vector3(0, 0.1, 0.045), 0.011, ViewModels.mat(Color(0.12, 0.13, 0.1), 0.6, 0.4))
	else:
		var web := ViewModels.mat(Color(0.14, 0.14, 0.09), 0.95); var c: Vector3 = r.global_transform.affine_inverse() * Vector3(trunk[0].x, lens.y, trunk[0].z)
		st._strap(r, 0.03, trunk[1], web, c); st._strap(r, -0.03, trunk[1], web, c)

# ------------------------------------------------------------ watching
func _sees(c: Dictionary, p: Vector3) -> bool:
	var to: Vector3 = p - c.pos; to.y = 0.0; var d := to.length()
	if d < 1.0 or d > REACH: return false
	if (to / d).angle_to(Vector3(c.dir.x, 0, c.dir.z).normalized()) > HALF: return false
	var q := p + Vector3.UP * 0.55
	return world.obs.ray(c.pos + c.dir * 0.1, q, Obstacles.SIGHT | Obstacles.SHOT) < 0.0 and not world.terrain_blocks_sight(c.pos, q)

func update(dt: float) -> void:
	_now += dt; _t -= dt
	if _t > 0.0 or cams.is_empty(): return
	_t = 0.35
	for c in cams:
		if c.log.size() >= FULL or c.wait > _now: continue
		var trip = null; var seen := []
		for a in m.animals.deer:
			if a.dead or a.global_position.distance_squared_to(c.pos) > REACH * REACH or not _sees(c, a.global_position): continue
			seen.append(a)
			if _now - float(_last.get("%d:%d" % [c.key, a.nid], -1e9)) > AGAIN: trip = a
		if trip == null: continue
		c.wait = _now + WAIT
		seen.erase(trip); seen.push_front(trip); seen = seen.slice(0, 4)
		for a in seen: _last["%d:%d" % [c.key, a.nid]] = _now
		_note(c, seen.map(func(a): return _look(a, a.global_position, a.heading, "walk" if a.speed > 0.15 else ("lie" if a.resting else ("look" if a.state == "alert" else "feed")))), world.time_of_day, m.animals.tracks.clock)

## Everything needed to show this animal again.
func _look(a, p: Vector3, h: float, how: String) -> Dictionary:
	return {"k": a.sp.key, "m": a.male, "w": snappedf(a.weight_kg, 0.01), "ps": a.antler_per_side, "av": a.antler_variant, "yr": a.years, "yg": a.young, "pts": a.points,
		"p": AnimalManager._v(p), "h": snappedf(wrapf(h, -PI, PI), 0.01), "do": how}

func _note(c: Dictionary, who: Array, hr: float, clock: float) -> void:
	c.log.append({"hr": snappedf(fposmod(hr, 24.0), 0.001), "at": snappedf(clock, 0.001), "c": snappedf(world.weather.temperature(hr), 0.1), "who": who}); dirty = true

# ------------------------------------------------------------ the hours he sleeps through
## What passed in the `hours` after `hr`, while nothing moved on screen: herds that live near by come through at the times
## they feed, drink and lie up; bucks in the rut roam wide and stop at the scrapes; bears and hunters of the night pass
## now and then. `clock` is the tracks' clock at the start.
func skip(hr: float, hours: float, clock: float) -> void:
	if m.animals.puppets: return                     # (a joined player: the host has the herds)
	var groups := []
	for a in m.animals.deer: if not a.dead and not a.young and a.state != "wounded" and not groups.has(a.group): groups.append(a.group)
	for c in cams:
		var got := []
		for g in groups:
			var lead = g.leader if g.leader != null and not g.leader.dead else null
			if lead == null: for o in g.members: if not o.dead and not o.young: lead = o; break
			if lead == null: continue
			var roams: bool = lead.ruts(); var alone: bool = lead.sp.base == "bear" or AnimalManager.SIMPLE.has(lead.sp.base)
			var far := 700.0 if roams else (600.0 if alone else 270.0); var gap: float = Vector2(lead.home.x - c.pos.x, lead.home.z - c.pos.z).length()
			if gap > far: continue
			var by_scrape: bool = roams and m.signs != null and m.signs.marks.any(func(e): return e.k == "scrape" and e.p.distance_to(c.pos) < REACH)
			for i in ceili(hours):
				var t: float = i + world.rng.randf()
				if t >= hours: continue
				var then := fposmod(hr + t, 24.0); var need := AnimalManager.need_at(then)
				if Reserve.night_only() and then > Reserve.NIGHT_END and then < Reserve.NIGHT_START: continue          # (it is always night there)
				var odds := (0.07 if roams else (0.05 if alone else 0.15)) * (1.0 - gap / far)
				if by_scrape: odds *= 4.0
				elif not alone and not roams: odds *= 1.5 if lead._suits(c.pos + c.dir * 7.0, need) else 0.6
				if need == "rest" and not roams and not alone: odds *= 0.4
				if world.rng.randf() < odds: got.append([t, lead, g])
		got.sort_custom(func(a, b): return a[0] < b[0])
		for e in got.slice(0, 16):
			if c.log.size() >= FULL: break
			var who := _pass_by(c, e[1], e[2], AnimalManager.need_at(fposmod(hr + e[0], 24.0)))
			if who.size(): _note(c, who, hr + e[0], clock + e[0])

## One of them, and perhaps a few of its herd, somewhere in front of the lens.
func _pass_by(c: Dictionary, lead, g: Dictionary, need: String) -> Array:
	var r: RandomNumberGenerator = world.rng; var out := []; var spots := []; var small: float = 0.55 if lead.sp.base in AnimalManager.SMALL else 1.0
	var flat := Vector3(c.dir.x, 0, c.dir.z).normalized(); var side := 1.0 if r.randf() < 0.5 else -1.0; var yaw := atan2(flat.x, flat.z)
	var herd: Array = g.members.filter(func(o): return not o.dead and o != lead and o.state != "wounded"); herd.shuffle()
	for a in [lead] + herd.slice(0, r.randi_range(0, 2)):
		for tries in 25:
			var d := r.randf_range(3.2, 9.5) * small; var p: Vector3 = c.pos + flat.rotated(Vector3.UP, r.randf_range(-0.27, 0.27)) * d; p.y = world.ground_y(p.x, p.z)
			if p.y < World.WATER_LEVEL - 0.2 or not _sees(c, p) or spots.any(func(q): return q.distance_to(p) < 1.9 * small): continue
			var h: float = yaw + side * PI * 0.5 + r.randf_range(-0.75, 0.75)
			if a.body_blocked(p, h, p.y, p.y): continue
			spots.append(p); out.append(_look(a, p, h, "feed" if need == "feed" and r.randf() < 0.45 else ("look" if r.randf() < 0.15 else "walk"))); break
	return out

# ------------------------------------------------------------ reading the card
## Takes the pictures on the card and files them. The screen is covered while it does: other animals are out of sight and the
## sun stands where it stood. `tell` is called with (done, of) as it goes.
func read_card(c: Dictionary, tell: Callable) -> void:
	var log: Array = c.log; c.log = []; dirty = true
	var hour: float = world.time_of_day; var hid := []
	for n in m.animals.deer + m.others() + [c.node]: if n.visible: n.visible = false; hid.append(n)
	var vp := SubViewport.new(); vp.size = Vector2i(1200, 750); vp.msaa_3d = Viewport.MSAA_4X; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var cam := Camera3D.new(); cam.fov = 38.0; cam.near = 0.1; cam.far = 2600.0; cam.cull_mask = Trophy.ALL & ~2 & ~Trophy.CARD_LAYER & ~Trophy.PHOTO_LAYER; vp.add_child(cam)
	add_child(vp); cam.look_at_from_position(c.pos + c.dir * 0.06, c.pos + c.dir * 5.0, Vector3.UP)
	var lamp := SpotLight3D.new(); lamp.spot_range = 26.0; lamp.spot_angle = 34.0; lamp.spot_attenuation = 0.6; lamp.light_specular = 0.2; lamp.visible = false; add_child(lamp); lamp.global_transform = cam.global_transform
	var strip := _strip(vp, c.slot)
	var pics: Array = _pics(); var was := -9.0
	for i in log.size():
		tell.call(i, log.size())
		var e: Dictionary = log[i]; world.time_of_day = float(e.hr); world.update_sun(1.0)
		var night: bool = world.daylight < 0.3
		lamp.visible = night; lamp.light_energy = 3.2; strip.grain.visible = night
		strip.when.text = "%s    %s" % [clock_text(float(e.hr)), Game.temp(float(e.c))]
		var stand := []
		for w in e.who: stand.append(_model(w))
		world.grass.press(AnimalManager._from(e.who[0].p), 0.9, true); world.grass.posing = true
		for k in (12 if absf(float(e.hr) - was) > 0.4 else 5): await RenderingServer.frame_post_draw          # the sky's light follows a few frames behind
		was = float(e.hr)
		if not is_instance_valid(vp): return
		var img := vp.get_texture().get_image()
		for d in stand: d.queue_free()
		if img == null or img.is_empty(): continue
		if night: img.convert(Image.FORMAT_RGB8); img.adjust_bcs(1.25, 1.12, 0.0)
		var what := _what(e.who)
		pics.append({"cam": c.slot, "key": c.key, "place": place_text(c.pos), "hr": e.hr, "at": e.at, "c": e.c, "what": what, "date": Time.get_unix_time_from_system(), "season": Season.id(),
			"kind": AnimalManager.SPECIES[e.who[0].k].name, "photo": Game.save_photo(img, "Trail camera %s %d-%d %s" % [c.slot, c.key, pics.size(), what.replace("  ·  ", ", ")], true)})
	world.grass.posing = false; world.grass.press(null)
	world.time_of_day = hour; world.update_sun(1.0)
	vp.queue_free(); lamp.queue_free()
	for n in hid: if is_instance_valid(n): n.visible = true
	while pics.size() > KEEP:
		var old: Dictionary = pics.pop_front()
		if str(old.photo) != "": DirAccess.remove_absolute(Game.photo_dir().path_join(str(old.photo).get_file()))
	Game.finish_photos(); store(); Game.save_profile()

## The pictures of this reserve, oldest first.
static func _pics() -> Array:
	if not Game.profile.has("cam_pics"): Game.profile.cam_pics = {}
	if not Game.profile.cam_pics.has(Reserve.id): Game.profile.cam_pics[Reserve.id] = []
	return Game.profile.cam_pics[Reserve.id]
## Did a buck with eight points or more walk past since the card was last read?
static func big_bucks(c: Dictionary) -> bool: return c.log.any(func(e): return e.who.any(func(w): return int(w.get("pts", 0)) >= 8 and bool(w.m)))
static func pics_of(key: int) -> Array: return _pics().filter(func(p): return int(p.key) == key)

func _model(w: Dictionary):
	var d := AnimalManager.Deer.new(); d.mgr = m.animals; d.world = world; d.sp = AnimalManager.SPECIES[w.k]; d.puppet = true
	d.group = {"leader": d, "members": [d], "alarm_at": -100.0, "need": "feed"}; add_child(d)
	var p: Vector3 = AnimalManager._from(w.p)
	d.init(bool(w.m), p, float(w.h), {"w": w.w, "ps": w.ps, "av": w.av, "yr": w.yr, "yg": w.yg})
	d.speed = float(d.sp.walk) * 0.8 if w.do == "walk" else 0.0; d.state = "alert" if w.do == "look" else "graze"; d.resting = w.do == "lie"; d.awareness = 0.0
	d.threat = p + Vector3(sin(d.heading), 0, cos(d.heading)) * 20.0
	d.rotation.y = d.heading
	for i in 6: d._settle(0.2, 6.0); d._animate(); d.ap.advance(0.23)
	d.ap.speed_scale = 0.0                                                      # caught in mid-step
	return d

static func _what(who: Array) -> String:
	var out := []; var n := {}
	for w in who:
		var sp: Dictionary = AnimalManager.SPECIES[w.k]
		if int(w.get("pts", 0)) > 0 and bool(w.m): out.append("%s, %d points" % [sp.male, int(w.pts)]); continue
		var s: String = AnimalManager.YOUNG[sp.base].name if bool(w.yg) else (str(sp.male if w.m else sp.female) if sp.base in AnimalManager.HOOFED or sp.base == "turkey" else sp.name)
		n[s] = n.get(s, 0) + 1
	for s in n: out.append(s if n[s] == 1 else "%d %s" % [n[s], {"Calf": "Calves", "Fox": "Foxes"}.get(s, s + "s").to_lower()])
	return "  ·  ".join(out)

static func clock_text(hr: float) -> String:
	var mins := int(fposmod(hr, 24.0) * 60.0); return "%d:%02d %s" % [(mins / 60 + 11) % 12 + 1, mins % 60, "AM" if mins < 720 else "PM"]

func place_text(p: Vector3) -> String:
	var d: Vector3 = p - m.start_pos; var b := fposmod(rad_to_deg(atan2(d.x, -d.z)), 360.0)
	return "%s %s of the lodge" % [Game.dist(Vector2(d.x, d.z).length()), ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"][int(round(b / 45.0)) % 8]]

## The strip along the bottom of each picture, and the grain of a night shot.
func _strip(vp: SubViewport, slot: String) -> Dictionary:
	if _grain == null:
		var img := Image.create_empty(300, 188, false, Image.FORMAT_RGBA8); var r := RandomNumberGenerator.new(); r.seed = 3
		for y in 188: for x in 300: var g := r.randf(); img.set_pixel(x, y, Color(g, g, g, 0.1))
		_grain = ImageTexture.create_from_image(img)
	var size := Vector2(vp.size)
	var gr := TextureRect.new(); gr.texture = _grain; gr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; gr.size = size; gr.visible = false; vp.add_child(gr)
	var bar := ColorRect.new(); bar.color = Color(0.03, 0.03, 0.03); bar.position = Vector2(0, size.y - 46); bar.size = Vector2(size.x, 46); vp.add_child(bar)
	var mk := func(text: String, x: float, w: float, al: HorizontalAlignment) -> Label:
		var l := Label.new(); l.text = text; l.position = Vector2(x, 6); l.size = Vector2(w, 34); l.horizontal_alignment = al; l.add_theme_font_size_override("font_size", 24); bar.add_child(l); return l
	mk.call("CAMERA " + slot, 20, 300, HORIZONTAL_ALIGNMENT_LEFT); mk.call(str(Reserve.cfg.name).to_upper(), size.x - 520, 500, HORIZONTAL_ALIGNMENT_RIGHT)
	return {"when": mk.call("", 300, 600, HORIZONTAL_ALIGNMENT_CENTER), "grain": gr}
