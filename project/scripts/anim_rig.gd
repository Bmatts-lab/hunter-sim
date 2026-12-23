extends SkeletonModifier3D
class_name AnimalRig
## Runs after an animal's animation clip: plants its feet on the real ground (two-bone leg IK), and turns its
## head and neck toward what it is watching. The static part bakes the clips the models don't come with:
## trots and gallops for the coyote, fox and raccoon, and the limp collapse of animals with no death clip.

## Bone name starts (the exporters add a number): the root of the body, spine, neck (with the head last),
## tail, and the legs as [collarbone, hip, knee, wrist or hock, end], hind left, hind right, front left, front right.
const BODY := {
	"coyote": {"root": "Pelvis", "spine": ["Spine1", "Spine2"], "neck": ["Neck1", "Neck2", "Neck3", "Head"], "tail": ["Tail1", "Tail2", "Tail3"],
		"legs": [["", "LegBL1", "LegBL2", "LegBL3", "LegBLAnkle"], ["", "LegBR1", "LegBR2", "LegBR3", "LegBRAnkle"],
			["LegFLCollarbone", "LegFL1", "LegFL2", "LegFL3", "LegFLAnkle"], ["LegFRCollarbone", "LegFR1", "LegFR2", "LegFR3", "LegFRAnkle"]]},
	"raccoon": {"root": "Root_M", "spine": ["Spine1_M"], "neck": ["Neck_M", "Neck1_M", "Neck2_M", "Head_M"], "tail": ["Tail0_M", "Tail1_M", "Tail2_M"],
		"legs": [["", "backHip_L", "backKnee_L", "backAnkle_L", "backToes1_L"], ["", "backHip_R", "backKnee_R", "backAnkle_R", "backToes1_R"],
			["frontRump_L", "frontHip_L", "frontKnee_L", "frontAnkle_L", "frontToes1_L"], ["frontRump_R", "frontHip_R", "frontKnee_R", "frontAnkle_R", "frontToes1_R"]]},
	"bobcat": {"root": "spine", "spine": ["spine.001", "spine.002"], "neck": ["spine.004", "spine.005", "spine.006"], "tail": [],
		"legs": [["", "thigh.L", "shin.L", "", "foot.L"], ["", "thigh.R", "shin.R", "", "foot.R"],
			["shoulder.L", "upper_arm.L", "forearm.L", "", "hand.L"], ["shoulder.R", "upper_arm.R", "forearm.R", "", "hand.R"]]},
	"deer": {"root": "RigPelvis", "spine": ["RigSpine1", "RigSpine2"], "neck": ["RigNeck1", "RigNeck2", "RigNeck3", "RigHead"], "tail": [],
		"legs": [["", "RigLBLeg1", "RigLBLeg2", "RigLBLeg3", "RigLBLegAnkle"], ["", "RigRBLeg1", "RigRBLeg2", "RigRBLeg3", "RigRBLegAnkle"],
			["RigLFLegCollarbone", "RigLFLeg1", "RigLFLeg2", "RigLFLeg3", "RigLFLegAnkle"], ["RigRFLegCollarbone", "RigRFLeg1", "RigRFLeg2", "RigRFLeg3", "RigRFLegAnkle"]]},
	"turkey": {"root": "Back.001", "spine": [], "neck": ["Nexk", "Nexk.001", "Nexk.002", "Nexk.003", "Head"], "tail": [], "legs": []},
}
const ALIAS := {"fox": "coyote", "elk": "deer", "bear": "deer", "moose": "deer", "pronghorn": "deer", "bighorn": "deer"}

## Gaits baked for a model that only has a walk. from: ground speed at size 1 where it starts; T: seconds a stride;
## duty: share of it a foot is down; stroke, lift, bob: in leg lengths; phase: when each foot lands (legs as above);
## arch: how far the back bends (radians); drop: how low it runs; neck: head carried lower and further out; tail: raised.
const GAITS := {
	"coyote": {
		"gait_trot": {"from": 2.4, "T": 0.44, "duty": 0.42, "stroke": 0.95, "lift": 0.17, "bob": 0.022, "phase": [0.0, 0.5, 0.5, 0.0], "arch": 0.03, "drop": 0.03, "neck": 0.12, "tail": 0.25, "hop": 2.0},
		"gait_gallop": {"from": 6.5, "T": 0.36, "duty": 0.22, "stroke": 1.3, "lift": 0.34, "bob": 0.07, "phase": [0.0, 0.09, 0.44, 0.55], "arch": 0.2, "drop": 0.05, "neck": 0.3, "tail": 0.75, "hop": 1.0}},
	"fox": {
		"gait_trot": {"from": 1.7, "T": 0.40, "duty": 0.41, "stroke": 1.0, "lift": 0.18, "bob": 0.02, "phase": [0.0, 0.5, 0.5, 0.0], "arch": 0.03, "drop": 0.03, "neck": 0.1, "tail": 0.35, "hop": 2.0},
		"gait_gallop": {"from": 4.4, "T": 0.32, "duty": 0.2, "stroke": 1.35, "lift": 0.36, "bob": 0.08, "phase": [0.0, 0.08, 0.42, 0.52], "arch": 0.22, "drop": 0.05, "neck": 0.25, "tail": 0.85, "hop": 1.0}},
	"raccoon": {
		"gait_trot": {"from": 1.0, "T": 0.42, "duty": 0.45, "stroke": 0.95, "lift": 0.2, "bob": 0.03, "phase": [0.0, 0.5, 0.5, 0.0], "arch": 0.05, "drop": 0.0, "neck": 0.0, "tail": 0.1, "hop": 2.0},
		"gait_gallop": {"from": 2.3, "T": 0.38, "duty": 0.29, "stroke": 1.3, "lift": 0.36, "bob": 0.12, "phase": [0.0, 0.07, 0.48, 0.56], "arch": 0.28, "drop": 0.0, "neck": 0.1, "tail": 0.3, "hop": 1.0}},
}

static func body_of(base: String) -> Dictionary:
	return BODY[ALIAS.get(base, base)]

## Bone called `start`, with or without the exporter's _number.
static func bone(s: Skeleton3D, start: String) -> int:
	if start == "": return -1
	var i := s.find_bone(start)
	if i >= 0: return i
	for b in s.get_bone_count():
		var n := s.get_bone_name(b)
		if n.begins_with(start + "_") and n.substr(start.length() + 1).is_valid_int(): return b
	return -1

static func bones_of(s: Skeleton3D, names: Array) -> Array:
	var out := []
	for n in names:
		var b := bone(s, n)
		if b >= 0: out.append(b)
	return out

static func leg_bones(s: Skeleton3D, base: String) -> Array:
	var out := []
	for l in body_of(base).legs:
		var r := []
		for n in l: r.append(bone(s, n))
		if r[1] >= 0 and r[2] >= 0 and r[4] >= 0: out.append(r)
	return out

# ------------------------------------------------------------ posing (all in skeleton space)
static func turn_bone(s: Skeleton3D, b: int, q: Quaternion) -> void:
	var g := s.get_bone_global_pose(b)
	g.basis = Basis(q) * g.basis
	s.set_bone_global_pose(b, g)

## Bend a leg so that its end reaches `t`. The lower leg keeps its own shape; only the hip and the knee turn.
static func reach(s: Skeleton3D, hip: int, knee: int, end: int, t: Vector3) -> void:
	var h := s.get_bone_global_pose(hip).origin; var k := s.get_bone_global_pose(knee).origin; var e := s.get_bone_global_pose(end).origin
	var a := (k - h).length(); var b := (e - k).length()
	if a < 1e-6 or b < 1e-6: return
	var r := clampf((t - h).length(), absf(a - b) * 1.05 + 1e-6, (a + b) * 0.995)
	var axis := (h - k).normalized().cross((e - k).normalized())
	if axis.length() > 0.01:
		var cur := (h - k).angle_to(e - k)
		var want := acos(clampf((a * a + b * b - r * r) / (2.0 * a * b), -1.0, 1.0))
		turn_bone(s, knee, Quaternion(axis.normalized(), want - cur))
		e = s.get_bone_global_pose(end).origin
	var from := (e - h).normalized(); var to := (t - h).normalized()
	if from.dot(to) < 0.99999 and from.dot(to) > -0.999: turn_bone(s, hip, Quaternion(from, to))

# ------------------------------------------------------------ baking the missing clips
## Model-space rotation about a model-space axis, as a skeleton-space quaternion.
static func _mq(x: Transform3D, axis: Vector3, ang: float) -> Quaternion:
	return Quaternion((x.basis.inverse() * axis).normalized(), ang * signf(x.basis.determinant()))

## Every bone's local pose right now.
static func _grab(s: Skeleton3D) -> Array:
	var out := []
	for b in s.get_bone_count(): out.append([s.get_bone_pose_position(b), s.get_bone_pose_rotation(b), s.get_bone_pose_scale(b)])
	return out

static func _put(s: Skeleton3D, pose: Array) -> void:
	for b in pose.size():
		s.set_bone_pose_position(b, pose[b][0]); s.set_bone_pose_rotation(b, pose[b][1]); s.set_bone_pose_scale(b, pose[b][2])

## A clip from a list of whole-skeleton poses at the given times, with a track for everything `like` animates.
static func _clip(s: Skeleton3D, like: Animation, frames: Array, times: Array, loop: bool, length: float) -> Animation:
	var an := Animation.new()
	an.length = length; an.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var node := ""
	var have := {}
	for t in like.get_track_count():
		var p := str(like.track_get_path(t))
		var b := s.find_bone(p.get_slice(":", 1)) if ":" in p else -1
		if b < 0: continue
		node = p.get_slice(":", 0); have["%d|%d" % [b, like.track_get_type(t)]] = true
	var kinds := [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]
	for b in s.get_bone_count():
		for k in 3:
			var moves := false
			if k < 2:
				for f in frames:
					if not f[b][k].is_equal_approx(frames[0][b][k]): moves = true; break
			if not moves and not have.has("%d|%d" % [b, kinds[k]]): continue
			var t := an.add_track(kinds[k])
			an.track_set_path(t, NodePath("%s:%s" % [node, s.get_bone_name(b)]))
			an.track_set_interpolation_loop_wrap(t, loop)
			if not moves: an.track_insert_key(t, 0.0, frames[0][b][k]); continue
			for i in frames.size(): an.track_insert_key(t, times[i], frames[i][b][k])
	return an

## Bake the gaits and the collapse for a model standing in the tree (already oriented like the game places it, at
## size 1). x: skeleton -> model space (metres, facing +Z). Returns {clip: [m/s at size 1, from]} for the gaits.
static func bake(base: String, s: Skeleton3D, ap: AnimationPlayer, x: Transform3D, walk: String, stand: String, stand_t: float) -> Dictionary:
	var lib := ap.get_animation_library("")
	var like := ap.get_animation(walk)
	# where each foot belongs: the middle of its travel in the walk, at the height it has on the ground
	var feet := []
	var lb0 := leg_bones(s, base)
	for l in lb0: feet.append(Vector3(0, 1e9, 0))
	ap.play(walk)
	for i in 24:
		ap.seek(like.length * i / 24.0, true)
		for li in lb0.size():
			var fp := x * s.get_bone_global_pose(lb0[li][4]).origin
			feet[li] = Vector3(feet[li].x + fp.x / 24.0, minf(feet[li].y, fp.y), feet[li].z + fp.z / 24.0)
	ap.play(stand); ap.seek(stand_t, true); ap.pause()
	var pose := _grab(s)
	var body := body_of(base)
	var lb := leg_bones(s, base)
	var root := bone(s, body.root); var spine := bones_of(s, body.spine); var nk := bones_of(s, body.neck); var tail := bones_of(s, body.tail)
	# the standing legs: hip and foot places in model space, left and right made even
	var hips := []; var ll := 0.0
	for l in lb:
		hips.append(x * s.get_bone_global_pose(l[1]).origin)
	for i in range(0, lb.size(), 2):
		var z: float = (feet[i].z + feet[i + 1].z) * 0.5; var y: float = minf(feet[i].y, feet[i + 1].y)
		for j in [i, i + 1]: feet[j] = Vector3(feet[j].x, y, z)
	for i in lb.size(): ll += (hips[i] - feet[i]).length() / lb.size()
	var paces := {}
	var xi := x.affine_inverse()
	if lb.size():
		# stand it square on all four feet (some models' idle clips start in mid-step), breathing gently
		for li in lb.size():
			if lb[li][3] >= 0: s.set_bone_pose_rotation(lb[li][3], s.get_bone_rest(lb[li][3]).basis.get_rotation_quaternion())
			var st: Vector3 = feet[li]; st.z += ll * (0.05 if li % 2 else -0.05)
			reach(s, lb[li][1], lb[li][2], lb[li][4], xi * st)
		pose = _grab(s)
		if not lib.has_animation("stand_square"):
			var sf := []; var st_t := []
			for i in 9:
				_put(s, pose)
				var br := sin(TAU * i / 8.0)
				if nk.size() > 1: turn_bone(s, nk[0], _mq(x, Vector3.RIGHT, 0.03 * br)); turn_bone(s, nk[-1], _mq(x, Vector3.RIGHT, -0.02 * br))
				if tail.size(): turn_bone(s, tail[0], _mq(x, Vector3.UP, 0.05 * br))
				sf.append(_grab(s)); st_t.append(i * 0.4)
			lib.add_animation("stand_square", _clip(s, like, sf, st_t, true, 3.2))
	for g_name in GAITS.get(base, {}):
		var g: Dictionary = GAITS[base][g_name]
		paces[g_name] = [g.stroke * ll / (g.duty * g.T), g.from]
		if lib.has_animation(g_name): continue
		var frames := []; var times := []
		var hop: float = g.hop
		var gallop := hop < 1.5
		for i in 25:
			var ph := i / 24.0
			_put(s, pose)
			# the back: arched (feet gathered under) just before the hind feet land, stretched as the front feet reach
			var arch: float = g.arch * cos(TAU * (ph - 0.9))
			var bob: float = ll * g.bob * ((cos(TAU * (ph - 0.9)) * 0.7 + cos(2.0 * TAU * (ph - 0.9)) * 0.3) if gallop else cos(2.0 * TAU * (ph - 0.22)))
			var rock: float = 0.09 * cos(TAU * (ph - 0.38)) if gallop else 0.0          # nose up as the front end reaches
			var rg := s.get_bone_global_pose(root)
			rg.origin += xi.basis * Vector3(0.0, bob - g.drop * ll - rock * ll * 0.45, 0.0)
			s.set_bone_global_pose(root, rg)
			turn_bone(s, root, _mq(x, Vector3.RIGHT, -arch - rock))
			for b in spine: turn_bone(s, b, _mq(x, Vector3.RIGHT, arch * 1.6 / spine.size()))
			if nk.size() > 1:
				turn_bone(s, nk[0], _mq(x, Vector3.RIGHT, g.neck - arch * 0.5 + rock))
				turn_bone(s, nk[-1], _mq(x, Vector3.RIGHT, -g.neck * 0.8))          # eyes stay on the way ahead
			for ti in tail.size(): turn_bone(s, tail[ti], _mq(x, Vector3.RIGHT, (g.tail if ti == 0 else 0.0) + 0.1 * sin(TAU * (ph - 0.15 * ti))))
			for li in lb.size():
				var l: Array = lb[li]
				var front := li >= 2
				var p := fposmod(ph - float(g.phase[li]), 1.0)
				var duty: float = g.duty; var stroke: float = g.stroke * ll
				var off := Vector3.ZERO; var sw := 0.0
				if p < duty:
					var u := p / duty
					off.z = stroke * (0.5 - u)
					off.y = ll * 0.05 * pow(u, 4.0)
				else:
					var u := (p - duty) / (1.0 - duty)
					off.z = stroke * (-0.5 + u - sin(TAU * u) / TAU * 0.75)
					sw = sin(PI * u)
					off.y = ll * (0.05 * (1.0 - u) + g.lift * pow(sw, 1.3) * (1.15 - 0.3 * u))
				var bend: float = sw * clampf(g.lift * 2.6, 0.0, 1.0)
				if l[0] >= 0: turn_bone(s, l[0], _mq(x, Vector3.RIGHT, -0.22 * off.z / (0.5 * stroke) * minf(1.0, g.stroke)))
				if l[3] >= 0: turn_bone(s, l[3], _mq(x, Vector3.RIGHT, bend * (1.0 if front else -0.45)))
				var to: Vector3 = feet[li] + off
				to.x = lerpf(feet[li].x, 0.0, 0.25)              # feet fall closer to the middle line at speed
				reach(s, l[1], l[2], l[4], xi * to)
				# the paw hangs while it swings
				turn_bone(s, l[4], _mq(x, Vector3.RIGHT, 0.6 * bend))
			frames.append(_grab(s)); times.append(ph * g.T)
		lib.add_animation(g_name, _clip(s, like, frames, times, true, g.T))
	for side in [-1.0, 1.0]:
		var c_name := "collapse_l" if side < 0.0 else "collapse_r"       # which side ends up underneath
		if lib.has_animation(c_name): continue
		var frames := []; var times := []
		# [time, fold: legs give way, limp: lying on its side with everything slack]
		for k in [[0.0, 0.0, 0.0], [0.12, 0.55, 0.0], [0.26, 1.0, 0.12], [0.45, 0.7, 0.7], [0.6, 0.35, 1.08], [0.74, 0.3, 0.96], [0.9, 0.28, 1.0]]:
			_put(s, pose)
			var fold: float = k[1]; var limp: float = k[2]
			for b in spine: turn_bone(s, b, _mq(x, Vector3.UP, side * 0.06 * limp) * _mq(x, Vector3.RIGHT, 0.08 * limp))
			for ni in nk.size():
				# the head drops as it goes down, then lies over on the down side
				turn_bone(s, nk[ni], _mq(x, Vector3.UP, side * -0.5 * limp / nk.size()) * _mq(x, Vector3.RIGHT, (0.5 * fold * (1.0 - limp) + 0.5 * limp) / nk.size()))
			for ti in tail.size(): turn_bone(s, tail[ti], _mq(x, Vector3.RIGHT, 0.2 * limp))
			for li in lb.size():
				var l: Array = lb[li]
				var front := li >= 2
				var low: bool = (li % 2 == 0) == (side > 0.0)          # legs of the side underneath lie a little straighter
				var hip := x * s.get_bone_global_pose(l[1]).origin
				var to: Vector3 = feet[li].lerp(hip, 0.36 * fold)
				to.z += ll * limp * ((0.3 if low else 0.16) if front else (-0.2 if low else -0.06))
				to.x -= side * ll * 0.32 * limp * (0.0 if low else 1.0)       # the upper legs hang down over the lower ones
				if l[3] >= 0: turn_bone(s, l[3], _mq(x, Vector3.RIGHT, (0.35 * fold + 0.15 * limp) * (1.0 if front else -0.5)))
				reach(s, l[1], l[2], l[4], xi * to)
				turn_bone(s, l[4], _mq(x, Vector3.RIGHT, 0.5 * limp))
			frames.append(_grab(s)); times.append(k[0])
		lib.add_animation(c_name, _clip(s, like, frames, times, false, 0.9))
	return paces

# ------------------------------------------------------------ live: feet and head
var d                              # the Deer it belongs to
var sk: Skeleton3D
var legs := []                     # [hip, knee, end]
var neck := []
var lift: Array[float] = []        # smoothed height change of each foot (m)
var foot_w := 0.0
var body_dy := 0.0                 # how far the body is lowered so the downhill feet reach
var yaw := 0.0
var pitch := 0.0
var leg_len := 0.5                 # world metres
var foot_at := {}                  # test aid: foot bone -> height it still misses its place by
var cache := {}                    # bone -> posed origin (skeleton space): hit zones follow the turned head

func setup(deer, skeleton: Skeleton3D) -> void:
	d = deer; sk = skeleton
	for l in leg_bones(sk, d.sp.base): legs.append([l[1], l[2], l[4]]); lift.append(0.0)
	neck = bones_of(sk, body_of(d.sp.base).neck)
	if legs.size():
		var sc: Vector3 = sk.global_transform.basis.get_scale().abs()
		leg_len = (sk.get_bone_global_rest(legs[0][0]).origin - sk.get_bone_global_rest(legs[0][2]).origin).length() * sc.y
	active = false

func set_on(on: bool) -> void:
	if on == active: return
	active = on
	if not on: cache.clear(); foot_w = 0.0; body_dy = 0.0; yaw = 0.0; pitch = 0.0

func _process_modification_with_delta(dt: float) -> void:
	if d == null or d.dead: return
	var world = d.world
	var x := sk.global_transform; var xi := x.affine_inverse()
	var dx: Transform3D = d.global_transform; var dxi := dx.affine_inverse()
	# feet: each one moves up or down by how far the real ground is from the flat the clip was made for
	var down: bool = d.cur_anim.begins_with("Lying")
	var wet: bool = world.height_at(dx.origin.x, dx.origin.z) < world.WATER_LEVEL - 0.25
	foot_w = move_toward(foot_w, 0.0 if down or wet else 1.0, dt * 2.5)
	var ease_k := 1.0 - exp(-dt * 16.0)
	var lowest := 0.0
	if foot_w > 0.01:
		var lim := leg_len * 0.4
		for i in legs.size():
			var l: Array = legs[i]
			var eg := sk.get_bone_global_pose(l[2])
			var w := x * eg.origin
			var lp := dxi * w
			var flat := dx * Vector3(lp.x, 0.0, lp.z)
			var raw: float = world.height_at(w.x, w.z) - flat.y
			lowest = minf(lowest, raw)
			lift[i] = lerpf(lift[i], clampf(raw - body_dy, -lim, lim), ease_k)
			var dy := lift[i] * foot_w
			foot_at[l[2]] = Vector3(0, raw - body_dy - dy, 0)
			if absf(dy) < 0.004: continue
			reach(sk, l[0], l[1], l[2], xi * (w + Vector3(0.0, dy, 0.0)))
			var ng := sk.get_bone_global_pose(l[2])
			ng.basis = eg.basis                         # the hoof or paw keeps its own angle
			sk.set_bone_global_pose(l[2], ng)
	body_dy = lerpf(body_dy, clampf(lowest * 0.6, -leg_len * 0.22, 0.0) * foot_w, 1.0 - exp(-dt * 6.0))
	# head: first the eyes and ears come round, then (Deer.tick) the body
	var want_yaw := 0.0; var want_pitch := 0.0
	var at = d.look_at_point()
	if at != null:
		var to: Vector3 = dx.basis.inverse() * (at - d.bone_pos("RigHead_00"))
		want_yaw = clampf(atan2(to.x, to.z), -1.25, 1.25)
		want_pitch = clampf(-atan2(to.y, Vector2(to.x, to.z).length()), -0.35, 0.35)
	yaw = lerpf(yaw, want_yaw, 1.0 - exp(-dt * 5.0)); pitch = lerpf(pitch, want_pitch, 1.0 - exp(-dt * 5.0))
	if neck.size() and (absf(yaw) > 0.01 or absf(pitch) > 0.01):
		var up := (xi.basis * dx.basis.y).normalized(); var right := (xi.basis * dx.basis.x).normalized()
		var sg := signf(x.basis.determinant())
		var q := Quaternion(up, sg * yaw / neck.size()) * Quaternion(right, sg * pitch / neck.size())
		for b in neck: turn_bone(sk, b, q)
	for k in d.bones:
		var b: int = d.bones[k]
		if b >= 0: cache[b] = sk.get_bone_global_pose(b).origin
