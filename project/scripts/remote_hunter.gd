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
const KHAKI := Color(0.55, 0.5, 0.36)
const PANTS := Color(0.42, 0.38, 0.28)
const BOOT := Color(0.3, 0.2, 0.12)
const CAP_Y := 1.745       # scalp above this (rest pose, metres) is under the cap
# rough ground speed each clip was animated for (m/s), so feet don't skate
const CLIP_SPEED := {"Walk": 1.45, "Jog_Fwd": 3.3, "Sprint": 5.6, "Crouch_Fwd": 1.15}

static var _lib: AnimationLibrary
static var _dressed: ArrayMesh
static var _cloth: ShaderMaterial

## The clothing colour for a vertex of the base body, from the bone that moves it most and its rest position.
## Alpha 0 = bare skin (face, ears, neck, hands), 1 = clothing.
static func _outfit(bone: String, p: Vector3) -> Color:
	var none := Color(0, 0, 0, 0)
	if bone == "Head" or bone == "neck_01":
		if p.y > CAP_Y: return ORANGE
		if p.y < 1.535: return KHAKI          # jacket collar
		return none
	for f in ["hand", "index", "middle", "pinky", "ring", "thumb"]:
		if bone.begins_with(f): return none
	if bone.begins_with("upperarm") or bone.begins_with("lowerarm"): return KHAKI
	if bone.begins_with("spine") or bone.begins_with("clavicle"):
		return ORANGE if p.y > 1.07 and absf(p.x) < 0.21 else KHAKI     # vest over the jacket
	if bone == "pelvis": return KHAKI if p.y > 1.0 else PANTS
	if bone.begins_with("thigh"): return PANTS
	if bone.begins_with("calf"): return BOOT if p.y < 0.3 else PANTS
	if bone.begins_with("foot") or bone.begins_with("ball"): return BOOT
	return none

## Builds (once, shared by every remote hunter) the clothed body mesh, its material and the animation library.
static func _prepare(body_mi: MeshInstance3D) -> void:
	if _dressed: return
	var src := body_mi.mesh
	var arrays := src.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / maxi(verts.size(), 1)
	var names := []
	for i in body_mi.skin.get_bind_count(): names.append(String(body_mi.skin.get_bind_name(i)))
	var cols := PackedColorArray(); cols.resize(verts.size())
	for v in verts.size():
		var best := 0; var bw := -1.0
		for k in per:
			if weights[v * per + k] > bw: bw = weights[v * per + k]; best = bones[v * per + k]
		var c := _outfit(names[best] if best < names.size() else "", verts[v])
		var lin := c.srgb_to_linear()          # shader colours are linear; the constants are picked in sRGB
		cols[v] = Color(lin.r, lin.g, lin.b, c.a)
	arrays[Mesh.ARRAY_COLOR] = cols
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0
	_dressed = ArrayMesh.new()
	_dressed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	var old := src.surface_get_material(0) as BaseMaterial3D
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
uniform sampler2D skin_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
varying vec4 outfit;
void vertex() { outfit = COLOR; }
void fragment() {
	float c = smoothstep(0.35, 0.65, outfit.a);
	vec3 skin = texture(skin_tex, UV).rgb;
	// colours fade across the triangles at a border, so un-premultiply to keep the cloth colour solid
	ALBEDO = mix(skin, outfit.rgb / max(outfit.a, 0.001), c);
	ROUGHNESS = mix(0.55, 0.93, c);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = mix(1.0, 0.3, c);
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
