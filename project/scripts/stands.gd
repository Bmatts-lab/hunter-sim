extends Node3D
class_name Stands
## The hunter's own hides: a pop-up ground blind and a hang-on tree stand. You carry one of each; press B to set one up
## and B beside it to pack it away. The tree stand comes with a lifeline: the hunter clips his harness on before he climbs. Where they stand is saved per reserve, friends in a multiplayer hunt see them and
## can use them. While you are in one, Hunter.perch describes it (see perch_of()).

const BLIND_W := 0.92                  # half the width of the blind
const BLIND_H := 1.78
const WIN := [0.93, 1.5, 0.7]          # the windows: sill, top, half width

## Trees that will take a stand: how high it goes (metres, or metres per unit of tree size if the tree's branches start
## low), and the trunk there: [height above the base at size 1, centre x, centre z, radius] measured by tools/measure_trunks.gd
const TREES := {
	0: {"high": 4.9, "trunk": [[0.8, -0.1, -0.08, 1.16], [1.6, -0.04, -0.1, 0.95], [3.0, -0.05, -0.07, 0.79], [4.0, -0.01, -0.06, 0.69], [5.0, 0.0, -0.06, 0.64], [6.5, 0.0, -0.07, 0.61]]},
	2: {"per_size": 3.3, "trunk": [[0.4, 0.21, -0.26, 0.21], [2.0, 0.22, -0.25, 0.19], [3.6, 0.2, -0.27, 0.18]]}}
const WHY_NOT := {1: "Too many branches on this pine. Look for a tall bare trunk.", 3: "This tree is too thin to hold you.", 4: "Too many branches here. Look for a tall bare trunk.",
	6: "This tree is dead: it won't hold you. Find a live one.", 7: "This tree is dead: it won't hold you. Find a live one.",
	20: "This cottonwood forks too low for a tree stand. The ground blind suits this country better.", 21: "This cottonwood forks too low for a tree stand. The ground blind suits this country better."}

## Decoys: what stands there, and which animals it speaks to.
const DECOYS := {"doe": {"base": "deer", "gear": "decoy_deer", "name": "doe decoy"}, "hen": {"base": "turkey", "gear": "decoy_turkey", "name": "hen decoy"}}

var world
var animals = null
var sets := {}                         # "owner:kind" -> {owner, kind, at: [x, z, yaw], pos, base, name, node, tag}
var bare := []                        # scrapes near the hunter (BuckSign): no grass there either
var _fabric: ShaderMaterial

static func key(owner: int, kind: String) -> String: return "%d:%s" % [owner, kind]

static func what_of(kind: String) -> String: return DECOYS[kind].name if DECOYS.has(kind) else ("blind" if kind == "blind" else "tree stand")
## A doe decoy looks like the deer of this reserve.
static func kind_key(kind: String) -> String:
	for k in Reserve.cfg.species: if AnimalManager.SPECIES[k].base == DECOYS[kind].base: return k
	return "deer" if kind == "doe" else "turkey"

## Decoys near the hunter are posed (and sharp); far ones are left as they are.
func update(dt: float, p: Vector3) -> void:
	for k in sets:
		if sets[k].has("body") and is_instance_valid(sets[k].body) and sets[k].pos.distance_to(p) < 90.0: sets[k].body.tick(dt, false)

# ------------------------------------------------------------ choosing the place
## Room for a decoy a few steps in front of the hunter? [x, z, yaw], or why not.
func decoy_spot(p: Vector3, yaw: float):
	var f := Vector3(-sin(yaw), 0, -cos(yaw)); var q := p + f * 2.2
	if world.height_at(q.x, q.z) < world.WATER_LEVEL + 0.1: return "Too wet here for a decoy."
	if world.obs.near(q.x, q.z, 0.6): return "No room here for the decoy: something solid is in the way."
	if world.slope_at(q.x, q.z) > 0.35: return "Too steep here for the decoy."
	return [q.x, q.z, yaw + PI * 0.5]                    # side on, so it shows from far off

## Room for the blind on the ground just in front of the hunter? Returns [x, z, yaw] or the reason why not.
func blind_spot(p: Vector3, yaw: float):
	var f := Vector3(-sin(yaw), 0, -cos(yaw)); var q := p + f * 1.7
	if world.height_at(q.x, q.z) < world.WATER_LEVEL + 0.25: return "Too wet here for the blind."
	if world.slope_at(q.x, q.z) > 0.055: return "Too steep here for the blind. Find a level spot."
	if world.obs.near(q.x, q.z, BLIND_W + 0.25): return "No room here for the blind: something solid is in the way."
	if not world.in_bounds(q.x, q.z, 40.0) or ShootingRange.in_lane(q.x, q.z, 1.0): return "The blind can't go here."
	return [q.x, q.z, yaw]

## The tree within reach that would take a stand: [x, z, yaw] (its base and the side the hunter stands on), the reason
## it won't do, or null when there is no tree here.
func tree_spot(p: Vector3):
	var best = null; var bd := 99.0
	for t in world.trees_near(p):
		var xf: Transform3D = t[1]; var s := xf.basis.get_scale().x
		var c := xf * Vector3(World.TRUNK_FIT[t[0]][0], 0.0, World.TRUNK_FIT[t[0]][1])
		var d: float = Vector2(c.x - p.x, c.z - p.z).length() - World.TRUNK_FIT[t[0]][2] * s
		if d < 1.3 and d < bd: bd = d; best = [t[0], c]
	if best == null: return null
	if not TREES.has(best[0]): return WHY_NOT.get(best[0], "This tree won't do.")
	var c: Vector3 = best[1]
	return [c.x, c.z, atan2(-(p.x - c.x), -(p.z - c.z))]          # facing out from the trunk, the way he came

# ------------------------------------------------------------ setting up and packing away
## Sets one up at `at` = [x, z, yaw]. Returns false if there is no such tree here (graphics quality changes which trees grow).
func put(owner: int, kind: String, at: Array, who := "") -> bool:
	take(owner, kind)
	var yaw: float = at[2]; var tag := "hide%s" % key(owner, kind)
	var f := Vector3(-sin(yaw), 0, -cos(yaw))
	var e := {"owner": owner, "kind": kind, "at": at, "tag": tag, "name": ("%s's " % who if who != "" else "Your ") + what_of(kind)}
	var node := Node3D.new()
	if kind == "blind":
		var y: float = world.height_at(at[0], at[1])
		e.pos = Vector3(at[0], y, at[1]); e.base = e.pos - f * (BLIND_W + 0.65); e.reach = BLIND_W + 0.95
		add_child(node); node.position = e.pos; node.rotation.y = yaw
		_build_blind(node)
		world.obs.add_box(e.pos + Vector3(0, BLIND_H * 0.5, 0), Vector3(BLIND_W, BLIND_H * 0.5 + 0.3, BLIND_W), yaw, Obstacles.WALK, Obstacles.CANVAS, tag)
	elif DECOYS.has(kind):
		if animals == null: node.free(); return false
		e.pos = Vector3(at[0], world.height_at(at[0], at[1]), at[1]); e.base = e.pos; e.reach = 2.6
		add_child(node); e.body = animals.statue(kind_key(kind), e.pos, yaw)
		if kind == "doe": world.obs.add_box(e.pos + Vector3(0, 0.8, 0), Vector3(0.16, 0.3, 0.5), yaw, Obstacles.SHOT, Obstacles.WOOD, tag)
	else:
		var tree = null
		for t in world.trees_near(Vector3(at[0], 0, at[1])):
			var c: Vector3 = t[1] * Vector3(World.TRUNK_FIT[t[0]][0], 0.0, World.TRUNK_FIT[t[0]][1])
			if TREES.has(t[0]) and Vector2(c.x - at[0], c.z - at[1]).length() < 0.6: tree = t; break
		if tree == null: node.free(); return false
		var def: Dictionary = TREES[tree[0]]; var xf: Transform3D = tree[1]; var s := xf.basis.get_scale().x
		var ground: float = world.height_at(at[0] + f.x * 1.2, at[1] + f.z * 1.2)
		var top: float = ground + (def.high if def.has("high") else def.per_size * s)
		var hold := _trunk(def, xf, top)                    # [centre, radius] where the platform is strapped on
		var out: float = hold[1] + 0.36
		e.pos = Vector3(hold[0].x, top, hold[0].z) + f * out
		var low := _trunk(def, xf, ground + 0.9)
		e.base = Vector3(low[0].x, 0, low[0].z) + f * (low[1] + 0.75); e.base.y = world.ground_y(e.base.x, e.base.z); e.reach = 1.25
		add_child(node); node.position = Vector3(hold[0].x, top, hold[0].z); node.rotation.y = yaw
		_build_stand(node, def, xf, hold[1], ground, top)
		world.obs.add_box(e.pos + Vector3(0, -0.04, 0), Vector3(0.36, 0.05, 0.36), yaw, Obstacles.SHOT, Obstacles.WOOD, tag)
	e.node = node; sets[key(owner, kind)] = e
	for mi in node.find_children("*", "MeshInstance3D", true, false): mi.visibility_range_end = 500.0
	_clear_grass()
	return true

func take(owner: int, kind: String) -> void:
	var k := key(owner, kind)
	if not sets.has(k): return
	var tag: String = sets[k].tag
	sets[k].node.queue_free()
	if sets[k].has("body") and is_instance_valid(sets[k].body): sets[k].body.queue_free()
	sets.erase(k)
	world.obs.remove(func(t, _x, _z): return t == tag)
	_clear_grass()

## A friend left the hunt: his hides go with him.
func take_all(owner: int) -> void:
	for kind in ["blind", "stand"] + DECOYS.keys(): take(owner, kind)

## The trunk of a placed tree at world height y: [centre, radius].
func _trunk(def: Dictionary, xf: Transform3D, y: float) -> Array:
	var s := xf.basis.get_scale().x; var h := (y - xf.origin.y) / s; var t: Array = def.trunk
	var a: Array = t[0]; var b: Array = t[-1]
	for i in t.size() - 1: if h >= t[i][0]: a = t[i]; b = t[i + 1]
	var k := clampf((h - a[0]) / maxf(b[0] - a[0], 0.01), 0.0, 1.0)
	var c := xf * Vector3(lerpf(a[1], b[1], k), h, lerpf(a[2], b[2], k))
	return [c, lerpf(a[3], b[3], k) * s]

## No grass grows up through the blind's floor (or the range's bench).
func _clear_grass() -> void:
	if world.grass == null: return
	var spots := PackedVector4Array([Vector4(world.structures.range_.bench.x, world.structures.range_.bench.z, 1.6, 0.0)])
	for q in bare: spots.append(Vector4(q.x, q.z, 0.72, 0.0))
	for k in sets: if sets[k].kind == "blind" and spots.size() < 8: spots.append(Vector4(sets[k].pos.x, sets[k].pos.z, 1.65, 0.0))
	world.grass.clear_at(spots)

# ------------------------------------------------------------ using them
## The hide within reach of p, or null.
func near(p: Vector3):
	var best = null; var bd := INF
	for k in sets:
		var e: Dictionary = sets[k]
		var c: Vector3 = e.pos if e.kind == "blind" or DECOYS.has(e.kind) else e.base
		var d := Vector2(c.x - p.x, c.z - p.z).length()
		if d < e.reach and d < bd: bd = d; best = e
	return best

## What sitting in it does for the hunter (Hunter.perch): how far he can shuffle, how high his eyes are at most, and how
## much of him the animals see, smell and hear.
static func perch_of(e: Dictionary) -> Dictionary:
	if e.kind == "blind": return {"kind": "blind", "pos": e.pos, "base": e.base, "room": 0.36, "eye": 1.2, "vis": 0.25, "scent": 0.55, "noise": 0.35, "steady": 0.6}
	return {"kind": "stand", "pos": e.pos, "base": e.base, "room": 0.13, "eye": 1.62, "vis": 0.45, "scent": 0.4, "noise": 0.5, "steady": 0.75}

# ------------------------------------------------------------ the models
func _cloth() -> ShaderMaterial:
	if _fabric != null: return _fabric
	var n := FastNoiseLite.new(); n.seed = 12; n.frequency = 0.014; n.fractal_octaves = 3
	var t := NoiseTexture2D.new(); t.noise = n; t.width = 256; t.height = 256; t.seamless = true; t.normalize = true
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D n : repeat_enable, filter_linear_mipmap;
void fragment() {
	float a = texture(n, UV * 0.55).r; float b = texture(n, UV * 0.8 + 0.37).r; float w = texture(n, UV * 14.0).r;
	vec3 c = vec3(0.13, 0.14, 0.065);
	c = mix(c, vec3(0.2, 0.15, 0.085), smoothstep(0.55, 0.57, a));
	c = mix(c, vec3(0.27, 0.24, 0.14), smoothstep(0.62, 0.64, b));
	c = mix(c, vec3(0.045, 0.045, 0.03), smoothstep(0.36, 0.34, a) * 0.9);
	c *= 0.85 + 0.3 * w;
	ALBEDO = FRONT_FACING ? c : vec3(0.012);          // black inside, so nothing shows against the windows
	ROUGHNESS = 0.95; SPECULAR = 0.1;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}
"""
	_fabric = ShaderMaterial.new(); _fabric.shader = sh; _fabric.set_shader_parameter("n", t)
	return _fabric

## A hub blind: four walls that bow outward from their middles, a window in each, and a domed roof.
func _build_blind(r: Node3D) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var W := BLIND_W; var H := BLIND_H; var N := 14
	# local z of a wall point: bowed out by the hub in its middle
	var bow := func(x: float, y: float) -> float: return W + 0.13 * (1.0 - absf(x) / W) * (1.0 - absf(y - H * 0.5) / (H * 0.5))
	var xs := [-W, -WIN[2], WIN[2], W]; var ys := [-0.4, WIN[0], WIN[1], H]
	for side in 4:
		var q := Basis(Vector3.UP, side * PI * 0.5)
		for i in 3:
			for j in 3:
				if i == 1 and j == 1: continue                        # the window
				for u in N / 2:
					for v in N / 2:
						var x0 := lerpf(xs[i], xs[i + 1], u * 2.0 / N); var x1 := lerpf(xs[i], xs[i + 1], (u + 1) * 2.0 / N)
						var y0 := lerpf(ys[j], ys[j + 1], v * 2.0 / N); var y1 := lerpf(ys[j], ys[j + 1], (v + 1) * 2.0 / N)
						_quad(st, [Vector3(x0, y0, bow.call(x0, maxf(y0, 0.0))), Vector3(x1, y0, bow.call(x1, maxf(y0, 0.0))), Vector3(x1, y1, bow.call(x1, y1)), Vector3(x0, y1, bow.call(x0, y1))], q, side * 1.7)
	for u in N:
		for v in N:
			var p := []
			for c in [[0, 1], [1, 1], [1, 0], [0, 0]]:
				var x := lerpf(-W, W, float(u + c[0]) / N); var z := lerpf(-W, W, float(v + c[1]) / N)
				p.append(Vector3(x, H + 0.2 * (1.0 - maxf(absf(x), absf(z)) / W), z))
			_quad(st, p, Basis(), 5.0)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = _cloth(); r.add_child(mi)
	# the hub in the middle of each wall, and a stool
	var rod := ViewModels.mat(Color(0.06, 0.06, 0.06), 0.5, 0.2)
	for side in 4:
		var q := Basis(Vector3.UP, side * PI * 0.5); var hub := q * Vector3(0, H * 0.5, W + 0.15)
		var knob := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.035; sm.height = 0.07; knob.mesh = sm; knob.material_override = rod; knob.position = hub; r.add_child(knob)
	var seat := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.17; cm.bottom_radius = 0.17; cm.height = 0.05; seat.mesh = cm; seat.material_override = rod; seat.position = Vector3(0, 0.45, 0.45); r.add_child(seat)
	for k in 3: _rod(r, Vector3(sin(k * TAU / 3.0) * 0.2, -0.05, 0.45 + cos(k * TAU / 3.0) * 0.2), Vector3(0, 0.44, 0.45), 0.012, rod)

func _quad(st: SurfaceTool, p: Array, q: Basis, shift: float) -> void:
	var nrm: Vector3 = q * ((p[1] - p[0]).cross(p[2] - p[0])).normalized()
	for i in [0, 2, 1, 0, 3, 2]:                                  # clockwise seen from outside: Godot's front face
		st.set_normal(nrm); st.set_uv(Vector2(p[i].x + shift, -p[i].y + p[i].z * 0.6)); st.add_vertex(q * p[i])

func _rod(r: Node3D, a: Vector3, b: Vector3, rad: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = rad; cm.bottom_radius = rad; cm.height = a.distance_to(b); cm.radial_segments = 8; cm.rings = 0
	mi.mesh = cm; mi.material_override = m; mi.position = (a + b) * 0.5
	var d := (b - a).normalized()
	mi.basis = Basis(Quaternion(Vector3.UP, d)) if d.y > -0.999 else Basis(Vector3.RIGHT, PI)
	r.add_child(mi); return mi

func _slab(r: Node3D, size: Vector3, pos: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = m; mi.position = pos; r.add_child(mi)

## A steel platform and seat strapped to the trunk, with climbing sticks up the side. The node sits on the trunk's axis at
## platform height; -Z points away from the tree.
func _build_stand(r: Node3D, def: Dictionary, xf: Transform3D, rad: float, ground: float, top: float) -> void:
	var steel := ViewModels.mat(Color(0.11, 0.12, 0.09), 0.6, 0.4); var web := ViewModels.mat(Color(0.16, 0.15, 0.1), 0.95); var pad := ViewModels.mat(Color(0.14, 0.15, 0.09), 1.0)
	var z0 := -rad + 0.02; var z1 := -rad - 0.72
	for sx in [-0.3, 0.3]: _slab(r, Vector3(0.035, 0.035, z0 - z1), Vector3(sx, -0.03, (z0 + z1) * 0.5), steel)
	for i in 9: _slab(r, Vector3(0.6, 0.02, 0.03), Vector3(0, -0.02, lerpf(z0 - 0.06, z1, i / 8.0)), steel)
	_slab(r, Vector3(0.09, 0.85, 0.05), Vector3(0, 0.35, z0 - 0.01), steel)                                  # the post against the bark
	_slab(r, Vector3(0.46, 0.06, 0.24), Vector3(0, 0.5, z0 - 0.15), pad)                                    # the seat, folded back a little
	for sx in [-0.29, 0.29]: _rod(r, Vector3(sx, -0.02, z1 + 0.03), Vector3(sx * 0.3, 0.72, z0 - 0.01), 0.006, steel)      # cables
	for y in [0.66, 0.12]: _strap(r, y, rad, web)
	# the lifeline: strapped on above his head, down the other side of the steps to the ground, with the knot he clips to
	var rope := ViewModels.mat(Color(0.75, 0.36, 0.08), 0.9)
	_strap(r, 1.95, rad, web)
	# climbing sticks: a pole with steps to either side, strapped on every metre or so
	var inv := r.global_transform.affine_inverse()
	var low := _trunk(def, xf, ground + 0.4); var f := Vector3(-sin(r.rotation.y), 0, -cos(r.rotation.y))
	var side := Vector3(cos(r.rotation.y), 0, -sin(r.rotation.y))
	var at := func(y: float) -> Vector3:                                                   # up the trunk's face, a little to one side
		var t := _trunk(def, xf, y); return inv * (Vector3(t[0].x, y, t[0].z) + (f * 0.72 + side * 0.69).normalized() * (float(t[1]) + 0.05))
	var foot: Vector3 = at.call(ground + 0.35); var head: Vector3 = at.call(top - 0.1)
	_rod(r, foot, head, 0.017, steel)
	var steps := int((top - ground) / 0.38)
	var across := Vector3(0.69, 0, 0.72).normalized()                                    # along the bark
	var tie := func(y: float, off: float) -> Vector3:
		var t := _trunk(def, xf, y); return inv * (Vector3(t[0].x, y, t[0].z) + (f * 0.72 - side * 0.69).normalized() * (float(t[1]) + off))
	var knot: Vector3 = tie.call(ground + 1.25, 0.05)
	_rod(r, tie.call(top + 1.95, 0.03), tie.call(top * 0.5 + ground * 0.5, 0.06), 0.007, rope); _rod(r, tie.call(top * 0.5 + ground * 0.5, 0.06), tie.call(ground + 0.05, 0.05), 0.007, rope)
	for k in 3: _rod(r, knot + Vector3(0, k * 0.022, 0) - Vector3(0.018, 0, 0), knot + Vector3(0, k * 0.022, 0) + Vector3(0.018, 0, 0), 0.009, rope)
	_rod(r, knot, knot + Vector3(0, -0.2, -0.05), 0.005, rope)
	_slab(r, Vector3(0.028, 0.055, 0.008), knot + Vector3(0, -0.22, -0.05), ViewModels.mat(Color(0.7, 0.72, 0.75), 0.3, 0.9))                 # the carabiner
	for i in steps:
		var c := foot.lerp(head, (i + 0.4) / steps)
		_rod(r, c - across * 0.15, c + across * 0.15, 0.011, steel)
	for y in range(1, int(top - ground), 2):
		var t := _trunk(def, xf, ground + y)
		_strap(r, ground + y - top, t[1], web, inv * Vector3(t[0].x, ground + y, t[0].z))

## Webbing round the trunk.
func _strap(r: Node3D, y: float, rad: float, m: Material, c := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = rad + 0.012; cm.bottom_radius = rad + 0.012; cm.height = 0.04; cm.radial_segments = 28; cm.cap_top = false; cm.cap_bottom = false
	mi.mesh = cm; mi.material_override = m; mi.position = Vector3(c.x, y, c.z); r.add_child(mi)
