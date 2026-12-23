extends Node3D
class_name RemoteHunter
## Another player's hunter. A realistic Mixamo character ("Steve": olive field jacket, trousers, webbing and leather
## boots) wearing a blaze-orange cap and vest, animated with Mixamo motion capture: carrying, walking, running and aiming
## a rifle, crouched and prone, plus empty-handed clips for binoculars, calls and the rest.
## Whatever that player holds is in his hands: long guns sit in the right palm pointing at the left hand (so they follow
## every clip), binoculars are held at the chest in both hands and raised to the eyes while that player looks through
## them, and the head and shoulders follow where he is looking. Smoothed from network updates.
## On the host it also stands in for that player in the animals' senses (same fields Hunter offers them).
## The model is built by tools/build_hunter_glb.py from the Mixamo downloads (see CREDITS.md).

const HERO := preload("res://assets/characters/steve/hunter.glb")
const RIFLE := preload("res://assets/polyhaven/models/bolt_action_rifle_7_62/bolt_action_rifle_7_62_2k.gltf")
## what a player can hold, as sent over the network (index + 1; 0 = nothing)
const ITEMS := ["rifle", "shotgun", "revolver", "compound", "recurve", "binoculars", "device", "call", "spray",
	"ar15", "r700", "lever", "muzzle", "xbow"]          # new entries go on the end (the index is what is sent)
const LONG_GUNS := ["rifle", "shotgun", "ar15", "r700", "lever", "muzzle", "xbow"]
const RIDING := 32                     # state flag: on a quad
const AIMING := 16                     # state flag: looking through the scope / binoculars or drawing the bow
# rough ground speed each clip was captured at (m/s), so feet don't skate
const CLIP_SPEED := {"walk": 1.45, "rifle_walk": 1.4, "run": 3.9, "rifle_run": 3.7, "crouch_walk": 1.0,
	"rifle_crouch_walk": 0.95, "prone_forward": 0.35}
const B := "mixamorig_"

var pname := "Hunter"
var world
# what the animals sense (mirrors Hunter)
var eye := 1.68
var stance := "stand"
var visibility := 1.0
var noise := 0.0
var noise_reach := 1.0      # how far that noise carries (an engine carries much further)
var moving := false
var running := false
var perch = null
var driving := false        # (Partner) walking through the woods to move the game along
var _scent := 1.0
func scent_factor() -> float: return _scent

var yaw := 0.0
var pitch := 0.0
var riding := false
var quad: ATV = null        # the quad he rides; it stays where he leaves it
var sfx
var _q := Vector3.ZERO      # its heading, speed and steering
var item := 0
var aiming := false
var _target := Vector3.ZERO
var _target_yaw := 0.0
var _has := false
var _last_pos := Vector3.ZERO
var _speed := 0.0
var _prone := 0.0          # 0..1 eased: slides the body back so a prone hunter's head stays where the player is
var _raise := 0.0          # 0..1 eased: binoculars from chest to eyes

var body: Node3D           # rotated by yaw
var model: Node3D
var skel: Skeleton3D
var anim: AnimationPlayer
var tag: Label3D
var lamp: SpotLight3D
var _clip := ""
var _anim_acc := 0.0
var _bone := {}
var _saved := {}           # bone -> animated local rotation, put back before the next animation step
var _held := {}            # item name -> model in the hands (built when first needed)

func _ready() -> void:
	body = Node3D.new(); add_child(body)
	model = HERO.instantiate(); model.rotation.y = PI; body.add_child(model)      # the model faces +Z; hunters face -Z
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for n in anim.get_animation_list(): anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.visibility_range_end = 700.0
	for b in ["Hips", "Spine", "Spine1", "Spine2", "Neck", "Head", "RightArm", "RightForeArm", "RightHand", "RightHandMiddle1",
			"RightHandThumb1", "RightHandIndex1", "RightHandPinky1", "LeftArm", "LeftForeArm", "LeftHand", "LeftHandMiddle1",
			"LeftHandIndex1", "LeftHandPinky1", "LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]:
		_bone[b] = skel.find_bone(B + b)
	_play("rifle_idle", 0.0)
	tag = Label3D.new(); tag.text = pname; tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; tag.no_depth_test = true
	tag.fixed_size = true; tag.pixel_size = 0.0011; tag.font_size = 30; tag.outline_size = 8
	tag.modulate = Color(1.0, 0.75, 0.45); tag.outline_modulate = Color(0, 0, 0, 0.85); tag.position = Vector3(0, 2.1, 0)
	add_child(tag)
	lamp = SpotLight3D.new(); lamp.light_energy = 6.0; lamp.spot_range = 60.0; lamp.spot_angle = 22.0; lamp.visible = false
	lamp.position = Vector3(0, 1.6, -0.2); body.add_child(lamp)

## Loads the model ahead of time (while a multiplayer hunt loads), so a friend appearing mid-hunt doesn't stutter.
static func warm_up() -> void:
	var h: Node = HERO.instantiate(); h.free()
	var r: Node = RIFLE.instantiate(); r.free()

func _exit_tree() -> void:
	if quad != null and is_instance_valid(quad): quad.queue_free()

## A state update: [x, y, z, yaw, pitch, stance, flags, noise, visibility, scent, item, eye, noise reach, quad heading, speed, steering]
func receive(s: PackedFloat32Array) -> void:
	_target = Vector3(s[0], s[1], s[2]); _target_yaw = s[3]; pitch = s[4]
	stance = ["stand", "crouch", "prone"][clampi(int(s[5]), 0, 2)]
	var f := int(s[6])
	moving = f & 1 != 0; running = f & 2 != 0; perch = {} if f & 4 != 0 else null
	aiming = f & AIMING != 0
	if lamp: lamp.visible = f & 8 != 0
	noise = s[7]; visibility = s[8]; _scent = s[9]; item = int(s[10]); eye = s[11]
	noise_reach = s[12] if s.size() > 12 else 1.0
	riding = f & RIDING != 0 and s.size() > 15
	if riding: _q = Vector3(s[13], s[14], s[15])
	if not _has:
		_has = true; global_position = _target; yaw = _target_yaw; _last_pos = _target
		_prone = 1.0 if stance == "prone" else 0.0

func held() -> String:
	return ITEMS[item - 1] if item >= 1 and item <= ITEMS.size() else ""

func _process(dt: float) -> void:
	if not _has: return
	var k := 1.0 - exp(-dt * 12.0)
	if global_position.distance_to(_target) > 8.0: global_position = _target       # teleported (fast travel, tower)
	else: global_position = global_position.lerp(_target, k)
	yaw = lerp_angle(yaw, _target_yaw, k)
	var hv := Vector2(global_position.x - _last_pos.x, global_position.z - _last_pos.z).length() / maxf(dt, 1e-4)
	_last_pos = global_position
	_speed = lerpf(_speed, hv, 1.0 - exp(-dt * 6.0))
	if riding:
		if quad == null:
			quad = ATV.new(); quad.world = world; quad.audio = sfx; get_parent().add_child(quad)
			quad.heading = _q.x; quad.global_position = global_position
		if quad.rider == null: quad.mount(self)
		quad.follow(dt, global_position, _q.x, _q.y, _q.z)
	elif quad != null and quad.rider != null: quad.dismount()
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(global_position) if cam else 0.0
	_pose(dt, d)
	# name tag: readable at a distance, hidden very far away or when the camera is right on top of it
	tag.visible = d < 400.0 and d > 1.5
	tag.text = "%s  %s" % [pname, Game.dist(d)] if d > 40.0 else pname

func _play(clip: String, blend := 0.3) -> void:
	if clip == _clip: return
	_clip = clip; anim.play(clip, blend)

func _choose_clip() -> String:
	var long := held() in LONG_GUNS
	var mv := _speed > 0.3
	var aim := aiming and long
	match stance:
		"prone": return "prone_aim" if aim else ("prone_forward" if mv else "prone_idle")
		"crouch":
			if long: return "rifle_crouch_aim" if aim and not mv else ("rifle_crouch_walk" if mv else "rifle_crouch_idle")
			return "crouch_walk" if mv else "crouch_idle"
	if aim and _speed < 1.0: return "rifle_aim"
	var pre := "rifle_" if long else ""
	if _speed > 2.4: return pre + "run"
	if mv: return pre + "walk"
	return pre + "idle"

## Sitting on the quad: seat on the seat, boots on the footboards, hands on the grips, looking where he looks.
func _pose_riding(dt: float) -> void:
	_play("idle"); anim.speed_scale = 1.0
	for b in _saved: skel.set_bone_pose_rotation(b, _saved[b])
	_saved.clear()
	anim.advance(dt + _anim_acc); _anim_acc = 0.0
	var q := quad.global_transform.basis
	body.global_transform = Transform3D(q, quad.seat_point())
	body.global_position += quad.global_transform * (ATV.SEAT + Vector3(0, 0.17, 0.05)) - _world(_bone.Hips)
	var right := q.x; var fwd := -q.z
	_turn_bone(_bone.Spine, right, -0.26); _turn_bone(_bone.Spine1, right, -0.18)
	_turn_bone(_bone.Spine1, q.y, quad.steer * 0.3)            # shoulders go round with the bars
	_turn_bone(_bone.Neck, Vector3.UP, clampf(wrapf(yaw - quad.heading, -PI, PI), -1.2, 1.2) * 0.6)
	_turn_bone(_bone.Head, Vector3.UP, clampf(wrapf(yaw - quad.heading, -PI, PI), -1.2, 1.2) * 0.4)
	_turn_bone(_bone.Head, right, 0.2 + clampf(pitch, -0.8, 0.8) * 0.5)
	var bars: Node3D = quad._parts.bars
	for side in [["Left", -1.0], ["Right", 1.0]]:
		var n: String = side[0]; var s: float = side[1]
		_reach(_bone[n + "UpLeg"], _bone[n + "Leg"], _bone[n + "Foot"], quad.global_transform * Vector3(s * 0.4, 0.45, 0.02), fwd + q.y * 0.6 + right * s * 0.45)
		_swing(_bone[n + "Foot"], _world(_bone[n + "ToeBase"]) - _world(_bone[n + "Foot"]), fwd - q.y * 0.45 + right * s * 0.12)
		var grip: Vector3 = bars.global_transform * Vector3(s * 0.29, 0.29, 0.06)
		_reach(_bone[n + "Arm"], _bone[n + "ForeArm"], _bone[n + "Hand"], grip, Vector3.DOWN + right * s * 0.8)
		_orient_hand(_bone[n + "Hand"], _bone[n + "HandMiddle1"], _bone[n + "HandIndex1"], _bone[n + "HandPinky1"], fwd - q.y * 0.25, right * -s)
	tag.position.y = 1.5
	_place_held()

func _pose(dt: float, dist: float) -> void:
	if riding and quad != null: _pose_riding(dt); return
	tag.position.y = 2.1
	var clip := _choose_clip()
	_play(clip)
	anim.speed_scale = clampf(_speed / CLIP_SPEED[clip], 0.6, 1.6) if CLIP_SPEED.has(clip) else 1.0
	body.rotation = Vector3(0.0, yaw, 0.0)
	# far away, animate less often (it can't be seen in detail); bone adjustments are made only on frames the
	# animation is applied, because they build on the animated pose
	_anim_acc += dt
	var near := dist < 120.0
	if near or _anim_acc >= 0.1:
		# undo last frame's adjustments first: the animation player skips tracks whose value hasn't changed
		for b in _saved: skel.set_bone_pose_rotation(b, _saved[b])
		_saved.clear()
		anim.advance(_anim_acc); _anim_acc = 0.0
		if near: _adjust_bones(dt)
	# prone: the clips lie forward from the hips, so slide back until the head is over the player's position
	_prone = move_toward(_prone, 1.0 if stance == "prone" else 0.0, dt * 2.0)
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	if _prone > 0.0:
		var head := _world(_bone.Head) - body.global_position
		var ahead := head.dot(fwd)
		body.position = body.position.lerp(-fwd * maxf(ahead, 0.0) * _prone, 1.0 - exp(-dt * 8.0))
	else:
		body.position = Vector3.ZERO
	_place_held()

## Skeleton-space position of a bone, in world space.
func _world(b: int) -> Vector3:
	return skel.global_transform * skel.get_bone_global_pose(b).origin

func _to_skel_dir(v: Vector3) -> Vector3:
	return (skel.global_transform.basis.inverse() * v).normalized()

## Rotates a bone (and everything below it) by `rot`, a rotation in skeleton space. Only the bone's local rotation
## changes (never its position), and the animated value is saved so it can be restored.
func _rotate_bone(b: int, rot: Basis) -> void:
	if b < 0: return
	if not _saved.has(b): _saved[b] = skel.get_bone_pose_rotation(b)
	var parent := skel.get_bone_parent(b)
	var pb := skel.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	var local := Basis(skel.get_bone_pose_rotation(b))
	skel.set_bone_pose_rotation(b, (pb.inverse() * rot * pb * local).orthonormalized().get_rotation_quaternion())
	skel.force_update_all_bone_transforms()

## Rotates a bone (and everything below it) about a world axis.
func _turn_bone(b: int, axis_world: Vector3, angle: float) -> void:
	if b < 0 or absf(angle) < 1e-4: return
	_rotate_bone(b, Basis(_to_skel_dir(axis_world), angle))

func _adjust_bones(dt: float) -> void:
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var what := held()
	var p := clampf(pitch, -1.1, 1.1)
	# look up/down: a long gun is aimed with the shoulders, otherwise mostly the head turns
	if what in LONG_GUNS and stance != "prone":
		_turn_bone(_bone.Spine1, right, p * 0.35)
		_turn_bone(_bone.Spine2, right, p * 0.35)
		_turn_bone(_bone.Head, right, p * 0.2)
	else:
		_turn_bone(_bone.Spine2, right, p * 0.15)
		_turn_bone(_bone.Head, right, p * (0.55 if stance != "prone" else 0.3))
	_raise = move_toward(_raise, 1.0 if aiming and what == "binoculars" else 0.0, dt * 3.0)
	if what == "binoculars" and stance != "prone": _hold_binoculars(right)

# ------------------------------------------------------------ hands

## Two-bone arm IK: puts the wrist on `target` (world) with the elbow bent toward `pole`.
func _reach(upper: int, lower: int, hand: int, target: Vector3, pole: Vector3) -> void:
	var s := _world(upper); var e := _world(lower); var h := _world(hand)
	var l1 := s.distance_to(e); var l2 := e.distance_to(h)
	var to := target - s
	var d := clampf(to.length(), 0.05, (l1 + l2) * 0.999)
	var dir := to.normalized()
	var a := (l1 * l1 + d * d - l2 * l2) / (2.0 * d)
	var hgt := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var bend := (pole - dir * pole.dot(dir)).normalized()
	var e2 := s + dir * a + bend * hgt
	_swing(upper, e - s, e2 - s)
	var e_now := _world(lower); var h_now := _world(hand)
	_swing(lower, h_now - e_now, (s + dir * d) - e_now)

## Turns a hand so its fingers point along `fingers` and its thumb side (pinky knuckle -> index knuckle) faces `thumb_side`.
func _orient_hand(hand: int, middle: int, index: int, pinky: int, fingers: Vector3, thumb_side: Vector3) -> void:
	_swing(hand, _world(middle) - _world(hand), fingers)
	var axis := fingers.normalized()
	var cur := _world(index) - _world(pinky); cur -= axis * cur.dot(axis)
	var want := thumb_side - axis * thumb_side.dot(axis)
	if cur.length() < 1e-4 or want.length() < 1e-4: return
	var ang := cur.normalized().signed_angle_to(want.normalized(), axis)
	_rotate_bone(hand, Basis(_to_skel_dir(axis), ang))

## Rotates bone `b` so that world direction `from` turns onto `to`.
func _swing(b: int, from: Vector3, to: Vector3) -> void:
	if from.length() < 1e-5 or to.length() < 1e-5: return
	var f := _to_skel_dir(from); var t := _to_skel_dir(to)
	var axis := f.cross(t)
	if axis.length() < 1e-6: return
	_rotate_bone(b, Basis(axis.normalized(), f.angle_to(t)))

## Where the binoculars are: at the chest, or at the eyes (blend by _raise). Returns [centre, forward, up].
func _bino_frame() -> Array:
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var look := fwd.rotated(right, clampf(pitch, -1.0, 1.0))
	var chest := _world(_bone.Spine2) + fwd * 0.26 - Vector3.UP * 0.1
	var eyes := _world(_bone.Head) + Vector3.UP * 0.09 + fwd * 0.07 + look * 0.1     # eyepieces just in front of the eyes
	var t := _raise * _raise * (3.0 - 2.0 * _raise)
	var f := fwd.rotated(right, -0.45).lerp(look, t).normalized()
	return [chest.lerp(eyes, t), f, right.cross(f).normalized()]

func _hold_binoculars(right: Vector3) -> void:
	var fr := _bino_frame()
	var c: Vector3 = fr[0]; var f: Vector3 = fr[1]; var up: Vector3 = fr[2]
	# a hand round each barrel: palms facing in, fingers along the barrels, thumbs on top; elbows down and a little out
	for side in [-1.0, 1.0]:
		var wrist: Vector3 = c + right * side * 0.068 - f * 0.075 - up * 0.012
		var pole: Vector3 = Vector3.DOWN + right * side * 0.35 + f * 0.15
		var fingers: Vector3 = (f + right * -side * 0.25).normalized()
		if side > 0.0:
			_reach(_bone.RightArm, _bone.RightForeArm, _bone.RightHand, wrist, pole)
			_orient_hand(_bone.RightHand, _bone.RightHandMiddle1, _bone.RightHandIndex1, _bone.RightHandPinky1, fingers, up)
		else:
			_reach(_bone.LeftArm, _bone.LeftForeArm, _bone.LeftHand, wrist, pole)
			_orient_hand(_bone.LeftHand, _bone.LeftHandMiddle1, _bone.LeftHandIndex1, _bone.LeftHandPinky1, fingers, up)

func _palm(hand: int, finger: int) -> Vector3:
	return _world(hand).lerp(_world(finger), 0.55)

func _model_for(what: String) -> Node3D:
	if _held.has(what): return _held[what]
	var m: Node3D = null
	match what:
		"rifle":
			m = Node3D.new()
			var r: Node3D = RIFLE.instantiate()
			r.rotation_degrees = Vector3(0, 90, 0)          # barrel from +X to -Z
			r.position = Vector3(0, 0.035, -0.31)           # pistol grip on the origin
			m.add_child(r)
			var bullet := r.find_child("bolt_action_rifle_7_62_bullet_54mm", true, false)
			if bullet: bullet.visible = false
		"shotgun", "revolver", "compound", "recurve": m = ViewModels.build(what)
		"ar15", "r700", "lever", "muzzle", "xbow": m = Node3D.new(); m.add_child(load(ViewModels.SK + what + ".glb").instantiate())   # grip on the origin
		"binoculars": m = ViewModels.build_binoculars()
		"call": m = ViewModels.build("call_deer")
		"spray": m = ViewModels.build("scent_spray")
	if m:
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			mi.layers = 1; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.visibility_range_end = 150.0
		add_child(m)
	_held[what] = m
	return m

## Puts the held item in the hands (every frame, from the current pose). Models point down -Z with the grip at the origin.
func _place_held() -> void:
	var what := held() if not riding else ""          # slung while he drives
	for k in _held:
		if _held[k]: _held[k].visible = k == what
	var m := _model_for(what) if what != "" else null
	if m == null: return
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var origin: Vector3; var f: Vector3; var up := Vector3.UP
	var rp := _palm(_bone.RightHand, _bone.RightHandMiddle1)
	var lp := _palm(_bone.LeftHand, _bone.LeftHandMiddle1)
	match what:
		"rifle", "shotgun", "ar15", "r700", "lever", "muzzle", "xbow":
			origin = rp; f = (lp - rp).normalized()
			if f.dot(fwd) < -0.2 and stance != "prone": f = fwd       # a clip with the hands crossed: keep the muzzle forward
		"binoculars":
			var fr := _bino_frame()
			origin = fr[0]; f = fr[1]; up = fr[2]
			if stance == "prone": origin = lp.lerp(rp, 0.5); f = fwd
		"compound", "recurve":
			origin = lp; f = fwd
			up = (_world(_bone.LeftHand) - _world(_bone.LeftForeArm)).normalized() * -1.0
		_:
			origin = rp; f = (_world(_bone.RightHandMiddle1) - _world(_bone.RightHand)).normalized()
			up = (_world(_bone.RightHandThumb1) - _world(_bone.RightHand)).normalized()
	var z := -f
	var x := up.cross(z)
	if x.length() < 1e-3: x = Vector3.RIGHT.cross(z)
	x = x.normalized()
	m.global_transform = Transform3D(Basis(x, z.cross(x), z), origin)
