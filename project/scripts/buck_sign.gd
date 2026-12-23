extends Node3D
class_name BuckSign
## What bucks leave behind. Rubs: bark torn off a young tree with the antlers. Scrapes: ground pawed bare beside a tree.
## A few rubs show in early fall; in the rut there are many, and the scrapes are visited again and again, so one is a good
## place for a trail camera or a stand. Read them like tracks: how fresh, and how big the buck was. Saved with the world.

const LOOK_M := 2.4              # how near you must stand to read one
var world
var animals
var tracks
var stands                       # keeps the grass off the scrapes near the hunter
var marks := []                  # {k: "rub" / "scrape", p, yaw, r (the trunk's radius), big, at (the tracks' clock)}
var _nodes := []
var _t := 0.0
var _bare := []

static var _rub_tex: Array = []
static var _scrape_tex: Texture2D

func setup(w, an, tr, st, saved: Dictionary) -> void:
	world = w; animals = an; tracks = tr; stands = st
	_textures()
	if str(saved.get("season", "")) == Season.id() and saved.get("sign") is Array and not saved.sign.is_empty(): put(saved.sign)
	else: renew()

func save() -> Array:
	return marks.map(func(e): return [int(e.k == "scrape"), snappedf(e.p.x, 0.01), snappedf(e.p.y, 0.01), snappedf(e.p.z, 0.01), snappedf(e.yaw, 0.01), snappedf(e.r, 0.001), int(e.big), snappedf(e.at, 0.01)])

## Marks from the save file, or from the host of a multiplayer hunt.
func put(list: Array) -> void:
	_clear()
	for a in list:
		if a is Array and a.size() == 8: _add("scrape" if int(a[0]) == 1 else "rub", Vector3(a[1], a[2], a[3]), float(a[4]), float(a[5]), int(a[6]) == 1, float(a[7]))

func _clear() -> void:
	for n in _nodes: n.queue_free()
	_nodes.clear(); marks.clear()

## Every grown buck marks the country round his home, as the season has it.
func renew() -> void:
	_clear()
	if animals.puppets: return                     # a joined player gets the host's
	var rng := RandomNumberGenerator.new(); rng.seed = hash(Reserve.id) + Season.ORDER.find(Season.id()) * 77 + animals.deer.size()
	for d in animals.deer:
		if d.sp.base != "deer" or not d.male or d.young or d.dead or d.years < 1.5: continue
		var old: bool = d.years >= 4.0
		var rubs: int = {"fall": 1, "rut": 2, "winter": 1}[Season.id()] + int(old and rng.randf() < 0.7)
		var age: Array = {"fall": [15.0, 180.0], "rut": [0.5, 60.0], "winter": [300.0, 900.0]}[Season.id()]
		for i in rubs: _find_rub(d, old, tracks.clock - rng.randf_range(age[0], age[1]), rng)
		if Season.rut() or (Season.winter() and rng.randf() < 0.3):
			for i in 1 + int(old): _find_scrape(d, old, tracks.clock - rng.randf_range(age[0], age[1]) * 0.5, rng)

func _find_rub(d, old: bool, at: float, rng: RandomNumberGenerator) -> void:
	for i in 130:
		var q: Vector3 = d.home + Vector3(rng.randf_range(-130, 130), 0, rng.randf_range(-130, 130))
		if not world.in_bounds(q.x, q.z, 60.0): continue
		var l: Array = world.trees_near(q)
		if l.is_empty(): continue
		var t: Array = l[rng.randi() % l.size()]
		if t[0] != 2 and not (i > 90 and t[0] in [1, 3]): continue     # a live tree with a clean lower trunk; one with low boughs hides it
		var fit: Array = World.TRUNK_FIT[t[0]]; var s: float = t[1].basis.get_scale().x; var r: float = fit[2] * s
		if r < 0.05 or r > (0.27 if old else 0.2): continue
		var c: Vector3 = t[1] * Vector3(fit[0], 0.0, fit[1]); var g: float = world.height_at(c.x, c.z)
		if g < 0.8 or world.slope_at(c.x, c.z) > 0.2 or marks.any(func(e): return e.p.distance_squared_to(c) < 25.0): continue
		_add("rub", Vector3(c.x, g, c.z), rng.randf() * TAU, r, old, at); return

func _find_scrape(d, old: bool, at: float, rng: RandomNumberGenerator) -> void:
	for i in 60:
		var q: Vector3 = d.home + Vector3(rng.randf_range(-150, 150), 0, rng.randf_range(-150, 150))
		if not world.in_bounds(q.x, q.z, 90.0) or world.density_at(q.x, q.z) > 0.55: continue
		var l: Array = world.trees_near(q)
		if l.is_empty(): continue
		var t: Array = l[rng.randi() % l.size()]; var fit: Array = World.TRUNK_FIT[t[0]]
		var c: Vector3 = t[1] * Vector3(fit[0], 0.0, fit[1]); var a := rng.randf() * TAU
		var p: Vector3 = c + Vector3(sin(a), 0, cos(a)) * (fit[2] * t[1].basis.get_scale().x + 1.5); p.y = world.height_at(p.x, p.z)
		if p.y < 1.0 or world.slope_at(p.x, p.z) > 0.08 or world.obs.near(p.x, p.z, 0.75) or marks.any(func(e): return e.k == "scrape" and e.p.distance_squared_to(p) < 1600.0): continue
		_add("scrape", p, rng.randf() * TAU, 0.0, old, at); return

func _add(kind: String, p: Vector3, yaw: float, r: float, big: bool, at: float) -> void:
	var e := {"k": kind, "p": p, "yaw": yaw, "r": r, "big": big, "at": at}
	marks.append(e)
	if world.compat:                               # (OpenGL draws no decals)
		var k := 1.12 if big else 0.9
		var mi := GroundMark.bark(p, Vector3(sin(yaw), 0, cos(yaw)), r, 0.72 if big else 0.5, 0.78 if big else 0.62, _rub_tex[marks.size() % _rub_tex.size()]) if kind == "rub" else GroundMark.patch(world, p, Vector2(1.15, 1.5) * k, yaw, _scrape_tex)
		add_child(mi); _nodes.append(mi); _tint(marks.size() - 1); return
	var dec := Decal.new(); dec.cull_mask = 1; dec.distance_fade_enabled = true; dec.distance_fade_begin = 70.0; dec.distance_fade_length = 25.0
	add_child(dec); _nodes.append(dec)
	if kind == "rub":
		var out := Vector3(sin(yaw), 0, cos(yaw)); var tall := (0.72 if big else 0.5); var mid := 0.78 if big else 0.62
		dec.texture_albedo = _rub_tex[marks.size() % _rub_tex.size()]
		dec.size = Vector3(r * 1.75, r * 1.5, tall)
		dec.global_transform = Transform3D(Basis(out.cross(Vector3.DOWN), out, Vector3.DOWN), p + out * r * 0.95 + Vector3.UP * mid)       # thrown at the bark from outside
		dec.upper_fade = 0.02; dec.lower_fade = 0.02; dec.normal_fade = 0.25
	else:
		var n: Vector3 = world.normal_at(p.x, p.z); var f := Vector3(sin(yaw), 0, cos(yaw)); f = (f - n * f.dot(n)).normalized()
		dec.texture_albedo = _scrape_tex; dec.size = Vector3(1.15, 0.7, 1.5) * (1.12 if big else 0.9)
		dec.global_transform = Transform3D(Basis(n.cross(f), n, f), p); dec.upper_fade = 0.2; dec.lower_fade = 0.2
	_tint(marks.size() - 1)

## Fresh wood and earth are bright; they weather to grey.
func _tint(i: int) -> void:
	var age: float = tracks.clock - marks[i].at; var k := clampf(age / 400.0, 0.0, 1.0)
	var c := Color.WHITE.lerp(Color(0.62, 0.6, 0.58), k)
	if _nodes[i] is Decal: _nodes[i].modulate = c; _nodes[i].albedo_mix = lerpf(1.0, 0.8, k)
	else: _nodes[i].material_override.set_shader_parameter("tint", Color(c.r, c.g, c.b, lerpf(1.0, 0.8, k)))

func freshen(i: int) -> void:
	if i < marks.size(): marks[i].at = tracks.clock; _tint(i)

## A scrape for a buck to look in on: any within his reach, in the rut.
func scrape_for(p: Vector3) -> int:
	var near := []
	for i in marks.size():
		if marks[i].k == "scrape" and marks[i].p.distance_to(p) < 480.0 and marks[i].p.distance_to(p) > 12.0: near.append(i)
	return near.pick_random() if near.size() else -1

func nearest(p: Vector3, r := LOOK_M) -> int:
	var best := -1; var bd := r
	for i in marks.size():
		var d: float = Vector2(marks[i].p.x - p.x, marks[i].p.z - p.z).length() - marks[i].r
		if d < bd: bd = d; best = i
	return best

## The scrapes near the hunter have no grass on them.
func update(dt: float, p: Vector3) -> void:
	_t -= dt
	if _t > 0.0: return
	_t = 0.8
	var near := []
	for e in marks: if e.k == "scrape" and e.p.distance_squared_to(p) < 6400.0: near.append(e.p)
	near.sort_custom(func(a, b): return a.distance_squared_to(p) < b.distance_squared_to(p)); near = near.slice(0, 5)
	if near != _bare: _bare = near; stands.bare = near; stands._clear_grass()

static func age_text(h: float) -> String:
	if h < 1.5: return "made within the last hour"
	if h < 24.0: return "about %d hours old" % roundi(h)
	if h < 200.0: return "%d day%s old" % [roundi(h / 24.0), "" if roundi(h / 24.0) == 1 else "s"]
	return "weeks old, weathered grey"

## Reads mark i, the way tracks are read, and notes it in the Scout's list.
func read(i: int, tod: float) -> String:
	var e: Dictionary = marks[i]; var h: float = tracks.clock - e.at
	var who := "A big, mature buck" if e.big else "A young buck"
	var text := ""
	if e.k == "rub":
		var inch := roundi(e.r * 2.0 * 39.37); var thick := ("%d inch%s through" % [inch, "" if inch == 1 else "es"]) if Game.yards() else "%d cm through" % roundi(e.r * 200.0)
		text = "Buck rub on a tree %s\n%s did this with his antlers  ·  %s" % [thick, who, age_text(h)]
		if h < 30.0: text += "\nThe wood is still wet: he is living close by."
	else:
		text = "Scrape: ground pawed bare\n%s  ·  %s" % [who, "last worked " + age_text(h).replace("made ", "").replace("old", "ago") if h < 200.0 else age_text(h)]
		if Season.rut(): text += "\nBucks check these in the rut. A good place for a trail camera or a stand."
	tracks.read_log.append({"x": e.p.x, "z": e.p.z, "line": "[%02d:%02d]  %s" % [int(tod) % 24, int(fmod(tod, 1.0) * 60.0), text.split("\nThe wood")[0].split("\nBucks check")[0].replace("\n", " · ")]})
	if tracks.read_log.size() > 60: tracks.read_log.pop_front()
	return text

# ------------------------------------------------------------ the pictures
func _textures() -> void:
	if _scrape_tex != null: return
	var r := RandomNumberGenerator.new(); r.seed = 31
	for k in 3:
		var n := FastNoiseLite.new(); n.seed = 40 + k; n.frequency = 0.03
		var W := 96; var H := 192; var img := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
		var tone := PackedFloat32Array(); var reach := []
		for x in W: tone.append(r.randf()); reach.append([r.randf_range(0.02, 0.2), r.randf_range(0.02, 0.2)])       # each tine leaves its own groove
		for y in H:
			for x in W:
				var u := (x + 0.5) / W; var v := (y + 0.5) / H
				var g: Array = reach[int(x / 5) * 5 % W]
				var edge := minf(u, 1.0 - u) * 2.0 + n.get_noise_2d(x * 1.5, y * 0.5) * 0.35
				var a := smoothstep(0.12, 0.24, edge) * smoothstep(g[0], g[0] + 0.05, v) * smoothstep(g[1], g[1] + 0.05, 1.0 - v)
				var fine := (tone[x] * 0.6 + tone[int(x / 3) * 3] * 0.4) + n.get_noise_2d(x * 6.0, y * 0.35) * 0.5
				var c := Color(0.62, 0.42, 0.23).lerp(Color(0.86, 0.68, 0.44), clampf(fine, 0.0, 1.0))
				if tone[int(x / 7) * 7] > 0.8 and n.get_noise_2d(x * 4.0, y * 1.2 + 90.0) > -0.1: c = c.lerp(Color(0.3, 0.17, 0.09), 0.65)      # strips of bark left hanging
				img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
		img.generate_mipmaps(); _rub_tex.append(ImageTexture.create_from_image(img))
	var m := FastNoiseLite.new(); m.seed = 9; m.frequency = 0.035
	var S := 160; var im := Image.create_empty(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var p := Vector2(x + 0.5, y + 0.5) / S * 2.0 - Vector2.ONE
			var d := Vector2(p.x * 1.1, p.y).length() + m.get_noise_2d(x, y) * 0.28
			var a := 1.0 - smoothstep(0.62, 0.86, d)
			var claw := absf(sin(p.x * 21.0 + m.get_noise_2d(x * 0.6, y * 0.3) * 5.0))                                  # drawn back by the hooves
			var c := Color(0.13, 0.085, 0.05).lerp(Color(0.27, 0.185, 0.115), clampf(claw * 0.55 + m.get_noise_2d(x * 3.0, y * 3.0) * 0.6, 0.0, 1.0))
			if p.y > 0.55: c = c.lerp(Color(0.32, 0.23, 0.15), 0.5)                                                     # thrown out behind
			im.set_pixel(x, y, Color(c.r, c.g, c.b, a * 0.96))
	im.generate_mipmaps(); _scrape_tex = ImageTexture.create_from_image(im)
