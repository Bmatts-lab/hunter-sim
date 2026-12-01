extends Node3D
class_name FPArms
## The hunter's own arms: gloved hands and jacket sleeves in first person, made from the same model other players see
## (assets/characters/steve). Each arm is its own small skeleton. The hands are placed on grips described in
## FPGrips, in the held model's own space, and the fingers are closed until they touch the model (worked out once per
## grip with ray tests and remembered). The elbow follows with two-bone IK from a shoulder beside the camera.

const FINGERS := ["Thumb", "Index", "Middle", "Ring", "Pinky"]
const B := "mixamorig_"
const PALM_AHEAD := 0.078         # palm centre: ahead of the wrist along the hand ...
const PALM_THICK := 0.020         # ... and below the hand bones (glove included)
const SKIN := 0.0085              # finger radius, glove included
const SHOULDER := Vector3(0.19, -0.25, 0.1)

class Arm:
	var side := 1.0               # +1 right, -1 left
	var sk: Skeleton3D
	var hand := 0; var fore := 0; var upper := 0
	var fingers := []             # per finger: three bone indices
	var tips := []                # per finger: tip position in the last bone's space
	var frame := Basis()          # rest hand frame (thumb side, fingers, palm normal) in skeleton space
	var wrist := Vector3.ZERO     # rest wrist
	var rest := []                # rest global transforms
	var l1 := 0.25; var l2 := 0.24
	var cur := Transform3D()      # hand now (palm frame: origin at the palm's surface), in held-model space
	var curl := []                # 15 angles
	var from := Transform3D(); var from_curl := []; var blend := 1.0
	var on := false
	var last_pole := Vector3.DOWN
	## Hand bone transform for a palm frame, both in the same space.
	func hand_for(palm: Transform3D) -> Transform3D:
		var r := palm.basis * frame.inverse()
		var w := palm.origin - palm.basis * Vector3(0, PALM_AHEAD, PALM_THICK)
		return Transform3D(r * (rest[hand] as Transform3D).basis, w)

static var _meshes := {}          # shared extracted meshes, built once
var arms := []                    # [left, right]
var props := {}                   # cartridge, shell, bolt ... shown in a hand
var _state := ""
var _model: Node3D
var _solved := {}

static func warm_up() -> void:
	_extract()

## Cuts both arms out of the hunter model: meshes in metres in the T-pose, plus bone rests.
static func _extract() -> void:
	if _meshes.size(): return
	var m: Node3D = load("res://assets/characters/steve/hunter.glb").instantiate()
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	var to_m := ViewModels._chain(sk, m)
	for s in ["Left", "Right"]:
		var names := [B + s + "Arm", B + s + "ForeArm", B + s + "Hand"]
		var tips := []
		for f in FINGERS:
			for k in [1, 2, 3]: names.append(B + s + "Hand" + f + str(k))
			tips.append((to_m * sk.get_bone_global_rest(sk.find_bone(B + s + "Hand" + f + "4"))).origin)
		var rests := []
		for n in names:
			var g := to_m * sk.get_bone_global_rest(sk.find_bone(n))
			rests.append(Transform3D(g.basis.orthonormalized(), g.origin))
		var surfs := []
		for mn in ["Ch49_body1", "Ch49_body2"]:
			var mi: MeshInstance3D = m.find_child(mn, true, false)
			var a := mi.mesh.surface_get_arrays(0)
			var v: PackedVector3Array = a[0]; var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]; var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := bo.size() / v.size()
			var local := PackedInt32Array(); local.resize(mi.skin.get_bind_count()); local.fill(-1)
			var sk_of := []
			for q in mi.skin.get_bind_count():
				var bn: String = mi.skin.get_bind_name(q)
				if bn == "": bn = sk.get_bone_name(mi.skin.get_bind_bone(q))
				local[q] = names.find(bn)
				sk_of.append(to_m * sk.get_bone_global_rest(sk.find_bone(bn)) * mi.skin.get_bind_pose(q))
			var keep := PackedByteArray(); keep.resize(v.size())
			var remap := PackedInt32Array(); remap.resize(v.size()); remap.fill(-1)
			for i in v.size():
				var sum := 0.0
				for k in per: if local[bo[i * per + k]] >= 0: sum += w[i * per + k]
				keep[i] = 1 if sum > 0.5 else 0
			var out := {"v": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(), "uv": PackedVector2Array(), "b": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array()}
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for t in range(0, ix.size(), 3):
				if not (keep[ix[t]] and keep[ix[t + 1]] and keep[ix[t + 2]]): continue
				for q in 3:
					var i := ix[t + q]
					if remap[i] < 0:
						remap[i] = out.v.size()
						var x: Transform3D = sk_of[bo[i * per]]
						var nrm: Vector3 = (x.basis * (a[1] as PackedVector3Array)[i]).normalized()
						out.v.append(x * v[i] + nrm * (0.0012 if mn == "Ch49_body1" else 0.0)); out.n.append(nrm)
						var tg: PackedFloat32Array = a[2]
						var tv := (x.basis * Vector3(tg[i * 4], tg[i * 4 + 1], tg[i * 4 + 2])).normalized()
						out.t.append_array([tv.x, tv.y, tv.z, tg[i * 4 + 3]]); out.uv.append((a[Mesh.ARRAY_TEX_UV] as PackedVector2Array)[i])
						for k in 4:
							var lb: int = local[bo[i * per + k]] if k < per else 0
							out.b.append(maxi(lb, 0)); out.w.append(w[i * per + k] if k < per else 0.0)      # chest and shoulder weights go to the upper arm
					out.i.append(remap[i])
			var arr := []; arr.resize(Mesh.ARRAY_MAX)
			arr[0] = out.v; arr[1] = out.n; arr[2] = out.t; arr[Mesh.ARRAY_TEX_UV] = out.uv; arr[Mesh.ARRAY_BONES] = out.b; arr[Mesh.ARRAY_WEIGHTS] = out.w; arr[Mesh.ARRAY_INDEX] = out.i
			var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var src: BaseMaterial3D = mi.mesh.surface_get_material(0)
			var mat: BaseMaterial3D = src.duplicate()
			if mn == "Ch49_body1":     # gloves: dark leather, keeping the hand's own creases
				mat = StandardMaterial3D.new(); mat.albedo_color = Color(0.25, 0.23, 0.185); mat.roughness = 0.7; mat.metallic_specular = 0.3
				mat.normal_enabled = true; mat.normal_texture = src.normal_texture; mat.normal_scale = 0.8
				mat.detail_enabled = false
				var nt := NoiseTexture2D.new(); nt.width = 128; nt.height = 128; nt.seamless = true
				var fn := FastNoiseLite.new(); fn.frequency = 0.09; nt.noise = fn
				var gr := Gradient.new(); gr.set_color(0, Color(0.72, 0.72, 0.72)); gr.set_color(1, Color(1.15, 1.1, 1.05)); nt.color_ramp = gr
				mat.albedo_texture = nt; mat.uv1_scale = Vector3(1, 1, 1)
			else: mat.albedo_color = Color(0.62, 0.66, 0.5)            # olive drab sleeves
			mat.cull_mode = BaseMaterial3D.CULL_BACK
			mesh.surface_set_material(0, mat)
			surfs.append(mesh)
		_meshes[s] = {"surfs": surfs, "names": names, "rests": rests, "tips": tips}
	m.free()

func _ready() -> void:
	_extract()
	for s in ["Left", "Right"]:
		var d: Dictionary = _meshes[s]
		var a := Arm.new(); a.side = -1.0 if s == "Left" else 1.0
		a.sk = Skeleton3D.new(); add_child(a.sk)
		a.rest = d.rests
		var skin := Skin.new()
		for i in d.names.size():
			a.sk.add_bone(d.names[i])
			var parent := -1
			if i >= 3: parent = 2 if (i - 3) % 3 == 0 else i - 1          # arm, forearm and hand stand alone; fingers hang on the hand
			if parent >= 0: a.sk.set_bone_parent(i, parent)
			a.sk.set_bone_rest(i, (d.rests[parent] as Transform3D).affine_inverse() * d.rests[i] if parent >= 0 else d.rests[i])
			skin.add_named_bind(d.names[i], (d.rests[i] as Transform3D).affine_inverse())
		a.sk.reset_bone_poses()
		a.upper = 0; a.fore = 1; a.hand = 2
		for f in 5:
			a.fingers.append([3 + f * 3, 4 + f * 3, 5 + f * 3])
			a.tips.append((d.rests[5 + f * 3] as Transform3D).affine_inverse() * d.tips[f])
		a.l1 = d.rests[0].origin.distance_to(d.rests[1].origin); a.l2 = d.rests[1].origin.distance_to(d.rests[2].origin)
		a.wrist = d.rests[2].origin
		var f_dir: Vector3 = (d.rests[3 + 6].origin - a.wrist).normalized()
		var t_dir: Vector3 = d.rests[3 + 3].origin - d.rests[3 + 12].origin; t_dir = (t_dir - f_dir * t_dir.dot(f_dir)).normalized()
		var n_dir: Vector3 = t_dir.cross(f_dir) * a.side
		a.frame = Basis(t_dir * a.side, f_dir, n_dir)                   # columns kept right-handed for both hands
		a.curl.resize(15); a.curl.fill(20.0)
		for mesh in d.surfs:
			var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.skin = skin; a.sk.add_child(mi); mi.skeleton = NodePath("..")
			mi.layers = 2; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
		arms.append(a)
	_build_props()

func _build_props() -> void:
	var brass := ViewModels.mat(Color(0.8, 0.6, 0.25), 0.3, 0.9); var copper := ViewModels.mat(Color(0.7, 0.36, 0.2), 0.35, 0.9)
	for n in ["cartridge", "shell", "charge", "bolt", "arrow"]:
		var r := Node3D.new(); add_child(r); props[n] = r; r.visible = false
		match n:
			"cartridge":
				ViewModels.cyl(r, 0.0058, 0.006, 0.048, Vector3(0, 0, 0.01), brass, "z", 12); ViewModels.cyl(r, 0.001, 0.0042, 0.024, Vector3(0, 0, -0.026), copper, "z", 12)
			"shell":
				ViewModels.cyl(r, 0.0103, 0.0103, 0.05, Vector3(0, 0, -0.008), ViewModels.mat(Color(0.62, 0.06, 0.05), 0.5), "z", 14); ViewModels.cyl(r, 0.0107, 0.0107, 0.014, Vector3(0, 0, 0.024), brass, "z", 14)
			"charge":
				ViewModels.cyl(r, 0.007, 0.007, 0.07, Vector3(0, 0, 0), brass, "z", 12)
			_:
				var len := 0.4 if n == "bolt" else 0.74
				ViewModels.cyl(r, 0.0036, 0.0036, len, Vector3(0, 0, -len * 0.5 + 0.03), ViewModels.mat(Color(0.06, 0.06, 0.06), 0.4, 0.2), "z", 8)
				ViewModels.cyl(r, 0.0005, 0.012, 0.045, Vector3(0, 0, -len + 0.01), ViewModels.mat(Color(0.6, 0.62, 0.65), 0.25, 1.0), "z", 3)
				for k in 3: ViewModels.box(r, Vector3(0.0008, 0.02, 0.06), Vector3(0, 0, -0.02), ViewModels.mat(Color(0.95, 0.5, 0.1) if k == 0 else Color(0.95, 0.95, 0.9), 0.7), Vector3(0, 0, k * 120.0))
		ViewModels.finish(r)

## Shows one thing between a hand's fingers (or nothing), lying along the weapon's barrel.
func hold_prop(what: String, hand: int) -> void:
	for n in props: props[n].visible = n == what
	if what == "": return
	var a: Arm = arms[hand]
	if not a.on: props[what].visible = false; return
	var tip := a.sk.get_bone_global_pose(a.fingers[1][2]) * (a.tips[1] as Vector3)
	var th := a.sk.get_bone_global_pose(a.fingers[0][2]) * (a.tips[0] as Vector3)
	props[what].transform = Transform3D(_model.transform.basis.orthonormalized(), (tip + th) * 0.5)

## Palm frame from a grip: where the palm touches, which way the fingers point, which way the palm faces.
static func palm_frame(side: float, p: Vector3, fingers: Vector3, normal: Vector3) -> Transform3D:
	var f := fingers.normalized(); var n := (normal - f * normal.dot(f)).normalized()
	var t := f.cross(n)                           # right-handed (x, y = fingers, z = palm normal)
	return Transform3D(Basis(t, f, n), p)

# ------------------------------------------------------------ closing the hand on the model
class Solid:
	var tri := []                 # [TriangleMesh, to-mesh transform]
	func hit(a: Vector3, b: Vector3) -> bool:
		for t in tri:
			if not (t[0] as TriangleMesh).intersect_segment(t[1] * a, t[1] * b).is_empty(): return true
		return false
	func cast(a: Vector3, b: Vector3):
		var best = null; var bd := 1e9
		for t in tri:
			var r: Dictionary = (t[0] as TriangleMesh).intersect_segment(t[1] * a, t[1] * b)
			if r.is_empty(): continue
			var p: Vector3 = (t[1] as Transform3D).affine_inverse() * (r.position as Vector3)
			if p.distance_to(a) < bd: bd = p.distance_to(a); best = p
		return best

static func solid_of(model: Node3D, near: Vector3) -> Solid:
	var s := Solid.new()
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.has_meta("prop"): continue
		var x := ViewModels._chain(mi, model)
		if not (x * mi.mesh.get_aabb()).grow(0.16).has_point(near): continue
		var tm := mi.mesh.generate_triangle_mesh()
		if tm: s.tri.append([tm, x.affine_inverse()])
	return s

## Global rest rotation of a finger joint turned by `deg` toward the palm (chain built up joint by joint).
func _finger_points(a: Arm, f: int, angles: Array, hand_x: Transform3D) -> Array:
	var pts := []
	var g := hand_x
	var parent := a.hand
	for k in 3:
		var bi: int = a.fingers[f][k]
		var l := _joint_local(a, parent, bi, f, angles[k], k)
		g = g * l
		pts.append(g)
		parent = bi
	pts.append(g * (a.tips[f] as Vector3))
	return pts

func _joint_local(a: Arm, parent: int, bi: int, f: int, deg: float, k: int) -> Transform3D:
	var rp: Transform3D = a.rest[parent]; var rb: Transform3D = a.rest[bi]
	var dir := (_next_rest(a, f, k) - rb.origin).normalized()
	var n: Vector3 = a.frame.z
	var axis: Vector3
	if f == 0:             # the thumb folds across the palm, toward the fingers' side
		axis = dir.cross((n * 0.8 - a.frame.x * a.side * 0.6).normalized()).normalized()
	else: axis = dir.cross(n).normalized()
	var r := Basis(axis, deg_to_rad(deg)) * rb.basis
	return Transform3D(rp.basis.inverse() * r, rp.basis.inverse() * (rb.origin - rp.origin))

func _next_rest(a: Arm, f: int, k: int) -> Vector3:
	return a.rest[a.fingers[f][k + 1]].origin if k < 2 else a.rest[a.fingers[f][2]] * (a.tips[f] as Vector3)

## Solves one grip: pushes the palm onto the model, then curls each finger until it touches.
func solve(a: Arm, model: Node3D, g: Dictionary, part_x: Transform3D) -> Dictionary:
	var palm := palm_frame(a.side, g.p, g.f, g.n)
	var curl: Array = (g.get("curl", [])).duplicate()
	if g.get("free", false): return {"palm": palm, "curl": _expand(curl)}
	var solid := solid_of(model, g.p)
	if g.get("fit", true):
		var h = solid.cast(palm.origin - palm.basis.z * 0.07, palm.origin + palm.basis.z * 0.05)
		if h != null: palm.origin = h
	var hx := a.hand_for(palm)
	var out := []
	for f in 5:
		var mx: Array = [50.0, 55.0, 60.0] if f == 0 else [85.0, 95.0, 70.0]
		var want: Array = curl[f] if f < curl.size() and curl[f] != null else []
		if want.size() == 3: out.append_array(want); continue
		var ang := [-12.0 if f == 0 else 0.0, 0.0 if f == 0 else 8.0, 0.0 if f == 0 else 5.0]
		for k in 3:
			var start: float = ang[k]
			while ang[k] < mx[k]:
				var try := ang.duplicate(); try[k] = minf(ang[k] + 4.0, mx[k])
				var pts := _finger_points(a, f, try, hx)
				var touch := false
				for j in range(k, 3):
					var p0: Vector3 = pts[j].origin; var p1: Vector3 = pts[j + 1].origin if j < 2 else pts[3]
					var d := (p1 - p0).normalized()
					var pn: Vector3 = (hx.basis * (a.rest[a.hand] as Transform3D).basis.inverse() * a.frame.z)
					pn = (pn - d * pn.dot(d)); pn = pn.normalized() if pn.length() > 0.15 else Vector3.ZERO
					if k < j and j == 2 and ang[k] > 40.0: continue
					if solid.hit(p0 + pn * SKIN, p1 + pn * SKIN) or solid.hit(p0, p1): touch = true; break
				if touch: break
				ang = try
		# nothing to hold: relax instead of making a fist
		if f > 0 and ang[0] >= 85.0: ang = [70.0, 80.0, 45.0]
		out.append_array(ang)
	return {"palm": palm, "curl": out}

func _expand(c: Array) -> Array:
	var out := []
	for f in 5:
		var w: Array = c[f] if f < c.size() else [35.0, 40.0, 25.0]
		out.append_array(w)
	return out

func grip(a: Arm, model: Node3D, kind: String, name: String) -> Dictionary:
	var key := "%s|%s|%d" % [kind, name, int(a.side)]
	if not _solved.has(key): _solved[key] = solve(a, model, FPGrips.GRIPS[kind][name], Transform3D())
	return _solved[key]

# ------------------------------------------------------------ every frame
## `want`: for each arm (0 left, 1 right) an array of [grip name, weight, part transform] or null to hide that arm.
## `state` names what is going on; when it changes the hands ease over instead of jumping.
func pose(model: Node3D, kind: String, state: String, want: Array, dt: float) -> void:
	var changed := model != _model or state != _state
	var fresh := model != _model
	_model = model; _state = state
	for i in 2:
		var a: Arm = arms[i]
		var w = want[i]
		a.sk.visible = w != null
		if w == null: a.on = false; continue
		var palm := Transform3D(); var curl := []; var first := true; var sum := 0.0
		for e in w:
			if e[1] <= 0.0: continue
			var g := grip(a, model, kind, e[0])
			var p: Transform3D = e[2] * g.palm
			if FPGrips.GRIPS[kind][e[0]].get("body", false): p = model.transform.affine_inverse() * g.palm        # a place on the hunter (a pocket), not on the gun
			sum += e[1]
			if first: palm = p; curl = g.curl.duplicate(); first = false
			else:
				var t: float = e[1] / sum
				palm = palm.interpolate_with(p, t)
				for q in 15: curl[q] = lerpf(curl[q], g.curl[q], t)
		if fresh or not a.on: a.blend = 1.0
		elif changed: a.from = a.cur; a.from_curl = a.curl.duplicate(); a.blend = 0.0
		a.on = true
		if a.blend < 1.0:
			a.blend = minf(1.0, a.blend + dt / 0.16)
			var t := a.blend * a.blend * (3.0 - 2.0 * a.blend)
			palm = a.from.interpolate_with(palm, t)
			for q in 15: curl[q] = lerpf(a.from_curl[q], curl[q], t)
		a.cur = palm; a.curl = curl
		_apply(a, model.transform * palm)

func _apply(a: Arm, palm: Transform3D) -> void:
	palm.basis = palm.basis.orthonormalized()
	var hx := a.hand_for(palm)
	# shoulder beside the camera; it comes forward when the hand is out of reach
	var sh := Vector3(SHOULDER.x * a.side, SHOULDER.y, SHOULDER.z)
	var to := hx.origin - sh; var reach := a.l1 + a.l2
	if to.length() > reach * 0.97: sh = hx.origin - to.normalized() * reach * 0.97; to = hx.origin - sh
	elif to.length() < 0.36: sh += Vector3(0, -0.35, 1.0).normalized() * (0.36 - to.length()) * 1.4; to = hx.origin - sh      # held close: the shoulder drops back
	var d := maxf(to.length(), 0.08); var dir := to.normalized()
	var x := clampf((a.l1 * a.l1 + d * d - a.l2 * a.l2) / (2.0 * d), -a.l1, a.l1)
	var hgt := sqrt(maxf(a.l1 * a.l1 - x * x, 0.0))
	var pole := Vector3(a.side * 0.6, -1.0, 0.1); pole = (pole - dir * pole.dot(dir)).normalized()
	var el := sh + dir * x + pole * hgt
	a.sk.set_bone_pose(a.hand, hx)
	# the forearm points at the wrist and rolls most of the way with the hand
	var fr: Transform3D = a.rest[a.fore]; var fdir0: Vector3 = (a.wrist - fr.origin).normalized()
	var fb := _aim(fr.basis, fdir0, hx.origin - el)
	var fwd := (hx.origin - el).normalized()
	var ref0 := fb * fr.basis.inverse() * a.frame.z; var ref1 := palm.basis.z
	ref0 = ref0 - fwd * ref0.dot(fwd); ref1 = ref1 - fwd * ref1.dot(fwd)
	if ref0.length() > 0.05 and ref1.length() > 0.2:
		fb = Basis(fwd, ref0.normalized().signed_angle_to(ref1.normalized(), fwd) * 0.75) * fb
	a.sk.set_bone_pose(a.fore, Transform3D(fb, el))
	var ur: Transform3D = a.rest[a.upper]
	a.sk.set_bone_pose(a.upper, Transform3D(_aim(ur.basis, (fr.origin - ur.origin).normalized(), el - sh), sh))
	for f in 5:
		var parent := a.hand
		for k in 3:
			var bi: int = a.fingers[f][k]
			a.sk.set_bone_pose(bi, _joint_local(a, parent, bi, f, a.curl[f * 3 + k], k))
			parent = bi

static func _aim(b: Basis, from: Vector3, to: Vector3) -> Basis:
	var t := to.normalized()
	if from.dot(t) < -0.9999: return Basis(Vector3.UP, PI) * b
	return Basis(Quaternion(from, t)) * b
