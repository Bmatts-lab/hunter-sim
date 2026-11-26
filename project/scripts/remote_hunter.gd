extends Node3D
class_name RemoteHunter
## Another player's hunter. It uses a rigged CC0 character (Quaternius Universal Base Characters) dressed in hunting clothes:
## a blaze-orange vest and cap, a khaki jacket, pants and boots, and a rifle slung on the back.
## It is animated with the Quaternius Universal Animation Library and smoothed from network updates.
## On the host it also stands in for that player in the animals' senses (same fields Hunter offers them).

const HERO := preload("res://assets/characters/hunter/Superhero_Male_FullBody.gltf")
const ANIMS := preload("res://assets/characters/hunter/UAL1_Standard.glb")

var pname := "Hunter"
var world
# what the animals sense (mirrors Hunter)
var eye := 1.68
var stance := "stand"
var visibility := 1.0
var noise := 0.0
var moving := false
var running := false
var perch = null
var _scent := 1.0
func scent_factor() -> float: return _scent

var yaw := 0.0
var pitch := 0.0
var item := 0
var _target := Vector3.ZERO
var _target_yaw := 0.0
var _has := false
var _last_pos := Vector3.ZERO
var _speed := 0.0
var _lie := 0.0            # 0 upright .. 1 lying face down (eased, so going prone is a motion, not a snap)

var body: Node3D          # rotated by yaw (and tipped forward when prone)
var model: Node3D
var skel: Skeleton3D
var anim: AnimationPlayer
var rifle: Node3D
var tag: Label3D
var lamp: SpotLight3D
var _clip := ""
var _anim_acc := 0.0
var _head := -1
var _head_parent := -1

const ORANGE := Color(1.0, 0.33, 0.03)
const HAIR := [preload("res://assets/characters/hunter/hair/Hair_Buzzed.gltf"), preload("res://assets/characters/hunter/hair/Hair_Beard.gltf")]
const HAIR_TINT := Color(0.42, 0.3, 0.2)   # brown (the hair texture is grey)
const CAP_Y := 1.745       # scalp above this (rest pose, metres) is under the cap
# clothing layers painted on the body, and how far each stands off the skin (m): loose layers hide the base body's muscles
enum { SKIN, JACKET, VEST, PANTS, BOOT, CAP }
const THICK := [0.0, 0.03, 0.045, 0.024, 0.026, 0.004]
# rough ground speed each clip was animated for (m/s), so feet don't skate
const CLIP_SPEED := {"Walk": 1.45, "Jog_Fwd": 3.3, "Sprint": 5.6, "Crouch_Fwd": 1.15}

static var _lib: AnimationLibrary
static var _dressed: ArrayMesh
static var _cloth: ShaderMaterial

## Which clothing layer covers a vertex of the base body, from the bone that moves it most and its rest position
## (metres, Y up, the model facing +Z). SKIN = bare (face, ears, neck, hands).
static func _layer(bone: String, p: Vector3) -> int:
	if bone == "Head" or bone == "neck_01":
		if p.y > CAP_Y: return CAP
		if p.y < 1.535: return JACKET         # jacket collar
		return SKIN
	for f in ["hand", "index", "middle", "pinky", "ring", "thumb"]:
		if bone.begins_with(f): return SKIN
	if bone.begins_with("upperarm") or bone.begins_with("lowerarm"): return JACKET
	if bone.begins_with("clavicle"): return VEST if absf(p.x) < 0.15 else JACKET
	if bone.begins_with("spine"): return VEST if absf(p.x) < 0.17 or p.y < 1.25 else JACKET     # arm holes
	if bone == "pelvis": return VEST if p.y > 0.97 else (JACKET if p.y > 0.91 else PANTS)
	if bone.begins_with("thigh"): return PANTS
	if bone.begins_with("calf"): return BOOT if p.y < 0.3 else PANTS
	if bone.begins_with("foot") or bone.begins_with("ball"): return BOOT
	return SKIN

## Builds (once, shared by every remote hunter) the clothed body mesh, its material and the animation library.
## The base body is a muscular superhero, so clothing isn't just paint: the clothed parts are smoothed (muscle detail
## melts away) and pushed out by each layer's thickness into loose sleeves, trouser legs and a padded vest, with a
## fuller waist. Vertices stay skinned to the same bones, so the clothes move with every animation.
static func _prepare(body_mi: MeshInstance3D) -> void:
	if _dressed: return
	var src := body_mi.mesh
	var arrays := src.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var n := verts.size()
	var per := bones.size() / maxi(n, 1)
	var names := []
	for i in body_mi.skin.get_bind_count(): names.append(String(body_mi.skin.get_bind_name(i)))
	var layer := PackedInt32Array(); layer.resize(n)
	for v in n:
		var best := 0; var bw := -1.0
		for k in per:
			if weights[v * per + k] > bw: bw = weights[v * per + k]; best = bones[v * per + k]
		layer[v] = _layer(names[best] if best < names.size() else "", verts[v])
	# weld the copies of a vertex that the UV seams split, so the cloth moves as one closed surface
	var gid := PackedInt32Array(); gid.resize(n)
	var key := {}; var gpos := PackedVector3Array(); var glay := PackedInt32Array()
	for v in n:
		var k := Vector3i((verts[v] * 10000.0).round())
		if not key.has(k): key[k] = gpos.size(); gpos.append(verts[v]); glay.append(layer[v])
		gid[v] = key[k]
	var g := gpos.size()
	var nb: Array[PackedInt32Array] = []; nb.resize(g)
	for t in range(0, idx.size(), 3):
		for e in 3:
			var a := gid[idx[t + e]]; var b := gid[idx[t + (e + 1) % 3]]
			if a != b and not nb[a].has(b): nb[a].append(b); nb[b].append(a)
	# cloth bordering skin (cuffs, collar, cap edge) stays put, so the hems meet the skin cleanly
	var free := PackedByteArray(); free.resize(g)
	for i in g:
		free[i] = 1 if glay[i] != SKIN else 0
		for j in nb[i]:
			if glay[j] == SKIN: free[i] = 0
	# smooth away the muscle definition (Taubin: alternate shrink and grow steps, so the volume doesn't collapse)
	for it in 24:
		var lam := 0.5 if it % 2 == 0 else -0.53
		var np := gpos.duplicate()
		for i in g:
			if free[i] == 0 or nb[i].is_empty(): continue
			var s := Vector3.ZERO
			for j in nb[i]: s += gpos[j]
			np[i] = gpos[i] + (s / nb[i].size() - gpos[i]) * lam
		gpos = np
	# push each layer out from the smoothed surface; the waist fills out so the superhero V-taper goes
	var gn := _group_normals(gpos, gid, idx, g)
	var agree := 0.0
	for v in n: agree += gn[gid[v]].dot(norms[v])
	var flip := -1.0 if agree < 0.0 else 1.0       # match the winding the model's own normals use
	for i in g: gn[i] *= flip
	var th := PackedFloat32Array(); th.resize(g)
	for i in g:
		var t: float = THICK[glay[i]]
		if glay[i] == VEST or glay[i] == JACKET:
			t += 0.03 * clampf(1.0 - absf(gpos[i].y - 1.06) / 0.2, 0.0, 1.0)
		th[i] = t
	for it in 2:     # soften the steps between layers a little
		var nt := th.duplicate()
		for i in g:
			if glay[i] == SKIN or nb[i].is_empty(): continue
			var s := th[i]; var c := 1
			for j in nb[i]:
				if glay[j] != SKIN: s += th[j]; c += 1
			nt[i] = s / c
		th = nt
	for i in g: gpos[i] += gn[i] * th[i]
	gn = _group_normals(gpos, gid, idx, g)
	for i in g: gn[i] *= flip
	# per vertex: the new shape, layer weights in COLOR (r vest, g pants, b boot, a clothed) and the rest position
	# plus cap weight in CUSTOM0 for the fabric patterns (from the rest pose, so camo doesn't swim as he moves)
	var cols := PackedColorArray(); cols.resize(n)
	var cust := PackedFloat32Array(); cust.resize(n * 4)
	var orig := verts.duplicate()
	for v in n:
		var L := layer[v]
		if L != SKIN: verts[v] = gpos[gid[v]]; norms[v] = gn[gid[v]]
		cols[v] = Color(1.0 if L == VEST else 0.0, 1.0 if L == PANTS else 0.0, 1.0 if L == BOOT else 0.0, 0.0 if L == SKIN else 1.0)
		cust[v * 4] = orig[v].x; cust[v * 4 + 1] = orig[v].y; cust[v * 4 + 2] = orig[v].z; cust[v * 4 + 3] = 1.0 if L == CAP else 0.0
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_CUSTOM0] = cust
	var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if per == 8: flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	_dressed = ArrayMesh.new()
	_dressed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	var old := src.surface_get_material(0) as BaseMaterial3D
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform sampler2D skin_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
varying vec4 wt;
varying vec4 rest;
void vertex() { wt = COLOR; rest = CUSTOM0; }

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vnoise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
	           mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { return vnoise(p) * 0.55 + vnoise(p * 2.1) * 0.3 + vnoise(p * 4.3) * 0.15; }
// woodland camouflage: olive, bark-brown and near-black blotches over dry-grass tan (sRGB)
vec3 camo(vec3 p) {
	vec3 c = vec3(0.5, 0.44, 0.33);
	c = mix(c, vec3(0.37, 0.37, 0.24), smoothstep(0.48, 0.51, fbm(p * vec3(16.0, 8.0, 16.0))));
	c = mix(c, vec3(0.31, 0.24, 0.16), smoothstep(0.55, 0.58, fbm(p * vec3(20.0, 10.0, 20.0) + 13.7)));
	c = mix(c, vec3(0.16, 0.14, 0.11), smoothstep(0.64, 0.67, fbm(p * 30.0 + 41.0)));
	return c;
}
void fragment() {
	vec3 p = rest.xyz;
	float cloth = wt.a;
	float jacket = cloth - wt.r - wt.g - wt.b - rest.w;
	// the layer with the most weight wins, so borders are crisp seams
	int m = 0; float best = jacket;
	if (wt.r > best) { best = wt.r; m = 1; }
	if (wt.g > best) { best = wt.g; m = 2; }
	if (wt.b > best) { best = wt.b; m = 3; }
	if (rest.w > best) { m = 4; }
	float weave = vnoise(p * 300.0);
	vec3 col; float rough = 0.93;
	if (m == 0) col = camo(p);
	else if (m == 1) {
		col = vec3(1.0, 0.33, 0.03) * (0.9 + 0.1 * weave);
		if (p.z > 0.0 && abs(p.x) < 0.008) col = vec3(0.1);                 // front zip
		rough = 0.85;
	} else if (m == 2) col = camo(p + vec3(3.1, 0.0, 1.7)) * 0.82;
	else if (m == 3) {
		col = vec3(0.3, 0.19, 0.11) * (0.8 + 0.2 * vnoise(p * 40.0));       // leather
		if (p.y < 0.035) col = vec3(0.07, 0.06, 0.05);                        // sole
		rough = 0.6;
	} else col = vec3(1.0, 0.33, 0.03);
	float c = smoothstep(0.35, 0.65, cloth);
	ALBEDO = mix(texture(skin_tex, UV).rgb, pow(col, vec3(2.2)), c);
	ROUGHNESS = mix(0.55, rough, c);
	// cloth gets a fine weave and soft folds instead of the body's muscle normal map
	float fx = vnoise(p * vec3(50.0, 18.0, 50.0)) - 0.5;
	float fy = vnoise(p * vec3(18.0, 50.0, 18.0) + 7.0) - 0.5;
	vec3 cn = vec3(0.5 + fx * 0.4 + (weave - 0.5) * 0.12, 0.5 + fy * 0.4, 1.0);
	NORMAL_MAP = mix(texture(normal_tex, UV).rgb, cn, c);
}
"""
	_cloth = ShaderMaterial.new(); _cloth.shader = sh
	if old:
		_cloth.set_shader_parameter("skin_tex", old.albedo_texture)
		_cloth.set_shader_parameter("normal_tex", old.normal_texture)
	var src_scene: Node = ANIMS.instantiate()
	var ap: AnimationPlayer = src_scene.find_children("*", "AnimationPlayer", true, false)[0]
	_lib = ap.get_animation_library("")
	src_scene.free()

## Area-weighted normals of the welded surface (one per welded vertex, so there are no seams in the shading).
static func _group_normals(gpos: PackedVector3Array, gid: PackedInt32Array, idx: PackedInt32Array, g: int) -> PackedVector3Array:
	var gn := PackedVector3Array(); gn.resize(g)
	for t in range(0, idx.size(), 3):
		var a := gid[idx[t]]; var b := gid[idx[t + 1]]; var c := gid[idx[t + 2]]
		var fn := (gpos[c] - gpos[a]).cross(gpos[b] - gpos[a])
		gn[a] += fn; gn[b] += fn; gn[c] += fn
	for i in g: gn[i] = gn[i].normalized()
	return gn

## Builds the shared mesh, material and animations ahead of time (while a multiplayer hunt loads),
## so a friend appearing mid-hunt doesn't make the game stutter.
static func warm_up() -> void:
	if _dressed: return
	var hero: Node = HERO.instantiate()
	for mi: MeshInstance3D in hero.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "SuperHero_Male": _prepare(mi)
	hero.free()

func _mat(c: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; return m

func _part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = mat; mi.position = pos; mi.rotation = rot
	parent.add_child(mi); return mi

func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = top; c.bottom_radius = bottom; c.height = h; c.radial_segments = 14; c.rings = 1; return c

## A node that follows a bone, holding children placed in the model's rest-pose space (so the rig's bone axes don't matter).
func _on_bone(bone: String, rest_xf: Transform3D) -> Node3D:
	var ba := BoneAttachment3D.new(); ba.bone_name = bone; skel.add_child(ba)
	var holder := Node3D.new(); ba.add_child(holder)
	holder.transform = skel.get_bone_global_rest(skel.find_bone(bone)).affine_inverse() * rest_xf
	return holder

func _ready() -> void:
	body = Node3D.new(); add_child(body)
	model = HERO.instantiate(); model.rotation.y = PI; body.add_child(model)      # the model faces +Z; hunters face -Z
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.visibility_range_end = 700.0
		if mi.name == "SuperHero_Male":
			_prepare(mi)
			mi.mesh = _dressed; mi.material_override = _cloth
		elif mi.name == "Eyebrows":
			mi.visibility_range_end = 60.0
	anim = AnimationPlayer.new(); model.add_child(anim)
	anim.add_animation_library("", _lib)
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_head = skel.find_bone("Head"); _head_parent = skel.get_bone_parent(_head)
	_play("Idle", 0.0)
	# short hair and a beard, skinned to this skeleton
	for h: PackedScene in HAIR:
		var hs: Node = h.instantiate()
		for hm: MeshInstance3D in hs.find_children("*", "MeshInstance3D", true, false):
			var mi := MeshInstance3D.new(); mi.mesh = hm.mesh; mi.skin = hm.skin
			skel.add_child(mi); mi.skeleton = NodePath("..")
			mi.visibility_range_end = 150.0
			var hmat := hm.mesh.surface_get_material(0)
			if hmat is BaseMaterial3D:
				hmat = hmat.duplicate(); hmat.albedo_color = HAIR_TINT
				mi.material_override = hmat
		hs.free()
	# cap brim (the crown is painted on the head) and the rifle slung across the back
	var orange := _mat(ORANGE, 0.75); var dark := _mat(Color(0.08, 0.08, 0.09), 0.4); var wood := _mat(Color(0.36, 0.22, 0.12), 0.55)
	var cap := _on_bone("Head", Transform3D(Basis(), Vector3(0, 1.75, 0.0)))
	var crown := _cyl(0.104, 0.112, 0.07); _part(cap, crown, Vector3(0, 0.005, -0.012), orange)
	var dome := SphereMesh.new(); dome.radius = 0.104; dome.height = 0.11; dome.radial_segments = 16; dome.rings = 6
	_part(cap, dome, Vector3(0, 0.04, -0.012), orange)
	var brim := BoxMesh.new(); brim.size = Vector3(0.17, 0.012, 0.09)
	_part(cap, brim, Vector3(0, -0.02, 0.12), orange, Vector3(0.14, 0, 0))
	var sling := Basis.looking_at(Vector3(-0.5, 0.86, 0.0).normalized(), Vector3(0, 0, -1))   # muzzle up over the right shoulder
	rifle = _on_bone("spine_03", Transform3D(sling, Vector3(0.0, 1.08, -0.2)))
	var stock := BoxMesh.new(); stock.size = Vector3(0.045, 0.1, 0.42)
	_part(rifle, stock, Vector3(0, -0.01, 0.2), wood)
	var fore := BoxMesh.new(); fore.size = Vector3(0.04, 0.05, 0.4)
	_part(rifle, fore, Vector3(0, 0.0, -0.2), wood)
	_part(rifle, _cyl(0.011, 0.013, 0.5), Vector3(0, 0.03, -0.58), dark, Vector3(PI / 2.0, 0, 0))
	_part(rifle, _cyl(0.02, 0.02, 0.28), Vector3(0, 0.09, -0.08), dark, Vector3(PI / 2.0, 0, 0))     # scope
	tag = Label3D.new(); tag.text = pname; tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; tag.no_depth_test = true
	tag.fixed_size = true; tag.pixel_size = 0.0011; tag.font_size = 30; tag.outline_size = 8
	tag.modulate = Color(1.0, 0.75, 0.45); tag.outline_modulate = Color(0, 0, 0, 0.85); tag.position = Vector3(0, 2.1, 0)
	add_child(tag)
	lamp = SpotLight3D.new(); lamp.light_energy = 6.0; lamp.spot_range = 60.0; lamp.spot_angle = 22.0; lamp.visible = false
	lamp.position = Vector3(0, 1.6, -0.2); body.add_child(lamp)

func _play(clip: String, blend := 0.25) -> void:
	if clip == _clip: return
	_clip = clip; anim.play(clip, blend)

## A state update: [x, y, z, yaw, pitch, stance, flags, noise, visibility, scent, item, eye]
func receive(s: PackedFloat32Array) -> void:
	_target = Vector3(s[0], s[1], s[2]); _target_yaw = s[3]; pitch = s[4]
	var st: String = ["stand", "crouch", "prone"][clampi(int(s[5]), 0, 2)]
	if st != stance: stance = st
	var f := int(s[6])
	moving = f & 1 != 0; running = f & 2 != 0; perch = {} if f & 4 != 0 else null
	if lamp: lamp.visible = f & 8 != 0
	noise = s[7]; visibility = s[8]; _scent = s[9]; item = int(s[10]); eye = s[11]
	if not _has:
		_has = true; global_position = _target; yaw = _target_yaw; _last_pos = _target
		_lie = 1.0 if stance == "prone" else 0.0

func _process(dt: float) -> void:
	if not _has: return
	var k := 1.0 - exp(-dt * 12.0)
	if global_position.distance_to(_target) > 8.0: global_position = _target       # teleported (fast travel, tower)
	else: global_position = global_position.lerp(_target, k)
	yaw = lerp_angle(yaw, _target_yaw, k)
	var hv := Vector2(global_position.x - _last_pos.x, global_position.z - _last_pos.z).length() / maxf(dt, 1e-4)
	_last_pos = global_position
	_speed = lerpf(_speed, hv, 1.0 - exp(-dt * 6.0))
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(global_position) if cam else 0.0
	_pose(dt, d)
	# name tag: readable at a distance, hidden very far away or when the camera is right on top of it
	tag.visible = d < 400.0 and d > 1.5
	tag.text = "%s  %d m" % [pname, int(d)] if d > 40.0 else pname

func _pose(dt: float, dist: float) -> void:
	var clip := "Idle"
	var mv := _speed > 0.3
	match stance:
		"crouch": clip = "Crouch_Fwd" if mv else "Crouch_Idle"
		"prone": clip = "Pistol_Aim_Neutral"       # arms forward on the rifle, lying flat
		_:
			if _speed > 4.4: clip = "Sprint"
			elif _speed > 2.3: clip = "Jog_Fwd"
			elif mv: clip = "Walk"
	_play(clip)
	anim.speed_scale = clampf(_speed / CLIP_SPEED[clip], 0.55, 1.7) if CLIP_SPEED.has(clip) else 1.0
	# far away, animate less often (it can't be seen in detail)
	_anim_acc += dt
	if dist < 120.0 or _anim_acc >= 0.1:
		anim.advance(_anim_acc); _anim_acc = 0.0
	# lying down: tip the whole body forward about the feet, then slide it back so the head stays where the player is
	_lie = move_toward(_lie, 1.0 if stance == "prone" else 0.0, dt * 2.2)
	var e := _lie * _lie * (3.0 - 2.0 * _lie)
	body.rotation = Vector3(-PI / 2.0 * e + 0.04 * e, yaw, 0.0)
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	body.position = -fwd * 1.62 * e + Vector3(0, 0.14 * e, 0)
	# look up/down with the head (and when prone, the head lifts to see ahead)
	if _head >= 0 and dist < 120.0:
		var look := clampf(pitch, -0.7, 0.7) * 0.6 + e * 1.05
		var pg := skel.get_bone_global_pose(_head_parent)
		var hg := skel.get_bone_global_pose(_head)
		var nb := Basis(Vector3.RIGHT, -look) * hg.basis
		skel.set_bone_pose_rotation(_head, (pg.basis.orthonormalized().inverse() * nb.orthonormalized()).get_rotation_quaternion())
	rifle.visible = item in [1, 2, 3] and stance != "prone"
