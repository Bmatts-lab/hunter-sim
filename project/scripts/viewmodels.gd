extends RefCounted
class_name ViewModels
## First-person models for the hunter's equipment. The bolt-action rifle is a scanned Poly Haven model;
## everything else here is built from shaped parts (barrels, receivers, limbs, strings) with PBR materials.
## All models point down -Z with the grip near the origin.

static func mat(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal
	return m

static var _wood: StandardMaterial3D
static func wood(tint := Color(0.62, 0.42, 0.26)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/build/wood_planks_dirt/wood_planks_dirt_albedo.jpg")
	m.albedo_color = tint; m.roughness = 0.5; m.uv1_triplanar = true; m.uv1_scale = Vector3(2.5, 2.5, 2.5)
	return m

static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size
	mi.mesh = bm; mi.material_override = m; mi.position = pos; mi.rotation_degrees = rot
	parent.add_child(mi); return mi

## Cylinder/cone along `axis` ("z" by default: `front` radius toward -Z, `back` toward +Z).
static func cyl(parent: Node3D, front: float, back: float, length: float, pos: Vector3, m: Material, axis := "z", sides := 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new()
	cm.top_radius = back; cm.bottom_radius = front; cm.height = length; cm.radial_segments = sides; cm.rings = 1
	mi.mesh = cm; mi.material_override = m; mi.position = pos
	if axis == "z": mi.rotation_degrees.x = 90
	elif axis == "x": mi.rotation_degrees.z = 90
	parent.add_child(mi); return mi

## A suppressor screwed onto the muzzle. Where the barrel ends and which way it points are measured from
## the model itself - a straight line fitted through every vertex in a thin tube behind the muzzle - so the
## can fits each rifle, however that model happens to sit in the hand.
static func add_suppressor(m: Node3D) -> void:
	var pts := ShapeFit.mesh_points(m, 60000)
	if pts.is_empty(): return
	var minz := INF
	for p in pts: minz = minf(minz, p.z)
	var tip := _ring_centre(pts, minz, minz + 0.006, 0.03)
	if tip == Vector3.INF: tip = _ring_centre(pts, minz, minz + 0.02, 0.03)
	if tip == Vector3.INF: tip = Vector3(0, 0, minz)
	# every vertex within 22 mm of the muzzle's line, over the 20 cm behind it: the barrel and nothing else
	var n := 0; var sz := 0.0; var sx := 0.0; var sy := 0.0; var szz := 0.0; var szx := 0.0; var szy := 0.0
	for p in pts:
		if p.z < minz + 0.012 or p.z > minz + 0.21: continue
		if Vector2(p.x - tip.x, p.y - tip.y).length() > 0.022: continue
		n += 1; sz += p.z; sx += p.x; sy += p.y; szz += p.z * p.z; szx += p.z * p.x; szy += p.z * p.y
	var axis := Vector3(0, 0, -1)
	var den := n * szz - sz * sz
	if n >= 20 and absf(den) > 1e-9:
		var ax := Vector3(-(n * szx - sz * sx) / den, -(n * szy - sz * sy) / den, -1.0).normalized()
		if ax.angle_to(Vector3(0, 0, -1)) < deg_to_rad(12.0): axis = ax
	var can := Node3D.new(); can.name = "suppressor"
	can.transform = Transform3D(Basis.looking_at(axis, Vector3.UP), tip)
	var black := mat(Color(0.035, 0.037, 0.04), 0.62, 0.35); var collar := mat(Color(0.08, 0.08, 0.085), 0.4, 0.8)
	cyl(can, 0.011, 0.011, 0.022, Vector3(0, 0, 0.004), collar)             # thread collar over the muzzle
	cyl(can, 0.0185, 0.0185, 0.16, Vector3(0, 0, -0.085), black)            # the can
	cyl(can, 0.016, 0.0185, 0.008, Vector3(0, 0, -0.169), black)            # rounded front cap
	cyl(can, 0.004, 0.004, 0.0015, Vector3(0, 0, -0.1735), mat(Color(0, 0, 0), 1.0))    # bore
	for k in 3: cyl(can, 0.0188, 0.0188, 0.003, Vector3(0, 0, -0.022 - k * 0.006), collar)   # grip rings
	m.add_child(can); finish(can)
	m.remove_meta("reach")

## Middle of the model's vertices in a slice, ignoring the slice if it is wider than `r` across (that
## means the slice caught a stock, scope or forend as well as the barrel).
static func _ring_centre(pts: PackedVector3Array, z0: float, z1: float, r := 0.0) -> Vector3:
	var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF); var n := 0
	for p in pts:
		if p.z < z0 or p.z > z1: continue
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.y)); hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.y)); n += 1
	if n < 3: return Vector3.INF
	if r > 0.0 and (hi.x - lo.x > r * 2.0 or hi.y - lo.y > r * 2.0): return Vector3.INF
	return Vector3((lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5, (z0 + z1) * 0.5)

static func finish(root: Node3D) -> Node3D:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.layers = 2
	return root

static func build(kind: String) -> Node3D:
	match kind:
		"shotgun": return finish(_shotgun_real() if _has("shotgun") else _shotgun())
		"revolver": return finish(_revolver_real() if _has("revolver") else _revolver())
		"compound": return finish(_compound_real() if _has("compound") else _bow(true))
		"recurve": return finish(_recurve_real() if _has("recurve") else _bow(false))
		"ar15", "r700", "lever", "muzzle", "xbow": return finish(_gun(kind))
		"call_turkey": return finish(_turkey_call())
		"call_deer": return finish(_deer_call())
		"call_predator": return finish(_predator_call())
		"call_grunt": return finish(_grunt_call())
		"rattle": return finish(_rattle())
		"ecaller": return finish(_ecaller(true))
		"call_elk": return finish(_elk_call())
		"scent_spray": return finish(_spray())
	return Node3D.new()

# ------------------------------------------------------------ 12 gauge pump
static func _shotgun() -> Node3D:
	var r := Node3D.new()
	var steel := mat(Color(0.06, 0.065, 0.075), 0.32, 0.85); var w := wood(Color(0.5, 0.3, 0.17)); var black := mat(Color(0.02, 0.02, 0.02), 0.8)
	box(r, Vector3(0.04, 0.058, 0.2), Vector3(0, 0.0, -0.02), steel)                       # receiver
	box(r, Vector3(0.006, 0.02, 0.07), Vector3(0.021, 0.008, -0.03), mat(Color(0.2, 0.2, 0.22), 0.3, 0.9))   # ejection port / bolt
	cyl(r, 0.0105, 0.0112, 0.62, Vector3(0, 0.016, -0.43), steel)                          # barrel
	cyl(r, 0.0118, 0.0118, 0.5, Vector3(0, -0.012, -0.37), steel)                          # magazine tube
	cyl(r, 0.013, 0.013, 0.02, Vector3(0, -0.012, -0.625), steel)                          # magazine cap
	box(r, Vector3(0.008, 0.012, 0.014), Vector3(0, 0.002, -0.6), steel)                   # barrel band
	box(r, Vector3(0.006, 0.0035, 0.6), Vector3(0, 0.0285, -0.42), steel)                  # sighting rib
	cyl(r, 0.0022, 0.0022, 0.004, Vector3(0, 0.0325, -0.725), mat(Color(0.85, 0.7, 0.3), 0.3, 1.0), "y", 10)   # brass bead
	var pump := Node3D.new(); pump.name = "pump"; r.add_child(pump)
	cyl(pump, 0.025, 0.027, 0.2, Vector3(0, -0.012, -0.35), w)                             # forend
	for k in 6: cyl(pump, 0.0272, 0.0272, 0.006, Vector3(0, -0.012, -0.42 + k * 0.027), mat(Color(0.3, 0.18, 0.1), 0.6))
	box(r, Vector3(0.036, 0.046, 0.16), Vector3(0, -0.016, 0.15), w, Vector3(-10, 0, 0))   # wrist
	box(r, Vector3(0.04, 0.105, 0.2), Vector3(0, -0.05, 0.31), w, Vector3(-7, 0, 0))       # butt
	box(r, Vector3(0.042, 0.115, 0.02), Vector3(0, -0.063, 0.415), black, Vector3(-7, 0, 0))   # recoil pad
	box(r, Vector3(0.01, 0.004, 0.075), Vector3(0, -0.058, 0.035), steel)                  # trigger guard
	box(r, Vector3(0.01, 0.03, 0.004), Vector3(0, -0.044, 0.072), steel); box(r, Vector3(0.01, 0.03, 0.004), Vector3(0, -0.044, -0.002), steel)
	box(r, Vector3(0.004, 0.02, 0.006), Vector3(0, -0.04, 0.04), steel, Vector3(15, 0, 0)) # trigger
	return r

# ------------------------------------------------------------ .44 revolver
static func _revolver() -> Node3D:
	var r := Node3D.new()
	var steel := mat(Color(0.33, 0.34, 0.36), 0.28, 0.95); var dark := mat(Color(0.05, 0.05, 0.055), 0.4, 0.8); var w := wood(Color(0.45, 0.25, 0.14))
	box(r, Vector3(0.026, 0.05, 0.095), Vector3(0, 0.002, -0.015), steel)                  # frame
	box(r, Vector3(0.027, 0.012, 0.1), Vector3(0, 0.03, -0.015), steel)                    # top strap
	cyl(r, 0.0205, 0.0205, 0.044, Vector3(0, 0.006, -0.03), steel, "z", 24)                # cylinder
	for k in 6:
		var a := k * TAU / 6.0
		cyl(r, 0.0052, 0.0052, 0.045, Vector3(cos(a) * 0.0205, 0.006 + sin(a) * 0.0205, -0.03), dark, "z", 10)   # flutes
	cyl(r, 0.0088, 0.0092, 0.16, Vector3(0, 0.018, -0.145), steel)                         # barrel
	box(r, Vector3(0.013, 0.016, 0.15), Vector3(0, 0.004, -0.14), steel)                   # underlug
	box(r, Vector3(0.008, 0.005, 0.16), Vector3(0, 0.0285, -0.145), steel)                 # barrel rib
	box(r, Vector3(0.0028, 0.009, 0.016), Vector3(0, 0.0355, -0.213), mat(Color(0.9, 0.35, 0.1), 0.5))   # front sight (orange ramp)
	for sx in [-1.0, 1.0]: box(r, Vector3(0.004, 0.008, 0.006), Vector3(sx * 0.0052, 0.0395, 0.03), dark)  # rear sight ears
	box(r, Vector3(0.007, 0.022, 0.012), Vector3(0, 0.03, 0.043), dark, Vector3(-25, 0, 0))    # hammer
	box(r, Vector3(0.03, 0.105, 0.04), Vector3(0, -0.068, 0.045), w, Vector3(18, 0, 0))    # grip
	box(r, Vector3(0.032, 0.02, 0.046), Vector3(0, -0.118, 0.062), w, Vector3(18, 0, 0))
	box(r, Vector3(0.008, 0.004, 0.05), Vector3(0, -0.046, 0.0), steel); box(r, Vector3(0.008, 0.022, 0.004), Vector3(0, -0.035, -0.025), steel)
	box(r, Vector3(0.004, 0.018, 0.005), Vector3(0, -0.032, 0.006), dark, Vector3(12, 0, 0))   # trigger
	return r

# ------------------------------------------------------------ bows
static func _bow(compound: bool) -> Node3D:
	var r := Node3D.new()
	var body := mat(Color(0.07, 0.085, 0.06), 0.7, 0.3) if compound else wood(Color(0.5, 0.3, 0.16))
	var limb_m := mat(Color(0.03, 0.03, 0.03), 0.35, 0.2) if compound else wood(Color(0.75, 0.6, 0.4))
	var dark := mat(Color(0.02, 0.02, 0.02), 0.5, 0.3)
	box(r, Vector3(0.024, 0.13, 0.036), Vector3(0, 0, 0), wood(Color(0.3, 0.2, 0.12)) if compound else body)     # grip
	var tips := []
	for sy in [1.0, -1.0]:
		if compound:
			box(r, Vector3(0.02, 0.2, 0.03), Vector3(0, sy * 0.155, -0.02), body, Vector3(sy * -12.0, 0, 0))
			box(r, Vector3(0.008, 0.12, 0.05), Vector3(0, sy * 0.15, -0.02), dark, Vector3(sy * -12.0, 0, 0))    # riser cut-out shadow
			for off in [-0.011, 0.011]: box(r, Vector3(0.012, 0.25, 0.008), Vector3(off, sy * 0.355, 0.012), limb_m, Vector3(sy * 30.0, 0, 0))   # split limbs
			var cam := cyl(r, 0.048, 0.048, 0.01, Vector3(0, sy * 0.465, 0.075), mat(Color(0.12, 0.12, 0.13), 0.3, 0.9), "x", 28)
			cyl(r, 0.012, 0.012, 0.014, cam.position, dark, "x", 12)
			tips.append(Vector3(0, sy * 0.465, 0.123))
		else:
			box(r, Vector3(0.026, 0.19, 0.03), Vector3(0, sy * 0.15, -0.012), body, Vector3(sy * -8.0, 0, 0))
			box(r, Vector3(0.032, 0.2, 0.008), Vector3(0, sy * 0.33, 0.012), limb_m, Vector3(sy * 16.0, 0, 0))
			box(r, Vector3(0.03, 0.2, 0.007), Vector3(0, sy * 0.5, 0.075), limb_m, Vector3(sy * 24.0, 0, 0))
			box(r, Vector3(0.026, 0.11, 0.006), Vector3(0, sy * 0.635, 0.105), limb_m, Vector3(sy * -18.0, 0, 0))   # recurved tip
			tips.append(Vector3(0, sy * 0.685, 0.09))
	if compound:
		cyl(r, 0.0012, 0.0012, 0.93, Vector3(0.006, 0, 0.06), dark, "y", 6)                # cables
		cyl(r, 0.0012, 0.0012, 0.93, Vector3(-0.006, 0, 0.066), dark, "y", 6)
		cyl(r, 0.009, 0.011, 0.2, Vector3(0, -0.07, -0.13), dark)                          # stabiliser
		cyl(r, 0.014, 0.014, 0.04, Vector3(0, -0.07, -0.245), mat(Color(0.05, 0.05, 0.05), 0.9))
		box(r, Vector3(0.05, 0.008, 0.012), Vector3(0.03, 0.075, -0.03), dark)             # sight bracket
		box(r, Vector3(0.004, 0.07, 0.012), Vector3(0.055, 0.06, -0.03), dark)             # pin guard
		var cols := [Color(0.3, 1.0, 0.3), Color(1.0, 0.9, 0.2), Color(1.0, 0.3, 0.2), Color(0.3, 1.0, 0.3)]
		for k in 4:
			var pm := StandardMaterial3D.new(); pm.albedo_color = cols[k]; pm.emission_enabled = true; pm.emission = cols[k]; pm.emission_energy_multiplier = 1.5
			box(r, Vector3(0.016, 0.0018, 0.0018), Vector3(0.046, 0.085 - k * 0.013, -0.03), dark)
			box(r, Vector3(0.0026, 0.0026, 0.0026), Vector3(0.037, 0.085 - k * 0.013, -0.03), pm)
		box(r, Vector3(0.03, 0.006, 0.03), Vector3(0.012, 0.055, 0.0), dark)               # arrow rest
	var sm := mat(Color(0.75, 0.72, 0.6), 0.8) if not compound else mat(Color(0.1, 0.1, 0.1), 0.6)
	var strings := []
	for k in 2:
		var s := cyl(r, 0.0011, 0.0011, 1.0, Vector3.ZERO, sm, "y", 6); strings.append(s)
	var arrow := Node3D.new(); r.add_child(arrow)
	cyl(arrow, 0.0036, 0.0036, 0.74, Vector3(0, 0, -0.37), mat(Color(0.06, 0.06, 0.06), 0.4, 0.2), "z", 8)          # shaft (nock at the origin)
	cyl(arrow, 0.0005, 0.013, 0.045, Vector3(0, 0, -0.76), mat(Color(0.6, 0.62, 0.65), 0.25, 1.0), "z", 3)          # broadhead
	for k in 3:
		var v := box(arrow, Vector3(0.0008, 0.014, 0.06), Vector3(0, 0, -0.05), mat(Color(0.95, 0.5, 0.1) if k == 0 else Color(0.95, 0.95, 0.9), 0.7))
		v.rotation_degrees.z = k * 120.0; v.position = Vector3(-sin(k * TAU / 3.0) * 0.009, cos(k * TAU / 3.0) * 0.009, -0.05)
	r.set_meta("tips", tips); r.set_meta("strings", strings); r.set_meta("arrow", arrow)
	r.set_meta("rest", 0.123 if compound else 0.09); r.set_meta("pull", 0.5 if compound else 0.46); r.set_meta("nock_y", 0.06 if compound else 0.045)
	set_draw(r, 0.0, true)
	return r

## Pulls the string back by `d` (0..1) and seats the arrow on it.
static func set_draw(r: Node3D, d: float, has_arrow: bool) -> void:
	var nock := Vector3(0, r.get_meta("nock_y"), float(r.get_meta("rest")) + d * float(r.get_meta("pull")))
	var arrow0: Node3D = r.get_meta("arrow")
	arrow0.visible = has_arrow; arrow0.position = nock
	if r.has_meta("skel"):          # rigged bow: move its string bone
		var sk: Skeleton3D = r.get_meta("skel"); var bi: int = r.get_meta("bone")
		var g := sk.get_bone_global_rest(bi)
		g.origin += (r.get_meta("skel_inv") as Basis) * Vector3(0, 0, d * float(r.get_meta("pull")))
		sk.set_bone_global_pose(bi, g)
		return
	var tips: Array = r.get_meta("tips"); var strings: Array = r.get_meta("strings")
	for k in 2:
		var a: Vector3 = tips[k]; var s: MeshInstance3D = strings[k]
		var v := nock - a
		(s.mesh as CylinderMesh).height = v.length()
		s.position = (a + nock) * 0.5
		s.basis = Basis(Quaternion(Vector3.UP, v.normalized()))
	var arrow: Node3D = r.get_meta("arrow")
	arrow.visible = has_arrow
	arrow.position = nock

# ------------------------------------------------------------ calls and scent spray
static func _deer_call() -> Node3D:
	var r := Node3D.new()
	cyl(r, 0.026, 0.026, 0.075, Vector3.ZERO, mat(Color(0.16, 0.24, 0.13), 0.6), "y", 24)
	cyl(r, 0.0265, 0.0265, 0.03, Vector3(0, 0.005, 0), mat(Color(0.75, 0.68, 0.5), 0.7), "y", 24)        # label band
	cyl(r, 0.027, 0.027, 0.006, Vector3(0, 0.039, 0), mat(Color(0.05, 0.05, 0.05), 0.5), "y", 24)
	cyl(r, 0.004, 0.004, 0.002, Vector3(0, 0.043, 0.008), mat(Color(0, 0, 0), 1.0), "y", 8)
	return r

## Rabbit-distress mouth call: a short wooden barrel and a black reed mouthpiece.
static func _predator_call() -> Node3D:
	var r := Node3D.new()
	cyl(r, 0.012, 0.015, 0.085, Vector3(0, 0, -0.02), wood(Color(0.55, 0.36, 0.2)), "z", 18)
	cyl(r, 0.009, 0.011, 0.035, Vector3(0, 0, 0.04), mat(Color(0.04, 0.04, 0.04), 0.45), "z", 16)
	cyl(r, 0.0155, 0.0155, 0.006, Vector3(0, 0, -0.064), mat(Color(0.75, 0.6, 0.3), 0.4, 0.8), "z", 18)
	return r

## Grunt call: a dark barrel with a short ribbed hose.
static func _grunt_call() -> Node3D:
	var r := Node3D.new(); var black := mat(Color(0.035, 0.035, 0.035), 0.55)
	cyl(r, 0.0135, 0.0135, 0.075, Vector3(0, 0, 0.0), mat(Color(0.2, 0.15, 0.09), 0.5), "z", 20)
	cyl(r, 0.0095, 0.0115, 0.03, Vector3(0, 0, 0.05), black, "z", 16)
	for k in 11: cyl(r, 0.0165 if k % 2 == 0 else 0.0138, 0.0165 if k % 2 == 0 else 0.0138, 0.0075, Vector3(0, 0, -0.042 - k * 0.0072), black, "z", 18)
	cyl(r, 0.019, 0.0165, 0.012, Vector3(0, 0, -0.126), black, "z", 18)
	return r

## Two shed antlers, one for each hand, beams up and tines toward each other.
static func _rattle() -> Node3D:
	var r := Node3D.new()
	for s in [-1.0, 1.0]:
		var part := Node3D.new(); part.name = "a%d" % int(s); r.add_child(part)
		var mi := MeshInstance3D.new(); mi.mesh = Antlers.shed(s); part.add_child(mi)
		mi.transform = Transform3D(Basis(Vector3.UP, s * 0.5) * Basis(Vector3(0, 0, 1), s * 0.55), Vector3(s * 0.1, -0.05, 0.0)).scaled_local(Vector3.ONE * 0.62)
	return r

## Electronic predator caller: a camo speaker box with a grille and a stubby aerial (in the hand: the remote).
static func _ecaller(remote: bool) -> Node3D:
	var r := Node3D.new()
	var camo := mat(Color(0.3, 0.29, 0.2), 0.8); var black := mat(Color(0.03, 0.03, 0.03), 0.5)
	if remote:
		box(r, Vector3(0.05, 0.1, 0.022), Vector3.ZERO, black)
		box(r, Vector3(0.04, 0.03, 0.002), Vector3(0, 0.028, -0.012), mat(Color(0.2, 0.35, 0.25), 0.2, 0.0))   # screen
		for k in 4: cyl(r, 0.006, 0.006, 0.004, Vector3(-0.012 + (k % 2) * 0.024, -0.01 - (k / 2) * 0.02, -0.012), mat(Color(0.5, 0.5, 0.5), 0.5), "z", 10)
		cyl(r, 0.003, 0.003, 0.05, Vector3(0.018, 0.07, 0), black, "y", 8)
		return r
	box(r, Vector3(0.22, 0.17, 0.12), Vector3(0, 0.085, 0), camo)
	cyl(r, 0.065, 0.065, 0.006, Vector3(0, 0.085, -0.061), black, "z", 28)
	for k in 5: box(r, Vector3(0.12, 0.004, 0.002), Vector3(0, 0.06 + k * 0.012, -0.065), mat(Color(0.12, 0.12, 0.1), 0.6))
	cyl(r, 0.003, 0.003, 0.18, Vector3(0.09, 0.26, 0.03), black, "y", 8)
	return r

static func ecaller_unit() -> Node3D:
	var r := _ecaller(false)
	for mi in r.find_children("*", "MeshInstance3D", true, false): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return r

static func _elk_call() -> Node3D:
	var r := Node3D.new()
	var camo := mat(Color(0.2, 0.22, 0.14), 0.75)
	cyl(r, 0.034, 0.022, 0.36, Vector3(0, 0, -0.1), camo, "z", 20)                         # flared tube
	for k in 5: cyl(r, 0.0235 + k * 0.0024, 0.023 + k * 0.0024, 0.012, Vector3(0, 0, 0.04 - k * 0.07), mat(Color(0.11, 0.13, 0.08), 0.8), "z", 20)
	cyl(r, 0.014, 0.016, 0.05, Vector3(0, 0, 0.1), mat(Color(0.05, 0.05, 0.05), 0.5), "z", 16)   # mouthpiece
	cyl(r, 0.035, 0.035, 0.008, Vector3(0, 0, -0.28), mat(Color(0.05, 0.05, 0.05), 0.5), "z", 20)
	return r

static func _spray() -> Node3D:
	var r := Node3D.new()
	cyl(r, 0.024, 0.024, 0.13, Vector3.ZERO, mat(Color(0.82, 0.84, 0.8), 0.35), "y", 20)
	cyl(r, 0.0245, 0.0245, 0.06, Vector3(0, -0.01, 0), mat(Color(0.2, 0.4, 0.2), 0.6), "y", 20)
	cyl(r, 0.012, 0.012, 0.03, Vector3(0, 0.08, 0), mat(Color(0.1, 0.1, 0.1), 0.5), "y", 12)
	box(r, Vector3(0.02, 0.022, 0.05), Vector3(0, 0.105, -0.01), mat(Color(0.1, 0.1, 0.1), 0.5))
	box(r, Vector3(0.008, 0.03, 0.008), Vector3(0, 0.085, -0.03), mat(Color(0.1, 0.1, 0.1), 0.5), Vector3(-20, 0, 0))
	return r

# ------------------------------------------------------------ binoculars
## 8x42 roof-prism binoculars: rubber-armoured barrels, objective bells, twist-up eyecups, hinge and focus wheel.
static func build_binoculars() -> Node3D:
	var root := Node3D.new()
	var armor := mat(Color(0.075, 0.09, 0.07), 0.92)
	var trim := mat(Color(0.02, 0.02, 0.02), 0.45, 0.3)
	var glass := mat(Color(0.1, 0.2, 0.3), 0.04, 0.9)
	var eyeglass := mat(Color(0.02, 0.03, 0.05), 0.05, 0.9)
	for sx in [-1.0, 1.0]:
		var x: float = sx * 0.033
		cyl(root, 0.0265, 0.0245, 0.05, Vector3(x, 0, -0.058), armor, "z", 28)        # objective bell
		cyl(root, 0.0272, 0.0272, 0.007, Vector3(x, 0, -0.086), trim, "z", 28)        # objective rim
		cyl(root, 0.0225, 0.0225, 0.002, Vector3(x, 0, -0.0885), glass, "z", 28)      # objective lens
		cyl(root, 0.0245, 0.0235, 0.05, Vector3(x, 0, -0.008), armor, "z", 28)        # body
		for k in 3: cyl(root, 0.0252, 0.0252, 0.004, Vector3(x, 0, -0.022 + k * 0.012), trim, "z", 28)   # grip ribs
		cyl(root, 0.0235, 0.0185, 0.02, Vector3(x, 0, 0.027), armor, "z", 28)         # taper to the eyepiece
		cyl(root, 0.0175, 0.0175, 0.016, Vector3(x, 0, 0.045), trim, "z", 28)         # eyepiece
		cyl(root, 0.0195, 0.0205, 0.012, Vector3(x, 0, 0.058), armor, "z", 28)        # eyecup
		cyl(root, 0.012, 0.012, 0.002, Vector3(x, 0, 0.0635), eyeglass, "z", 28)      # ocular lens
	cyl(root, 0.0075, 0.0075, 0.062, Vector3(0, 0.004, -0.012), trim, "z", 16)    # hinge
	cyl(root, 0.0115, 0.0115, 0.018, Vector3(0, 0.013, 0.02), armor, "z", 20)     # focus wheel
	for k in 4: cyl(root, 0.0122, 0.0122, 0.0015, Vector3(0, 0.013, 0.0135 + k * 0.0045), trim, "z", 20)
	for z in [-0.03, 0.0]: box(root, Vector3(0.05, 0.012, 0.016), Vector3(0, 0.003, z), armor)
	return finish(root)


## A small camera with a telephoto lens: body, grip, prism hump, zoom and focus rings, hood.
static func build_camera() -> Node3D:
	var root := Node3D.new()
	var skin := mat(Color(0.045, 0.045, 0.05), 0.8); var trim := mat(Color(0.02, 0.02, 0.02), 0.45, 0.3); var glass := mat(Color(0.12, 0.14, 0.32), 0.03, 0.9)
	box(root, Vector3(0.118, 0.074, 0.038), Vector3(0, -0.006, 0.026), skin)                    # body
	box(root, Vector3(0.026, 0.07, 0.022), Vector3(0.046, -0.008, 0.0), skin)                  # grip
	box(root, Vector3(0.044, 0.024, 0.046), Vector3(-0.004, 0.04, 0.024), skin)                # viewfinder hump
	box(root, Vector3(0.03, 0.02, 0.012), Vector3(-0.004, 0.038, 0.05), trim)                  # eyecup
	box(root, Vector3(0.068, 0.046, 0.002), Vector3(-0.02, -0.01, 0.046), trim)                # screen on the back
	box(root, Vector3(0.061, 0.039, 0.0012), Vector3(-0.02, -0.01, 0.0472), mat(Color(0.1, 0.14, 0.17), 0.08, 0.5))
	cyl(root, 0.0105, 0.0105, 0.004, Vector3(0.036, -0.014, 0.046), trim, "z", 24); cyl(root, 0.004, 0.004, 0.005, Vector3(0.036, -0.014, 0.0465), skin, "z", 16)         # the wheel, and buttons round it
	for p in [Vector2(0.03, 0.012), Vector2(0.043, 0.012), Vector2(0.03, -0.034), Vector2(0.043, -0.034)]: cyl(root, 0.0032, 0.0032, 0.004, Vector3(p.x, p.y, 0.046), trim, "z", 12)
	box(root, Vector3(0.0025, 0.0025, 0.002), Vector3(0.05, 0.021, 0.046), mat(Color(0.9, 0.25, 0.1), 0.4))
	cyl(root, 0.0065, 0.0065, 0.008, Vector3(0.046, 0.034, 0.008), mat(Color(0.5, 0.5, 0.52), 0.3, 0.8), "y", 16)       # shutter button
	cyl(root, 0.0125, 0.0125, 0.01, Vector3(0.034, 0.035, 0.03), trim, "y", 20)                # mode dial
	cyl(root, 0.031, 0.031, 0.012, Vector3(-0.008, -0.004, 0.0), trim, "z", 32)                # mount
	cyl(root, 0.029, 0.03, 0.06, Vector3(-0.008, -0.004, -0.034), skin, "z", 32)               # lens barrel
	for k in 6: cyl(root, 0.0312, 0.0312, 0.0035, Vector3(-0.008, -0.004, -0.024 - k * 0.0065), trim, "z", 32)       # zoom ring
	cyl(root, 0.034, 0.03, 0.03, Vector3(-0.008, -0.004, -0.078), skin, "z", 32)               # front barrel
	cyl(root, 0.0352, 0.0352, 0.004, Vector3(-0.008, -0.004, -0.092), mat(Color(0.75, 0.38, 0.06), 0.5), "z", 32)      # ring
	cyl(root, 0.0385, 0.0355, 0.03, Vector3(-0.008, -0.004, -0.108), trim, "z", 32)            # hood
	cyl(root, 0.031, 0.031, 0.002, Vector3(-0.008, -0.004, -0.1235), glass, "z", 32)           # front glass
	return finish(root)

# ------------------------------------------------------------ scanned / modelled weapons (Sketchfab, see CREDITS.md)
const SK := "res://assets/sketchfab/"
## v0.10 guns (tools/build_guns_glb.py): muzzle toward -Z, origin on the grip. Lifted so the sight line (scope centre,
## or the open sights' front blade) is on y = 0, with the grip SIGHT_AHEAD in front of the eye.
const SIGHT_H := {"ar15": 0.1451, "r700": 0.0372, "lever": 0.0734, "muzzle": 0.044, "xbow": 0.0568}
const SIGHT_AHEAD := {"ar15": 0.3, "r700": 0.33, "lever": 0.3, "muzzle": 0.27, "xbow": 0.32}
## Open sights: the notch and the blade are at different heights, so the gun is tipped until the line through them
## is level. [rear sight (forward of the grip, height), front blade (forward, height)]
const OPEN_SIGHTS := {"muzzle": [Vector2(0.21, 0.064), Vector2(0.86, 0.0327)]}
static func _gun(n: String) -> Node3D:
	var r := Node3D.new(); var m: Node3D = load(SK + n + ".glb").instantiate()
	if OPEN_SIGHTS.has(n):
		var rs: Vector2 = OPEN_SIGHTS[n][0]; var fs: Vector2 = OPEN_SIGHTS[n][1]
		m.rotation.x = atan2(rs.y - fs.y, fs.x - rs.x)                # muzzle up a touch
		var notch := m.transform.basis * Vector3(0, rs.y, -rs.x)
		m.position = Vector3(0, -notch.y, -SIGHT_AHEAD[n])
	else:
		m.position = Vector3(0, -SIGHT_H[n], -SIGHT_AHEAD[n])
	if LEVEL.has(n):         # models that were built leaning over: stood upright about the scope
		var rot := Basis.from_euler(LEVEL[n][0] * (PI / 180.0)); var sc: Vector3 = LEVEL[n][1]
		m.transform = Transform3D(rot, Vector3(0, 0, sc.z) - rot * sc) * m.transform
	r.add_child(m)
	match n:
		"r700":
			# the model's bolt stands open with a case in the air: closed here, and free to move
			var body: MeshInstance3D = m.find_child("Object_2", true, false)
			var bolt := split(r, body, "bolt", func(b: AABB): return b.position.z > -0.36 and b.end.z < -0.115 and b.position.y > -0.07 and b.size.z > 0.016 and b.size.z < 0.19)
			var rounds: MeshInstance3D = m.find_child("Object_3", true, false)
			var flying := split(r, rounds, "case", func(b: AABB): return b.position.x > 0.025)
			if flying: flying.visible = false
			if bolt: bolt_rest(r, bolt)
		"ar15":
			part(r, "mag", m.find_child("magazine_ar 15 2_0", true, false)); part(r, "carrier", m.find_child("bolt carrier_ar15 1_0", true, false))
			part(r, "handle", m.find_child("ar15_005_ar15 1_0", true, false))
		"lever":
			part(r, "lever", m.find_child("lever_low_lambert4_0", true, false)); part(r, "hammer", m.find_child("hammer_low_lambert4_0", true, false))
		"muzzle":
			part(r, "rod", m.find_child("PlainsRifle_RammindRod_PlainsRifle_0", true, false)); part(r, "hammer", m.find_child("PlainsRifle_Hammer_PlainsRifle_0", true, false))
		"xbow":
			var arrow := Node3D.new(); r.add_child(arrow); arrow.set_meta("arrow", true)
			cyl(arrow, 0.0035, 0.0035, 0.4, Vector3(0, 0, 0), mat(Color(0.07, 0.07, 0.07), 0.4, 0.2), "z", 8)
			cyl(arrow, 0.0005, 0.011, 0.04, Vector3(0, 0, -0.22), mat(Color(0.6, 0.62, 0.65), 0.25, 1.0), "z", 3)
			for k in 3: box(arrow, Vector3(0.0008, 0.018, 0.05), Vector3(0, 0, 0.16), mat(Color(0.95, 0.5, 0.1) if k == 0 else Color(0.95, 0.95, 0.9), 0.7), Vector3(0, 0, k * 120.0))
			for mi in arrow.find_children("*", "MeshInstance3D", true, false): mi.set_meta("prop", true)
			arrow.position = Vector3(0, -0.047, -0.62); r.set_meta("bolt_arrow", arrow)
	return r

## Degrees to stand a leaning model upright, and the scope's middle it is turned about (moved onto the sight line).
const LEVEL := {"lever": [Vector3(0, 0, -31.0), Vector3(-0.045, 0, -0.33)], "r700": [Vector3(5.3, 1.3, -12.3), Vector3(-0.0135, 0.005, -0.36)]}

# ------------------------------------------------------------ parts that move (bolts, pumps, levers, magazines)
## Registers a node as a moving part: set_part() then moves it in the model's own space.
static func part(root: Node3D, name: String, node: Node3D) -> void:
	if node == null: return
	var parts: Dictionary = root.get_meta("parts", {})
	var rel := _chain(node.get_parent(), root)
	parts[name] = [node, rel, node.transform, rel.affine_inverse()]
	root.set_meta("parts", parts)

static func set_part(root: Node3D, name: String, x: Transform3D) -> void:
	var parts: Dictionary = root.get_meta("parts", {})
	if not parts.has(name): return
	var p: Array = parts[name]
	(p[0] as Node3D).transform = p[3] * x * p[1] * p[2]

## Re-bases a part on where it has just been moved to.
static func rebase_part(root: Node3D, name: String) -> void:
	var p: Array = root.get_meta("parts")[name]
	p[2] = (p[0] as Node3D).transform

static var _split_cache := {}
## Cuts the connected pieces of a mesh whose box (in the model's space) passes `pick` into a part of their own.
static func split(root: Node3D, mi: MeshInstance3D, name: String, pick: Callable) -> MeshInstance3D:
	if mi == null: return null
	var key := mi.mesh.resource_path + "|" + mi.name + "|" + name
	if not _split_cache.has(key):
		var a := mi.mesh.surface_get_arrays(0); var v: PackedVector3Array = a[0]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var x := _chain(mi, root)
		var q := 30000.0 / mi.mesh.get_aabb().get_longest_axis_size()
		var seen := {}; var par := PackedInt32Array(); par.resize(v.size())
		for i in v.size():
			var h := Vector3i((v[i] * q).round()); par[i] = seen.get(h, i); seen[h] = par[i]
		for t in range(0, ix.size(), 3):
			var r0 := _root_of(par, ix[t])
			for k in [1, 2]:
				var r1 := _root_of(par, ix[t + k])
				if r1 != r0: par[r1] = r0
		var boxes := {}
		for i in v.size():
			var r := _root_of(par, i); var p := x * v[i]
			boxes[r] = (boxes[r] as AABB).expand(p) if boxes.has(r) else AABB(p, Vector3.ZERO)
		var take := {}
		for r in boxes: take[r] = pick.call(boxes[r])
		var yes := PackedInt32Array(); var no := PackedInt32Array()
		for t in range(0, ix.size(), 3):
			var dst := yes if take[_root_of(par, ix[t])] else no
			dst.append(ix[t]); dst.append(ix[t + 1]); dst.append(ix[t + 2])
			if take[_root_of(par, ix[t])]: yes = dst
			else: no = dst
		var out := []
		for list in [yes, no]:
			var mesh := ArrayMesh.new()
			if list.size():
				var b := a.duplicate(); b[Mesh.ARRAY_INDEX] = list
				var st := SurfaceTool.new(); st.create_from_arrays(b, Mesh.PRIMITIVE_TRIANGLES)       # drop the vertices it doesn't use
				st.deindex(); st.index(); mesh = st.commit()
				mesh.surface_set_material(0, mi.mesh.surface_get_material(0))
			out.append(mesh)
		_split_cache[key] = out
	var got: Array = _split_cache[key]
	if got[0].get_surface_count() == 0: return null
	var n := MeshInstance3D.new(); n.name = name; n.mesh = got[0]; n.material_override = mi.material_override
	if mi.get_surface_override_material(0): n.set_surface_override_material(0, mi.get_surface_override_material(0))
	mi.mesh = got[1]
	mi.get_parent().add_child(n); n.transform = mi.transform
	part(root, name, n)
	return n

static func _root_of(par: PackedInt32Array, i: int) -> int:
	while par[i] != i: i = par[i]
	return i

## Turned about a line along the barrel (x, y), then slid along it: a rotary bolt.
static func bolt_x(axis: Vector2, deg: float, back: float) -> Transform3D:
	var c := Vector3(axis.x, axis.y, 0); var b := Basis(Vector3(0, 0, 1), deg_to_rad(deg))
	return Transform3D(b, c - b * c + Vector3(0, 0, back))

const R700_AXIS := Vector2(0.005, -0.0445)
static func bolt_rest(root: Node3D, bolt: MeshInstance3D) -> void:
	set_part(root, "bolt", bolt_x(R700_AXIS, -80.0, -0.066)); rebase_part(root, "bolt")

## Recolours a gun (variants that share a model: a lighter or browner stock).
static func tint(root: Node3D, c: Color) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for si in mi.mesh.get_surface_count():
			var m = mi.get_active_material(si)
			if m is BaseMaterial3D:
				m = m.duplicate(); m.albedo_color = m.albedo_color * c; mi.set_surface_override_material(si, m)

static func _has(n: String) -> bool:
	return ResourceLoader.exists(SK + n + ".glb")

## Remington 870: model lies along +X (muzzle at +X). Turned to point down -Z with the sight line on y = 0.
static func _shotgun_real() -> Node3D:
	var r := Node3D.new(); var m: Node3D = load(SK + "shotgun.glb").instantiate()
	m.rotation_degrees.y = 90.0; m.position = Vector3(0, -0.136, -0.2)
	r.add_child(m)
	split(r, m.find_child("Remington870_Material_0", true, false), "pump", func(b: AABB):
		return (b.position.z < -0.5 and b.end.z > -0.4 and b.end.z < -0.3 and b.size.x > 0.04) or (b.size.z > 0.3 and b.size.z < 0.33 and b.size.x < 0.012))
	return r

## .357 revolver: 2 units long with the muzzle at -X. Scaled to a 24 cm gun, sights on y = 0.
static func _revolver_real() -> Node3D:
	var r := Node3D.new(); var m: Node3D = load(SK + "revolver.glb").instantiate()
	m.scale = Vector3.ONE * 0.12; m.rotation_degrees.y = -90.0; m.position = Vector3(0, -0.047, -0.03)
	r.add_child(m)
	split(r, m.find_child("defaultMaterial", true, false), "cylinder", func(b: AABB):        # the cylinder with its crane and ejector rod
		return b.position.z > -0.112 and b.end.z < 0.004 and b.position.y > -0.056 and b.end.y < -0.01 and b.size.x < 0.041 and (b.size.x > 0.03 or b.position.z < -0.05 or b.size.z < 0.004))
	return r

static func _chain(node: Node, top: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var n := node
	while n != top and n is Node3D:
		t = (n as Node3D).transform * t; n = n.get_parent()
	return t

static func _string_and_arrow(r: Node3D, tips: Array, rest: float, pull: float, nock_y: float, sm: Material) -> void:
	var strings := []
	for k in 2: strings.append(cyl(r, 0.0011, 0.0011, 1.0, Vector3.ZERO, sm, "y", 6))
	var arrow := Node3D.new(); r.add_child(arrow)
	cyl(arrow, 0.0036, 0.0036, 0.74, Vector3(0, 0, -0.37), mat(Color(0.06, 0.06, 0.06), 0.4, 0.2), "z", 8)
	cyl(arrow, 0.0005, 0.013, 0.045, Vector3(0, 0, -0.76), mat(Color(0.6, 0.62, 0.65), 0.25, 1.0), "z", 3)
	for k in 3:
		var v := box(arrow, Vector3(0.0008, 0.014, 0.06), Vector3(0, 0, -0.05), mat(Color(0.95, 0.5, 0.1) if k == 0 else Color(0.95, 0.95, 0.9), 0.7))
		v.rotation_degrees.z = k * 120.0; v.position = Vector3(-sin(k * TAU / 3.0) * 0.009, cos(k * TAU / 3.0) * 0.009, -0.05)
	r.set_meta("tips", tips); r.set_meta("strings", strings); r.set_meta("arrow", arrow)
	r.set_meta("rest", rest); r.set_meta("pull", pull); r.set_meta("nock_y", nock_y)

## Compound bow: parts are in centimetres, upright along Y with the string toward -Z. Turned so the string
## faces the archer; its own string is hidden and replaced by one that draws.
static func _compound_real() -> Node3D:
	var r := Node3D.new(); var m: Node3D = load(SK + "compound.glb").instantiate(); r.add_child(m)
	var grip: Node = m.find_child("Grip_Low_blinn1_0", true, false)
	var t := _chain(grip, m)
	var s := 0.0064; var anchor := Vector3(-1.9, 1.0, 9.0)        # arrow shelf, just above the grip
	var mt := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * s), Vector3.ZERO); mt.origin = -(mt.basis * anchor)
	m.transform = mt * t.affine_inverse()
	var own: Node = m.find_child("String_Low_blinn1_0", true, false)
	if own: own.visible = false
	var tips := [mt * Vector3(-1.9, 69.3, -19.5), mt * Vector3(-1.9, -65.8, -20.7)]
	_string_and_arrow(r, tips, (mt * Vector3(-1.9, 1.0, -21.0)).z, 0.5, 0.0, mat(Color(0.08, 0.08, 0.08), 0.6))
	set_draw(r, 0.0, true)
	return r

## Recurve bow: a rigged model lying along X with the string toward -Z. Stood upright; the string bone is
## pulled back to draw.
static func _recurve_real() -> Node3D:
	var r := Node3D.new(); var m: Node3D = load(SK + "recurve.glb").instantiate(); r.add_child(m)
	var s := 1.3; var grip := Vector3(0.3166, 0.0705, -0.033)
	var b := Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)).scaled(Vector3.ONE * s)
	m.transform = Transform3D(b, -(b * grip))
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	for mi in m.find_children("*", "MeshInstance3D", true, false): mi.extra_cull_margin = 4.0
	var rel := _chain(sk, r)
	r.set_meta("skel", sk); r.set_meta("bone", sk.find_bone("String_35")); r.set_meta("skel_inv", rel.basis.inverse())
	var arrow := Node3D.new(); r.add_child(arrow)
	cyl(arrow, 0.0042, 0.0042, 0.74, Vector3(0, 0, -0.37), wood(Color(0.8, 0.65, 0.45)), "z", 8)
	cyl(arrow, 0.0005, 0.013, 0.045, Vector3(0, 0, -0.76), mat(Color(0.6, 0.62, 0.65), 0.25, 1.0), "z", 3)
	for k in 3:
		var v := box(arrow, Vector3(0.0008, 0.016, 0.07), Vector3.ZERO, mat(Color(0.75, 0.15, 0.1) if k == 0 else Color(0.9, 0.9, 0.85), 0.8))
		v.rotation_degrees.z = k * 120.0; v.position = Vector3(-sin(k * TAU / 3.0) * 0.01, cos(k * TAU / 3.0) * 0.01, -0.05)
	r.set_meta("arrow", arrow); r.set_meta("rest", (m.transform * Vector3(0.3166, 0.0705, -0.169)).z); r.set_meta("pull", 0.52); r.set_meta("nock_y", 0.03)
	set_draw(r, 0.0, true)
	return r

static func _turkey_call() -> Node3D:
	var r := Node3D.new()
	cyl(r, 0.024, 0.021, 0.16, Vector3(0, 0, -0.02), mat(Color(0.1, 0.1, 0.09), 0.85), "z", 20)        # rubber bellows tube
	for k in 6: cyl(r, 0.0255, 0.0255, 0.008, Vector3(0, 0, -0.085 + k * 0.024), mat(Color(0.05, 0.05, 0.05), 0.9), "z", 20)
	cyl(r, 0.027, 0.027, 0.03, Vector3(0, 0, 0.075), mat(Color(0.35, 0.22, 0.12), 0.6), "z", 20)
	return r
