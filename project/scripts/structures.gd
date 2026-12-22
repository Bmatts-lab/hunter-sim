extends Node3D
class_name Structures
## The built places of a reserve: the log lodge, outpost camps and hunting towers.
## Everything is assembled from shaped parts with scanned PBR surfaces (bark, planks, shingles, stone),
## plus a few Poly Haven props. `points` lists what the hunter can interact with.

const MODELS := "res://assets/polyhaven/models/"
var world
var points := []            # [{kind: "lodge"|"camp"|"tower", name, pos, ...}]
var fires := []             # world positions of burning fires (for sound)
var spawn_pos := Vector3.ZERO
var spawn_yaw := 0.0
var range_: ShootingRange     # the lodge's shooting range
var _mats := {}
var _glow: Array[StandardMaterial3D] = []
var _lamps: Array[OmniLight3D] = []
var _fire_lights: Array[OmniLight3D] = []
var _t := 0.0

func build(w) -> void:
	world = w
	var lp := Reserve.lodge_pos()
	_lodge(Vector3(lp.x, world.height_at(lp.x, lp.y), lp.y))
	for c in Reserve.camps(): _camp(c[0], Vector3(c[1], world.height_at(c[1], c[2]), c[2]))
	range_ = ShootingRange.new(); add_child(range_); range_.build(self)

## Towers go up after the forest is planted, so each one finds a gap in the trees.
func build_towers() -> void:
	var n := 1
	for t in Reserve.towers():
		var p: Vector3 = _tower_site(t)
		_tower("Tower %d" % n, p); n += 1
	for mi in find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 700.0

# ------------------------------------------------------------ ranch country (Coyote Creek)
var _blades: Array[Node3D] = []

## A windmill and stock tank, a hay yard, a barn, and barbed-wire fence lines over the prairie.
func build_ranch() -> void:
	var l: Dictionary = Reserve.lakes()[0]
	var wc := Reserve.lake_center(l)
	_windmill(_dry_near(wc + Vector2(-l.rx - 22.0, 8.0)))
	var lp := Reserve.lodge_pos()
	_barn(_dry_near(lp + Vector2(120.0, -95.0)), 0.5)
	_hay(_dry_near(lp + Vector2(150.0, -40.0)))
	_hay(_dry_near(Vector2(-330.0, 120.0)))
	for f in [[Vector2(-700, 240), Vector2(-120, 300)], [Vector2(250, -60), Vector2(820, -20)], [Vector2(250, -60), Vector2(230, -420)],
			[Vector2(-620, -260), Vector2(-160, -330)], [Vector2(330, 420), Vector2(380, 820)], [Vector2(-160, -330), Vector2(-190, -700)]]: _fence(f[0], f[1])
	for mi in find_children("*", "MeshInstance3D", true, false):
		if mi.visibility_range_end == 0.0: mi.visibility_range_end = 700.0

func _dry_near(c: Vector2) -> Vector3:
	for ring in range(0, 30):
		for k in 12:
			var q := c + Vector2.from_angle(k * TAU / 12.0) * ring * 5.0
			if world.in_bounds(q.x, q.y, 60.0) and world.height_at(q.x, q.y) > 1.6 and world.slope_at(q.x, q.y) < 0.02 and not world.tree_near(q.x, q.y, 7.0) and world.trail_at(q.x, q.y) < 0.1:
				return Vector3(q.x, world.height_at(q.x, q.y), q.y)
	return Vector3(c.x, world.height_at(c.x, c.y), c.y)

func _windmill(pos: Vector3) -> void:
	var r := _root(pos, 0.4)
	var steel := _flat(Color(0.42, 0.42, 0.4), 0.55, 0.7); var rust := _flat(Color(0.36, 0.22, 0.14), 0.8, 0.3)
	var H := 10.0
	for i in 4:
		var q := Basis(Vector3.UP, i * PI / 2.0 + PI / 4.0)
		_log(r, q * Vector3(1.7, -0.4, 0), q * Vector3(0.18, H, 0), 0.05, steel, 6)
		_scap(r, q * Vector3(1.7, -0.4, 0), q * Vector3(0.18, H, 0), 0.06, Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD, "windmill")
		var q2 := Basis(Vector3.UP, (i + 1) * PI / 2.0 + PI / 4.0)
		for lv in 4:
			var t0 := lv / 4.0; var t1 := (lv + 1) / 4.0
			_log(r, (q * Vector3(1.7, -0.4, 0)).lerp(q * Vector3(0.18, H, 0), t1), (q2 * Vector3(1.7, -0.4, 0)).lerp(q2 * Vector3(0.18, H, 0), t1), 0.02, steel, 4)
			_log(r, (q * Vector3(1.7, -0.4, 0)).lerp(q * Vector3(0.18, H, 0), t0), (q2 * Vector3(1.7, -0.4, 0)).lerp(q2 * Vector3(0.18, H, 0), t1), 0.012, steel, 4)
	var head := Node3D.new(); head.position = Vector3(0, H + 0.2, 0); r.add_child(head)
	_box(head, Vector3(0.35, 0.35, 0.7), Vector3.ZERO, rust)
	_log(head, Vector3(0, 0, -0.3), Vector3(0, 0, -2.2), 0.03, steel, 5); _box(head, Vector3(0.02, 0.9, 1.3), Vector3(0, 0.1, -2.6), rust)       # the tail vane
	var wheel := Node3D.new(); wheel.position = Vector3(0, 0, 0.55); head.add_child(wheel); _blades.append(wheel)
	for i in 16:
		var q := Basis(Vector3.BACK, i * TAU / 16.0)
		var b := _box(wheel, Vector3(0.3, 1.0, 0.02), q * Vector3(0, 1.0, 0), steel); b.basis = q * Basis(Vector3.UP, 0.5)
		b.position = q * Vector3(0, 1.0, 0)
	for rad in [0.55, 1.4]:
		for i in 16: _log(wheel, Basis(Vector3.BACK, i * TAU / 16.0) * Vector3(0, rad, 0), Basis(Vector3.BACK, (i + 1) * TAU / 16.0) * Vector3(0, rad, 0), 0.014, steel, 4)
	_log(r, Vector3(0, -0.3, 0), Vector3(0, H, 0), 0.04, steel, 5)                                           # pump rod
	# the stock tank it fills
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 1.9; cm.bottom_radius = 1.9; cm.height = 1.1; cm.radial_segments = 28; cm.cap_top = false
	var tm := _flat(Color(0.5, 0.5, 0.48), 0.5, 0.6); tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.mesh = cm; mi.material_override = tm; mi.position = Vector3(4.6, 0.35, 0.6); r.add_child(mi)
	var wm := MeshInstance3D.new(); var wc := CylinderMesh.new(); wc.top_radius = 1.88; wc.bottom_radius = 1.88; wc.height = 0.02; wm.mesh = wc
	wm.material_override = _flat(Color(0.05, 0.07, 0.07), 0.05, 0.0); wm.position = Vector3(4.6, 0.74, 0.6); r.add_child(wm)
	_log(r, Vector3(0, 0.95, 0), Vector3(3.0, 0.95, 0.4), 0.03, steel, 6)
	_scyl(r, Vector3(4.6, 0, 0.6), 1.92, -0.6, 0.9, Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD, "tank")

func _barn(pos: Vector3, yaw: float) -> void:
	var r := _root(pos, yaw); r.set_meta("barn", true)
	var wall := _m("weathered_brown_planks", 0.45, Color(0.72, 0.5, 0.44)); var roof := _m("roof_planks", 0.4, Color(0.62, 0.6, 0.6)); var trim := _m("weathered_brown_planks", 0.6, Color(0.9, 0.88, 0.84))
	var W := 8.0; var L := 12.0; var H := 4.0; var R := 7.2
	for sx in [-1.0, 1.0]:
		_box(r, Vector3(0.16, H + 1.0, L), Vector3(sx * W * 0.5, H * 0.5 - 0.5, 0), wall)
		_sbox(r, Vector3(sx * W * 0.5, H * 0.5 - 0.5, 0), Vector3(0.3, H + 1.0, L), Obstacles.SOLID, Obstacles.WOOD)
	# the gable ends: the far one closed, the near one with an open doorway
	for sz in [-1.0, 1.0]:
		var door := 3.0 if sz > 0.0 else 0.0
		if door == 0.0:
			_box(r, Vector3(W, H + 1.0, 0.16), Vector3(0, H * 0.5 - 0.5, sz * L * 0.5), wall)
			_sbox(r, Vector3(0, H * 0.5 - 0.5, sz * L * 0.5), Vector3(W, H + 1.0, 0.3), Obstacles.SOLID, Obstacles.WOOD)
		else:
			var side := (W - door) * 0.5
			for sx in [-1.0, 1.0]:
				_box(r, Vector3(side, H + 1.0, 0.16), Vector3(sx * (door + side) * 0.5, H * 0.5 - 0.5, sz * L * 0.5), wall)
				_sbox(r, Vector3(sx * (door + side) * 0.5, H * 0.5 - 0.5, sz * L * 0.5), Vector3(side, H + 1.0, 0.3), Obstacles.SOLID, Obstacles.WOOD)
				_box(r, Vector3(0.2, 3.2, 0.06), Vector3(sx * (door * 0.5 + 0.1), 1.6, sz * L * 0.5 + 0.11), trim)
				_box(r, Vector3(1.5, 3.1, 0.08), Vector3(sx * (door * 0.5 + 0.85), 1.55, sz * L * 0.5 + 0.2), trim)         # doors rolled open
			_box(r, Vector3(door, H - 3.2, 0.16), Vector3(0, 3.2 + (H - 3.2) * 0.5, sz * L * 0.5), wall)
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)                          # the triangle under the roof
		for v in [Vector3(-W * 0.5, H, 0), Vector3(0, R, 0), Vector3(W * 0.5, H, 0)]:
			st.set_normal(Vector3(0, 0, sz)); st.set_uv(Vector2(v.x, v.y)); st.add_vertex(v)
		var gm: StandardMaterial3D = wall.duplicate(); gm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var g := MeshInstance3D.new(); g.mesh = st.commit(); g.material_override = gm; g.position = Vector3(0, 0, sz * L * 0.5); r.add_child(g)
	var ang := rad_to_deg(atan2(R - H, W * 0.5)); var rl := Vector2(W * 0.5, R - H).length() + 0.7
	for sx in [-1.0, 1.0]:
		_box(r, Vector3(rl, 0.12, L + 1.0), Vector3(sx * (W * 0.25 + 0.14), (H + R) * 0.5 - 0.06, 0), roof, Vector3(0, 0, -sx * ang))
	_sbox(r, Vector3(0, R - 1.2, 0), Vector3(W, 2.4, L), Obstacles.SHOT | Obstacles.SIGHT, Obstacles.WOOD)
	for i in 5: _log(r, Vector3(-W * 0.5, H - 0.1, -L * 0.5 + 1.2 + i * 2.4), Vector3(W * 0.5, H - 0.1, -L * 0.5 + 1.2 + i * 2.4), 0.1, trim, 6)

func _hay_mat() -> StandardMaterial3D:
	if _mats.has("hay"): return _mats["hay"]
	var n := FastNoiseLite.new(); n.frequency = 0.05; n.fractal_octaves = 4
	var img := Image.create_empty(256, 256, false, Image.FORMAT_RGB8); var rr := RandomNumberGenerator.new(); rr.seed = 3
	for y in 256:
		for x in 256:
			var v := 0.5 + 0.25 * n.get_noise_2d(x * 0.35, y * 4.0) + rr.randf_range(-0.08, 0.08)          # straw wound round the bale
			img.set_pixel(x, y, Color(0.78 * v + 0.18, 0.66 * v + 0.14, 0.4 * v + 0.06))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new(); m.albedo_texture = ImageTexture.create_from_image(img); m.roughness = 1.0; m.uv1_scale = Vector3(6, 2, 1)
	_mats["hay"] = m; return m

## A dozen round bales left in rows.
func _hay(pos: Vector3) -> void:
	var rr := RandomNumberGenerator.new(); rr.seed = hash(pos)
	for i in 12:
		var x: float = pos.x + (i % 4) * 17.0 - 25.0 + rr.randf_range(-3, 3); var z: float = pos.z + (i / 4) * 15.0 - 15.0 + rr.randf_range(-3, 3)
		if world.tree_near(x, z, 3.0) or world.slope_at(x, z) > 0.03 or world.trail_at(x, z) > 0.1 or world.height_at(x, z) < 1.4: continue
		var r := _root(Vector3(x, world.height_at(x, z), z), rr.randf_range(-0.4, 0.4))
		var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.75; cm.bottom_radius = 0.75; cm.height = 1.25; cm.radial_segments = 24
		mi.mesh = cm; mi.material_override = _hay_mat(); mi.position = Vector3(0, 0.7, 0); mi.rotation_degrees = Vector3(0, 0, 90); r.add_child(mi)
		_sbox(r, Vector3(0, 0.65, 0), Vector3(1.25, 1.4, 1.3), Obstacles.SOLID, Obstacles.WOOD, 0.0, "bale")

## Cedar posts every 4 m with three strands of wire. The posts are solid; you duck through the wire.
func _fence(a: Vector2, b: Vector2) -> void:
	var rr := RandomNumberGenerator.new(); rr.seed = hash(a)
	var bark := _m("bark_brown_02", 1.2, Color(0.75, 0.72, 0.68))
	var wire := _flat(Color(0.3, 0.28, 0.26), 0.6, 0.5)
	var post := CylinderMesh.new(); post.top_radius = 0.06; post.bottom_radius = 0.075; post.height = 1.75; post.radial_segments = 6; post.rings = 0
	var strand := CylinderMesh.new(); strand.top_radius = 0.006; strand.bottom_radius = 0.006; strand.height = 1.0; strand.radial_segments = 3; strand.rings = 0; strand.cap_top = false; strand.cap_bottom = false
	var n := int(a.distance_to(b) / 4.0)
	var tops := []; var chunk := []
	for i in n + 1:
		var p := a.lerp(b, float(i) / n) + Vector2(rr.randf_range(-0.15, 0.15), rr.randf_range(-0.15, 0.15))
		var h: float = world.height_at(p.x, p.y)
		var ok: bool = world.in_bounds(p.x, p.y, 30.0) and h > 0.7 and world.trail_at(p.x, p.y) < 0.35 and not world.tree_near(p.x, p.y, 0.5)
		tops.append(Vector3(p.x, h, p.y) if ok else null)
	for i in tops.size():
		if tops[i] != null: world.obs.add_cylinder(tops[i].x, tops[i].z, 0.08, tops[i].y - 0.6, tops[i].y + 1.2, Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD, "post")
	# drawn in 60 m lengths so far ones are culled
	for c0 in range(0, tops.size(), 15):
		var posts: Array[Transform3D] = []; var wires: Array[Transform3D] = []
		for i in range(c0, mini(c0 + 15, tops.size())):
			if tops[i] == null: continue
			var t: Vector3 = tops[i]
			posts.append(Transform3D(Basis(Vector3(rr.randf_range(-1, 1), 0, rr.randf_range(-1, 1)).normalized(), rr.randf_range(0.0, 0.07)), t + Vector3(0, 0.33, 0)))
			if i + 1 < tops.size() and tops[i + 1] != null:
				for hh in [0.4, 0.75, 1.1]:
					var p0: Vector3 = t + Vector3(0, hh, 0); var p1: Vector3 = tops[i + 1] + Vector3(0, hh, 0)
					wires.append(Transform3D(Basis(Quaternion(Vector3.UP, (p1 - p0).normalized())).scaled_local(Vector3(1, p0.distance_to(p1), 1)), (p0 + p1) * 0.5))
		for set_v in [[post, posts, bark, 260.0], [strand, wires, wire, 60.0]]:
			if set_v[1].is_empty(): continue
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = set_v[0]; mm.instance_count = set_v[1].size()
			var org: Vector3 = set_v[1][0].origin
			for k in set_v[1].size(): mm.set_instance_transform(k, Transform3D(set_v[1][k].basis, set_v[1][k].origin - org))
			var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm; mmi.material_override = set_v[2]; mmi.position = org
			mmi.visibility_range_end = set_v[3]
			if set_v[0] == strand: mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)

## Night lighting: windows and lanterns warm up as daylight goes, fires flicker.
func update(dt: float, daylight: float, wind = null) -> void:
	_t += dt
	if range_ != null: range_.update(dt, wind)
	for b in _blades: b.rotation.z += dt * 1.1
	var night := 1.0 - daylight
	for m in _glow: m.emission_energy_multiplier = lerpf(0.25, 3.2, night)
	for l in _lamps: l.light_energy = night * 2.4; l.visible = night > 0.05
	for i in _fire_lights.size():
		_fire_lights[i].light_energy = (0.5 + night * 2.2) * (0.8 + 0.2 * sin(_t * 11.0 + i * 2.0) + 0.12 * sin(_t * 23.7 + i))

# ------------------------------------------------------------ materials and parts
var roofs := []
func _m(tex: String, scale := 1.0, tint := Color.WHITE) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [tex, scale, tint]
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	var base := "res://assets/build/%s/%s_" % [tex, tex]
	m.albedo_texture = load(base + "albedo.jpg"); m.albedo_color = tint
	m.normal_enabled = true; m.normal_texture = load(base + "normal.jpg")
	m.roughness_texture = load(base + "rough.jpg"); m.roughness = 1.0
	m.uv1_triplanar = true; m.uv1_scale = Vector3.ONE * scale
	_mats[key] = m
	if tex.begins_with("roof"): roofs.append([m, tint])          # snow lies on these
	return m

func _flat(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal
	return m

func _box(p: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm; mi.material_override = m; mi.position = pos; mi.rotation_degrees = rot
	p.add_child(mi); return mi

## A log (cylinder) from a to b.
func _log(p: Node3D, a: Vector3, b: Vector3, r: float, m: Material, sides := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = r; cm.bottom_radius = r; cm.height = a.distance_to(b); cm.radial_segments = sides; cm.rings = 1
	mi.mesh = cm; mi.material_override = m; mi.position = (a + b) * 0.5
	mi.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	p.add_child(mi); return mi

func _prop(p: Node3D, name: String, pos: Vector3, yaw := 0.0, scale := 1.0) -> Node3D:
	var path := MODELS + "%s/%s_1k.gltf" % [name, name]
	if not ResourceLoader.exists(path): return null
	var n: Node3D = load(path).instantiate()
	n.position = pos; n.rotation.y = yaw; n.scale = Vector3.ONE * scale
	p.add_child(n); return n

# ------------------------------------------------------------ collision shapes (in the root's local space; Structures sits at the origin)
func _sbox(root: Node3D, center: Vector3, size: Vector3, flags: int, mat: int, yaw_off := 0.0, tag := "building") -> void:
	world.obs.add_box(root.transform * center, size * 0.5, root.rotation.y + yaw_off, flags, mat, tag)

func _scap(root: Node3D, a: Vector3, b: Vector3, r: float, flags: int, mat := Obstacles.WOOD, tag := "building") -> void:
	world.obs.add_capsule(root.transform * a, root.transform * b, r, flags, mat, tag)

func _scyl(root: Node3D, local: Vector3, r: float, h0: float, h1: float, flags: int, mat := Obstacles.WOOD, tag := "building") -> void:
	var g := root.transform * local
	world.obs.add_cylinder(g.x, g.z, r, g.y + h0, g.y + h1, flags, mat, tag)

## A Poly Haven prop as a box around its meshes (shrink trims air around odd shapes).
func _sprop(root: Node3D, n: Node3D, flags: int, mat := Obstacles.WOOD, shrink := 1.0) -> void:
	if n == null: return
	var box: AABB = world.node_aabb(n)
	var c: Vector3 = n.transform * box.get_center()
	_sbox(root, c, box.size * n.scale.x * shrink, flags, mat, n.rotation.y, "prop")

## Stone fire ring: stops bullets low down; the flames keep walkers out.
func _sfire(root: Node3D, local: Vector3) -> void:
	_scyl(root, local, 0.72, -1.0, 0.36, Obstacles.SHOT, Obstacles.ROCK, "prop")
	_scyl(root, local, 0.75, -1.0, 1.4, Obstacles.WALK, Obstacles.ROCK, "prop")

func _root(pos: Vector3, yaw: float) -> Node3D:
	var r := Node3D.new(); r.position = pos; r.rotation.y = yaw; add_child(r); return r

## Fire: flames, smoke, a flickering light. `size` 1 = campfire.
func _fire(p: Node3D, pos: Vector3, size := 1.0) -> void:
	var fl := CPUParticles3D.new(); fl.amount = 26; fl.lifetime = 0.7; fl.position = pos
	var qm := QuadMesh.new(); qm.size = Vector2(0.34, 0.42) * size
	var fm := StandardMaterial3D.new(); fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; fm.vertex_color_use_as_albedo = true; fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_texture = _soft_dot(); qm.material = fm; fl.mesh = qm
	fl.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; fl.emission_sphere_radius = 0.16 * size
	fl.direction = Vector3.UP; fl.spread = 14.0; fl.gravity = Vector3(0, 1.4, 0); fl.initial_velocity_min = 0.5; fl.initial_velocity_max = 1.1
	fl.scale_amount_min = 0.5; fl.scale_amount_max = 1.1
	var g := Gradient.new(); g.set_color(0, Color(1.0, 0.75, 0.3, 0.9)); g.add_point(0.5, Color(1.0, 0.35, 0.05, 0.6)); g.set_color(g.get_point_count() - 1, Color(0.4, 0.05, 0.0, 0.0))
	fl.color_ramp = g
	p.add_child(fl)
	_smoke(p, pos + Vector3(0, 0.5, 0), 0.6 * size, 3.0)
	var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.56, 0.22); l.omni_range = 9.0 * size; l.omni_attenuation = 1.4; l.position = pos + Vector3(0, 0.45, 0)
	p.add_child(l); _fire_lights.append(l)
	fires.append(p.to_global(pos))

func _smoke(p: Node3D, pos: Vector3, size: float, life: float) -> void:
	var s := CPUParticles3D.new(); s.amount = 22; s.lifetime = life * 2.2; s.position = pos
	var qm := QuadMesh.new(); qm.size = Vector2.ONE * size
	var sm := StandardMaterial3D.new(); sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; sm.vertex_color_use_as_albedo = true
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; sm.albedo_texture = _soft_dot(); sm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	qm.material = sm; s.mesh = qm
	s.direction = Vector3(0.25, 1, 0.1); s.spread = 9.0; s.gravity = Vector3(0.12, 0.25, 0.0); s.initial_velocity_min = 0.35; s.initial_velocity_max = 0.7
	s.scale_amount_min = 0.7; s.scale_amount_max = 1.2
	var sc := Curve.new(); sc.add_point(Vector2(0, 0.4)); sc.add_point(Vector2(1, 3.2)); s.scale_amount_curve = sc
	var g := Gradient.new(); g.set_color(0, Color(0.55, 0.55, 0.57, 0.0)); g.add_point(0.15, Color(0.6, 0.6, 0.62, 0.3)); g.set_color(g.get_point_count() - 1, Color(0.75, 0.75, 0.78, 0.0))
	s.color_ramp = g
	p.add_child(s)

var _dot: ImageTexture
func _soft_dot() -> ImageTexture:
	if _dot: return _dot
	var img := Image.create_empty(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var d := Vector2(x - 23.5, y - 23.5).length() / 24.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 1.6))
	_dot = ImageTexture.create_from_image(img)
	return _dot

func _window(p: Node3D, pos: Vector3, yaw: float, w := 1.1, h := 0.95) -> void:
	var n := Node3D.new(); n.position = pos; n.rotation.y = yaw; p.add_child(n)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.12, 0.1, 0.07); gm.roughness = 0.1; gm.metallic = 0.3
	gm.emission_enabled = true; gm.emission = Color(1.0, 0.7, 0.36); gm.emission_energy_multiplier = 0.3
	_glow.append(gm)
	_box(n, Vector3(w, h, 0.05), Vector3.ZERO, gm)
	var fr := _m("weathered_brown_planks", 1.2, Color(0.6, 0.5, 0.42))
	_box(n, Vector3(w + 0.2, 0.1, 0.12), Vector3(0, h / 2.0 + 0.04, 0.02), fr); _box(n, Vector3(w + 0.26, 0.09, 0.16), Vector3(0, -h / 2.0 - 0.04, 0.04), fr)
	for sx in [-1.0, 1.0]: _box(n, Vector3(0.1, h + 0.1, 0.12), Vector3(sx * (w / 2.0 + 0.04), 0, 0.02), fr)
	_box(n, Vector3(0.04, h, 0.07), Vector3(0, 0, 0.01), fr); _box(n, Vector3(w, 0.04, 0.07), Vector3(0, 0, 0.01), fr)

# ------------------------------------------------------------ lodge
func _lodge(pos: Vector3) -> void:
	# the porch faces the river trail
	var tx := Reserve.river_trail_x(pos.z)
	var yaw := atan2(tx - pos.x, 0.0)
	var r := _root(pos, yaw)
	var bark := _m("bark_brown_02", 0.55); var planks := _m("weathered_brown_planks", 0.7)
	var shingle := _m("roof_slates_02", 0.45); var stone := _m("rustic_stone_wall", 0.5)
	var HX := 4.3; var HZ := 3.0; var LR := 0.16
	_box(r, Vector3(9.0, 0.9, 6.4), Vector3(0, 0.0, 0), stone)                                   # foundation
	_box(r, Vector3(8.5, 0.1, 5.9), Vector3(0, 0.46, 0), planks)                                 # floor edge
	var top := 0.0
	for i in 9:
		var y := 0.6 + i * 0.3
		for sz in [-1.0, 1.0]: _log(r, Vector3(-HX - 0.35, y, sz * HZ), Vector3(HX + 0.35, y, sz * HZ), LR, bark)
		for sx in [-1.0, 1.0]: _log(r, Vector3(sx * HX, y + 0.15, -HZ - 0.35), Vector3(sx * HX, y + 0.15, HZ + 0.35), LR, bark)
		top = y + 0.3
	var rise := 1.95
	for i in 6:                                                                                  # log gables
		var gy := top + 0.15 + i * 0.3
		var half := (1.0 - (gy - top) / rise) * HZ
		if half < 0.25: break
		for sx in [-1.0, 1.0]: _log(r, Vector3(sx * HX, gy, -half), Vector3(sx * HX, gy, half), LR, bark)
	var pitch := rad_to_deg(atan2(rise, HZ + 0.1))
	var run := HZ + 0.75; var slab := run / cos(deg_to_rad(pitch))
	for sz in [-1.0, 1.0]:                                                                       # roof
		_box(r, Vector3(HX * 2.0 + 1.5, 0.12, slab), Vector3(0, top + rise - run * tan(deg_to_rad(pitch)) * 0.5 + 0.2, sz * run * 0.5), shingle, Vector3(sz * pitch, 0, 0))
	_log(r, Vector3(-HX - 0.75, top + rise + 0.22, 0), Vector3(HX + 0.75, top + rise + 0.22, 0), 0.11, bark)      # ridge pole
	for sx in [-1.0, 1.0]:                                                                       # purlin ends under the eaves
		for sz in [-1.0, 1.0]: _log(r, Vector3(sx * (HX + 0.7), top + 0.12, sz * (HZ + 0.25)), Vector3(sx * (HX + 0.7), top + rise + 0.1, sz * 0.12), 0.07, bark)
	# chimney on the left gable
	_box(r, Vector3(1.15, top + rise + 1.5, 0.95), Vector3(-HX - 0.55, (top + rise + 1.5) / 2.0 - 0.3, -0.6), stone)
	_box(r, Vector3(1.35, 0.14, 1.15), Vector3(-HX - 0.55, top + rise + 0.48, -0.6), stone)
	_smoke(r, Vector3(-HX - 0.55, top + rise + 0.8, -0.6), 0.9, 4.0)
	# porch along the front (+Z)
	var PZ := HZ + 2.3
	_box(r, Vector3(8.2, 0.16, 2.3), Vector3(0, 0.42, HZ + 1.2), planks)
	_box(r, Vector3(8.2, 0.42, 0.12), Vector3(0, 0.2, PZ), planks)
	for k in 2: _box(r, Vector3(1.6, 0.14, 0.34), Vector3(0, 0.3 - k * 0.17, PZ + 0.22 + k * 0.34), planks)       # steps
	for x in [-3.9, -1.2, 1.2, 3.9]:
		_log(r, Vector3(x, 0.45, PZ - 0.15), Vector3(x, 2.72, PZ - 0.15), 0.1, bark); _scap(r, Vector3(x, 0.45, PZ - 0.15), Vector3(x, 2.72, PZ - 0.15), 0.1, Obstacles.WALK | Obstacles.SHOT)
	_log(r, Vector3(-4.1, 2.72, PZ - 0.15), Vector3(4.1, 2.72, PZ - 0.15), 0.1, bark)
	_box(r, Vector3(8.9, 0.1, 2.75), Vector3(0, 2.93, HZ + 1.25), shingle, Vector3(11, 0, 0))          # porch roof
	for seg in [[-3.9, -1.2], [1.2, 3.9]]:                                                       # railings
		_log(r, Vector3(seg[0], 1.25, PZ - 0.15), Vector3(seg[1], 1.25, PZ - 0.15), 0.05, bark)
		_log(r, Vector3(seg[0], 0.85, PZ - 0.15), Vector3(seg[1], 0.85, PZ - 0.15), 0.04, bark)
	for sx in [-1.0, 1.0]: _log(r, Vector3(sx * 3.9, 1.25, PZ - 0.15), Vector3(sx * 3.9, 1.25, HZ + 0.2), 0.05, bark)
	# door, windows
	var dz := HZ + LR + 0.01
	_box(r, Vector3(1.05, 2.05, 0.09), Vector3(0, 1.53, dz), _m("wood_planks_dirt", 0.8, Color(0.75, 0.6, 0.5)))
	for sx in [-1.0, 1.0]: _box(r, Vector3(0.14, 2.2, 0.16), Vector3(sx * 0.6, 1.55, dz), planks)
	_box(r, Vector3(1.4, 0.16, 0.18), Vector3(0, 2.66, dz), planks)
	_box(r, Vector3(0.04, 0.16, 0.06), Vector3(0.38, 1.5, dz + 0.07), _flat(Color(0.1, 0.1, 0.1), 0.4, 0.8))
	_window(r, Vector3(-2.5, 1.85, dz), 0.0); _window(r, Vector3(2.5, 1.85, dz), 0.0)
	_window(r, Vector3(-2.0, 1.85, -dz), PI); _window(r, Vector3(2.0, 1.85, -dz), PI)
	_window(r, Vector3(HX + LR + 0.01, 1.95, 0.0), PI / 2.0, 1.3)
	# sign over the door and a lantern on the porch
	_box(r, Vector3(2.3, 0.36, 0.05), Vector3(0, 2.42, PZ - 0.02), _m("wood_planks_dirt", 0.9, Color(0.42, 0.3, 0.22)))      # sign hung under the porch beam
	var lbl := Label3D.new(); lbl.text = "%s LODGE" % String(Reserve.cfg.name).to_upper(); lbl.font_size = 64
	lbl.pixel_size = 2.05 / (lbl.text.length() * 40.0)
	lbl.modulate = Color(0.95, 0.88, 0.7); lbl.outline_modulate = Color(0.1, 0.07, 0.04); lbl.outline_size = 10; lbl.position = Vector3(0, 2.42, PZ + 0.012); r.add_child(lbl)
	_prop(r, "Lantern_01", Vector3(1.35, 1.75, PZ - 0.32), 0.0)
	var lamp := OmniLight3D.new(); lamp.light_color = Color(1.0, 0.72, 0.4); lamp.omni_range = 11.0; lamp.position = Vector3(1.0, 2.1, PZ - 0.6); r.add_child(lamp); _lamps.append(lamp)
	# yard: firewood, chopping block, table, fire ring, barrels, crate
	for row in 4:
		for k in 7 - row: _log(r, Vector3(HX + 0.75, 0.2 + row * 0.24, -2.2 + k * 0.26 + row * 0.13), Vector3(HX + 1.45, 0.2 + row * 0.24, -2.2 + k * 0.26 + row * 0.13), 0.115, bark, 8)
	_prop(r, "tree_stump_02", Vector3(HX + 2.6, -0.02, 1.4)); _prop(r, "wooden_axe", Vector3(HX + 2.6, 0.38, 1.4), 0.6)
	var table := _prop(r, "wooden_picnic_table", Vector3(-6.2, 0, 7.4), 0.35)
	_prop(r, "stone_fire_pit", Vector3(5.6, 0.17, 8.6)); _fire(r, Vector3(5.6, 0.22, 8.6))
	for k in 2: _log(r, Vector3(4.2 + k * 2.4, 0.2, 10.2 - k * 0.5), Vector3(5.6 + k * 2.4, 0.2, 10.5 - k * 2.2), 0.2, bark)      # log seats
	var barrels := _prop(r, "wooden_barrels_01", Vector3(-3.3, 0.5, HZ + 0.75), 0.3); var crate := _prop(r, "wooden_crate_01", Vector3(3.2, 0.5, HZ + 0.7), 0.2)
	_prop(r, "ammo_box", Vector3(3.2, 1.0, HZ + 0.7), 0.5)
	# --- what is solid: the cabin, its roof and chimney, the porch (walk on it, up the steps), posts and rails, yard things
	var SOLID := Obstacles.SOLID
	_sbox(r, Vector3(0, (top - 2.0) * 0.5, 0), Vector3(2.0 * (HX + 0.5), top + 2.0, 2.0 * (HZ + LR + 0.02)), SOLID, Obstacles.WOOD)    # log walls on the stone foundation
	for L in [[top - 0.35, top + 0.35, HZ + 0.6], [top + 0.35, top + 1.0, HZ * 0.62], [top + 1.0, top + rise + 0.35, HZ * 0.3]]:   # gable roof in three steps
		_sbox(r, Vector3(0, (L[0] + L[1]) * 0.5, 0), Vector3(2.0 * (HX + 0.75), L[1] - L[0], 2.0 * L[2]), SOLID, Obstacles.WOOD)
	var ch_top := top + rise + 1.2
	_sbox(r, Vector3(-HX - 0.55, (ch_top - 2.0) * 0.5, -0.6), Vector3(1.15, ch_top + 2.0, 0.95), SOLID, Obstacles.ROCK)              # chimney
	_sbox(r, Vector3(0, -0.5, HZ + 1.2), Vector3(8.2, 2.0, 2.3), Obstacles.STAND | Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD)                           # porch deck, top 0.5
	for k in 2:
		var st_top := 0.37 - k * 0.17
		_sbox(r, Vector3(0, (st_top - 1.5) * 0.5, PZ + 0.22 + k * 0.34), Vector3(1.6, st_top + 1.5, 0.34), Obstacles.STAND | Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD)
	for seg in [[-3.9, -1.2], [1.2, 3.9]]:
		_scap(r, Vector3(seg[0], 1.25, PZ - 0.15), Vector3(seg[1], 1.25, PZ - 0.15), 0.05, Obstacles.WALK | Obstacles.SHOT)
		_scap(r, Vector3(seg[0], 0.85, PZ - 0.15), Vector3(seg[1], 0.85, PZ - 0.15), 0.04, Obstacles.WALK | Obstacles.SHOT)
	for sx in [-1.0, 1.0]: _scap(r, Vector3(sx * 3.9, 1.25, PZ - 0.15), Vector3(sx * 3.9, 1.25, HZ + 0.2), 0.05, Obstacles.WALK | Obstacles.SHOT)
	_sbox(r, Vector3(0, 2.95, HZ + 1.25), Vector3(8.9, 0.45, 2.75), Obstacles.SHOT | Obstacles.SIGHT, Obstacles.WOOD)                                 # porch roof
	_sbox(r, Vector3(0, 2.42, PZ - 0.02), Vector3(2.3, 0.36, 0.06), Obstacles.SHOT, Obstacles.WOOD)                                           # sign
	_sbox(r, Vector3(HX + 1.1, 0.0, -1.35), Vector3(0.85, 2.1, 1.95), SOLID, Obstacles.WOOD, 0.0, "prop")                            # firewood stack, top 1.05
	_scyl(r, Vector3(HX + 2.6, 0, 1.4), 0.42, -1.0, 0.28, Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD, "prop")                                    # chopping block
	_sprop(r, table, Obstacles.WALK | Obstacles.SHOT); _sprop(r, barrels, SOLID, Obstacles.WOOD, 0.9); _sprop(r, crate, Obstacles.WALK | Obstacles.SHOT)
	_sfire(r, Vector3(5.6, 0, 8.6))
	for k in 2: _scap(r, Vector3(4.2 + k * 2.4, 0.2, 10.2 - k * 0.5), Vector3(5.6 + k * 2.4, 0.2, 10.5 - k * 2.2), 0.2, SOLID, Obstacles.WOOD, "prop")
	points.append({"kind": "lodge", "name": "%s Lodge" % Reserve.cfg.name, "pos": r.to_global(Vector3(0, 0.5, PZ + 0.4)), "radius": 3.2})
	spawn_pos = r.to_global(Vector3(0, 0, PZ + 5.0)); spawn_yaw = yaw + PI

# ------------------------------------------------------------ outpost camp
func _camp(cname: String, pos: Vector3) -> void:
	var rr := RandomNumberGenerator.new(); rr.seed = hash(cname)
	var yaw := rr.randf() * TAU
	var r := _root(pos, yaw)
	var bark := _m("bark_brown_02", 0.55)
	var canvas := StandardMaterial3D.new(); canvas.albedo_color = Color(0.62, 0.6, 0.48); canvas.roughness = 0.95; canvas.cull_mode = BaseMaterial3D.CULL_DISABLED
	# wall tent: ridge along Z, door toward +Z
	var W := 1.5; var L := 1.9; var H := 2.0; var KW := 0.55
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3):
		var nrm: Vector3 = (b - a).cross(c - a).normalized()
		for v in [a, b, c, a, c, d]: st.set_normal(nrm); st.add_vertex(v)
	for sx in [-1.0, 1.0]:
		quad.call(Vector3(0, H, -L), Vector3(0, H, L), Vector3(sx * W, KW, L), Vector3(sx * W, KW, -L))            # roof panel
		quad.call(Vector3(sx * W, KW, -L), Vector3(sx * W, KW, L), Vector3(sx * W * 1.04, 0, L), Vector3(sx * W * 1.04, 0, -L))   # knee wall
		quad.call(Vector3(0, H, L), Vector3(sx * 0.42, 0, L), Vector3(sx * W * 1.04, 0, L), Vector3(sx * W, KW, L))          # front, door left open
	quad.call(Vector3(-W, KW, -L), Vector3(W, KW, -L), Vector3(W * 1.04, 0, -L), Vector3(-W * 1.04, 0, -L))        # back wall
	quad.call(Vector3(-W, KW, -L), Vector3(0, H, -L), Vector3(W, KW, -L), Vector3(0, KW, -L))
	var tent := MeshInstance3D.new(); tent.mesh = st.commit(); tent.material_override = canvas; r.add_child(tent)
	_box(r, Vector3(W * 2.0, 0.04, L * 2.0), Vector3(0, 0.03, 0), _flat(Color(0.2, 0.22, 0.16), 0.9))               # groundsheet
	_box(r, Vector3(0.75, 0.16, 1.9), Vector3(-0.7, 0.13, -0.6), _flat(Color(0.35, 0.2, 0.14), 0.9))               # bedroll
	_log(r, Vector3(0, H + 0.03, -L - 0.25), Vector3(0, H + 0.03, L + 0.25), 0.045, bark, 8)
	for sz in [-1.0, 1.0]: _log(r, Vector3(0, 0, sz * (L + 0.02)), Vector3(0, H + 0.05, sz * (L + 0.02)), 0.045, bark, 8)
	var rope := _flat(Color(0.75, 0.7, 0.55), 0.9)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 0.0, 1.0]: _log(r, Vector3(sx * W, KW, sz * L), Vector3(sx * (W + 1.0), 0.02, sz * L), 0.008, rope, 5)
	# fire ring, seats, supplies
	_prop(r, "stone_fire_pit", Vector3(0.4, 0.17, L + 3.0)); _fire(r, Vector3(0.4, 0.22, L + 3.0))
	_log(r, Vector3(-1.6, 0.2, L + 2.2), Vector3(-1.9, 0.2, L + 4.0), 0.2, bark); _log(r, Vector3(1.4, 0.2, L + 4.6), Vector3(2.6, 0.2, L + 3.2), 0.2, bark)
	var crate := _prop(r, "wooden_crate_01", Vector3(1.9, 0, L + 0.5), 0.4); _prop(r, "Lantern_01", Vector3(1.9, 0.5, L + 0.5), 0.0)
	# --- what is solid: the tent (canvas: you can't walk through it or be seen through it, but a bullet goes through), poles, guy ropes, gear
	_sbox(r, Vector3(0, (KW + 0.45) * 0.5 - 0.5, 0), Vector3(W * 2.08, KW + 0.45 + 1.0, L * 2.0), Obstacles.WALK | Obstacles.SIGHT, Obstacles.CANVAS, 0.0, "tent")     # walls and lower roof
	_sbox(r, Vector3(0, (KW + 0.45 + H) * 0.5, 0), Vector3(W * 1.1, H - KW - 0.45, L * 2.0), Obstacles.WALK | Obstacles.SIGHT, Obstacles.CANVAS, 0.0, "tent")      # ridge
	_scap(r, Vector3(0, H + 0.03, -L - 0.25), Vector3(0, H + 0.03, L + 0.25), 0.045, Obstacles.SHOT)
	for sz in [-1.0, 1.0]: _scap(r, Vector3(0, -0.2, sz * (L + 0.02)), Vector3(0, H + 0.05, sz * (L + 0.02)), 0.045, Obstacles.WALK | Obstacles.SHOT)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 0.0, 1.0]: _scap(r, Vector3(sx * W, KW, sz * L), Vector3(sx * (W + 1.0), 0.02, sz * L), 0.02, Obstacles.WALK, Obstacles.WOOD, "tent")
	_sfire(r, Vector3(0.4, 0, L + 3.0))
	_scap(r, Vector3(-1.6, 0.2, L + 2.2), Vector3(-1.9, 0.2, L + 4.0), 0.2, Obstacles.SOLID, Obstacles.WOOD, "prop"); _scap(r, Vector3(1.4, 0.2, L + 4.6), Vector3(2.6, 0.2, L + 3.2), 0.2, Obstacles.SOLID, Obstacles.WOOD, "prop")
	_sprop(r, crate, Obstacles.WALK | Obstacles.SHOT)
	var lamp := OmniLight3D.new(); lamp.light_color = Color(1.0, 0.72, 0.4); lamp.omni_range = 6.0; lamp.position = Vector3(1.9, 0.9, L + 0.5); r.add_child(lamp); _lamps.append(lamp)
	points.append({"kind": "camp", "name": cname, "pos": r.to_global(Vector3(0, 0.4, L + 1.0)), "radius": 2.8,
		"spawn": r.to_global(Vector3(-0.6, 0, L + 5.5)), "yaw": yaw + PI})

# ------------------------------------------------------------ hunting tower
func _tower_site(hint: Vector2) -> Vector3:
	var rr := RandomNumberGenerator.new(); rr.seed = hash(hint)
	var best := Vector3(hint.x, world.height_at(hint.x, hint.y), hint.y); var best_s := -1e9
	for i in 160:
		var x := hint.x + rr.randf_range(-110, 110); var z := hint.y + rr.randf_range(-110, 110)
		var h: float = world.height_at(x, z)
		if h < 2.0 or world.slope_at(x, z) > 0.12 or world.trail_at(x, z) > 0.2 or world.tree_near(x, z, 7.0): continue
		# overlook open ground from the edge of cover
		var open := 0.0; var cover := 0.0
		for k in 8:
			var a := k * TAU / 8.0
			open += 1.0 - world.density_at(x + sin(a) * 70.0, z + cos(a) * 70.0)
			cover += world.density_at(x + sin(a) * 14.0, z + cos(a) * 14.0)
		var s := open + minf(cover, 2.0) * 0.8 - Vector2(x - hint.x, z - hint.y).length() * 0.01
		if s > best_s: best_s = s; best = Vector3(x, h, z)
	return best

func _tower(tname: String, pos: Vector3) -> void:
	var rr := RandomNumberGenerator.new(); rr.seed = hash(pos)
	var yaw := rr.randf() * TAU
	var r := _root(pos, yaw)
	var bark := _m("bark_brown_02", 0.6); var planks := _m("weathered_brown_planks", 0.8)
	var PH := 5.0; var S := 1.15; var B := 1.5
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_log(r, Vector3(sx * B, -0.4, sz * B), Vector3(sx * S, PH + 2.0, sz * S), 0.09, bark, 8)                 # legs run up to carry the roof
			_scap(r, Vector3(sx * B, -0.4, sz * B), Vector3(sx * S, PH + 2.0, sz * S), 0.09, Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD, "tower")
	for lvl in 2:                                                                                # cross bracing
		var y0 := 0.3 + lvl * 2.3; var y1 := y0 + 2.2
		var w0 := lerpf(B, S, y0 / (PH + 2.0)); var w1 := lerpf(B, S, y1 / (PH + 2.0))
		for side in 4:
			var q := Basis(Vector3.UP, side * PI / 2.0)
			_log(r, q * Vector3(-w0, y0, w0), q * Vector3(w1, y1, w1), 0.045, bark, 6)
			_log(r, q * Vector3(w0, y0, w0), q * Vector3(-w1, y1, w1), 0.045, bark, 6)
			_log(r, q * Vector3(-w1, y1, w1), q * Vector3(w1, y1, w1), 0.05, bark, 6)
			_scap(r, q * Vector3(-w0, y0, w0), q * Vector3(w1, y1, w1), 0.045, Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD, "tower")
			_scap(r, q * Vector3(w0, y0, w0), q * Vector3(-w1, y1, w1), 0.045, Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD, "tower")
			_scap(r, q * Vector3(-w1, y1, w1), q * Vector3(w1, y1, w1), 0.05, Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD, "tower")
	_box(r, Vector3(S * 2.0 + 0.5, 0.1, S * 2.0 + 0.5), Vector3(0, PH, 0), planks)                    # platform
	for side in 4:                                                                               # half walls (the ladder side has a gap)
		var q := Basis(Vector3.UP, side * PI / 2.0)
		if side == 0:
			for sx in [-1.0, 1.0]: _box(r, Vector3(0.75, 0.95, 0.05), q * Vector3(sx * 0.9, PH + 0.52, S + 0.18), planks, Vector3(0, rad_to_deg(side * PI / 2.0), 0))
		else: _box(r, Vector3(S * 2.0 + 0.45, 0.95, 0.05), q * Vector3(0, PH + 0.52, S + 0.18), planks, Vector3(0, rad_to_deg(side * PI / 2.0), 0))
		_box(r, Vector3(S * 2.0 + 0.5, 0.07, 0.12), q * Vector3(0, PH + 1.02, S + 0.18), planks, Vector3(0, rad_to_deg(side * PI / 2.0), 0))     # shooting rail
	for sz in [-1.0, 1.0]: _box(r, Vector3(S * 2.0 + 1.2, 0.07, S + 0.85), Vector3(0, PH + 2.3, sz * (S + 0.2) * 0.5), _m("roof_slates_02", 0.6), Vector3(sz * 20.0, 0, 0))
	# ladder up the front
	for sx in [-1.0, 1.0]: _log(r, Vector3(sx * 0.28, -0.1, B + 0.9), Vector3(sx * 0.28, PH + 0.9, S + 0.3), 0.04, bark, 6)
	for k in 14:
		var t := (k + 0.5) / 14.0
		_log(r, Vector3(-0.28, lerpf(0.0, PH, t), lerpf(B + 0.88, S + 0.33, t)), Vector3(0.28, lerpf(0.0, PH, t), lerpf(B + 0.88, S + 0.33, t)), 0.025, bark, 6)
	# --- what is solid: legs and bracing (above), the platform, half walls, rail and roof, the ladder
	var SW := S * 2.0 + 0.5
	_sbox(r, Vector3(0, PH - 0.05, 0), Vector3(SW, 0.2, SW), Obstacles.SOLID, Obstacles.WOOD, 0.0, "tower")
	for side in 4:
		var q := Basis(Vector3.UP, side * PI / 2.0)
		if side == 0:
			for sx in [-1.0, 1.0]: _sbox(r, q * Vector3(sx * 0.9, PH + 0.52, S + 0.18), Vector3(0.75, 0.95, 0.06), Obstacles.SHOT | Obstacles.SIGHT, Obstacles.WOOD, side * PI / 2.0, "tower")
		else: _sbox(r, q * Vector3(0, PH + 0.52, S + 0.18), Vector3(S * 2.0 + 0.45, 0.95, 0.06), Obstacles.SHOT | Obstacles.SIGHT, Obstacles.WOOD, side * PI / 2.0, "tower")
		_sbox(r, q * Vector3(0, PH + 1.02, S + 0.18), Vector3(S * 2.0 + 0.5, 0.07, 0.12), Obstacles.SHOT, Obstacles.WOOD, side * PI / 2.0, "tower")
	_sbox(r, Vector3(0, PH + 2.3, 0), Vector3(S * 2.0 + 1.2, 0.5, (S + 0.85) * 2.0), Obstacles.SHOT | Obstacles.SIGHT, Obstacles.WOOD, 0.0, "tower")
	for sx in [-1.0, 1.0]: _scap(r, Vector3(sx * 0.28, -0.1, B + 0.9), Vector3(sx * 0.28, PH + 0.9, S + 0.3), 0.04, Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD, "tower")
	for k in 14:
		var t := (k + 0.5) / 14.0
		_scap(r, Vector3(-0.28, lerpf(0.0, PH, t), lerpf(B + 0.88, S + 0.33, t)), Vector3(0.28, lerpf(0.0, PH, t), lerpf(B + 0.88, S + 0.33, t)), 0.025, Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD, "tower")
	points.append({"kind": "tower", "name": tname, "pos": r.to_global(Vector3(0, 0.8, B + 1.3)), "radius": 2.2,
		"top": r.to_global(Vector3(0, PH + 0.05, 0)), "base": r.to_global(Vector3(0, 0, B + 1.6))})
