extends Node3D
class_name AnimalManager
## Spawns and runs the reserve's game animals (black-tailed deer, Roosevelt elk, black bear):
## animated models, senses (sight/hearing/scent vs wind), herd behaviour, calls,
## skeleton-driven hit zones, blood-loss wounds and blood trails.

signal snort(animal)            # alarm call
signal hooves(animal)           # crashing away through cover
signal spooked(animal, cause)   # cause: "scent", "sight", "sound", "shot"
signal called(animal, kind)     # contact calls made by undisturbed animals
signal floated(animal)          # died in water: the carcass floats and drifts ashore
signal stomped(animal)          # a suspicious deer or elk stamping a hoof
signal stepped(animal)          # a footfall of a calm animal close to the hunter (audio only)

const DOE_SCENE := preload("res://assets/sketchfab/doe.glb")
const ELK_SCENE := preload("res://assets/sketchfab/elk.glb")
## Moose, pronghorn and bighorn (0.21): the same skeleton and clips as the elk, prepared by tools/build_big_game.py
const MOOSE_SCENE := preload("res://assets/sketchfab/moose.glb")
const PRONGHORN_SCENE := preload("res://assets/sketchfab/pronghorn.glb")
const BIGHORN_SCENE := preload("res://assets/sketchfab/bighorn.glb")
const BEAR_SCENE := preload("res://assets/sketchfab/bear.glb")
const TURKEY_SCENE := preload("res://assets/sketchfab/turkey.glb")
## Night predators (v0.10, the predator map). Non-commercial demo models: see CREDITS.md, replace before selling.
const FOX_SCENE := preload("res://assets/noncommercial/fox.glb")
const COYOTE_SCENE := preload("res://assets/noncommercial/coyote.glb")
const RACCOON_SCENE := preload("res://assets/noncommercial/raccoon.glb")
const BOBCAT_SCENE := preload("res://assets/sketchfab/bobcat.glb")           # CC BY (see CREDITS.md)
const TURKEY_WALK := "Turkey Armature|Turkey Walking Feathers Down"
const TURKEY_STRUT := "Turkey Armature|Turkey Walking Feathers Spread"
## "base" picks the model, animations and voice; variants differ in size, coat, senses and value.
const SPECIES := {
	"deer": {"key": "deer", "base": "deer", "name": "Black-tailed Deer", "male": "Buck", "female": "Doe", "base_pay": 260, "head": "RigHead_00", "tough": 1.0,
		"weight_m": [55.0, 110.0], "weight_f": [38.0, 70.0], "scale": [0.82, 1.1], "zone": 1.0, "offset_z": 0.28, "eye_h": 1.3, "antler": [0.55, 0.8],
		"walk": 1.3, "trot": 4.5, "run": 12.5, "sight": 140.0, "hearing": 1.0, "smell": 140.0, "group": 5.0, "male_ratio": 0.45, "print": 1.0},
	"mule": {"key": "mule", "base": "deer", "name": "Mule Deer", "male": "Buck", "female": "Doe", "base_pay": 310, "head": "RigHead_00", "tough": 1.15,
		"weight_m": [70.0, 135.0], "weight_f": [45.0, 82.0], "scale": [0.92, 1.2], "zone": 1.0, "offset_z": 0.28, "eye_h": 1.4, "antler": [0.7, 1.0], "tint": Color(0.93, 0.87, 0.8),
		"walk": 1.3, "trot": 4.5, "run": 12.5, "sight": 160.0, "hearing": 1.0, "smell": 140.0, "group": 6.0, "male_ratio": 0.45, "print": 1.12},
	"whitetail": {"key": "whitetail", "base": "deer", "name": "White-tailed Deer", "male": "Buck", "female": "Doe", "base_pay": 275, "head": "RigHead_00", "tough": 1.0,
		"weight_m": [60.0, 125.0], "weight_f": [40.0, 75.0], "scale": [0.86, 1.14], "zone": 1.0, "offset_z": 0.28, "eye_h": 1.35, "antler": [0.68, 0.98], "tint": Color(1.0, 0.86, 0.72),
		"walk": 1.3, "trot": 4.5, "run": 13.0, "sight": 140.0, "hearing": 1.1, "smell": 150.0, "group": 5.0, "male_ratio": 0.45, "print": 1.03},
	"elk": {"key": "elk", "base": "elk", "name": "Roosevelt Elk", "male": "Bull", "female": "Cow", "base_pay": 520, "head": "RigHead_00", "tough": 1.7,
		"weight_m": [300.0, 480.0], "weight_f": [220.0, 300.0], "scale": [0.92, 1.2], "zone": 1.5, "offset_z": 0.0, "eye_h": 1.9,
		"walk": 1.4, "trot": 5.0, "run": 13.0, "sight": 150.0, "hearing": 1.0, "smell": 150.0, "group": 9.0, "male_ratio": 0.3, "print": 1.6},
	"rm_elk": {"key": "rm_elk", "base": "elk", "name": "Rocky Mountain Elk", "male": "Bull", "female": "Cow", "base_pay": 500, "head": "RigHead_00", "tough": 1.6,
		"weight_m": [280.0, 430.0], "weight_f": [200.0, 275.0], "scale": [0.88, 1.15], "zone": 1.5, "offset_z": 0.0, "eye_h": 1.85, "tint": Color(1.0, 0.94, 0.82),
		"walk": 1.4, "trot": 5.0, "run": 13.0, "sight": 165.0, "hearing": 1.0, "smell": 150.0, "group": 10.0, "male_ratio": 0.3, "print": 1.55},
	"moose": {"key": "moose", "base": "moose", "name": "Moose", "male": "Bull", "female": "Cow", "base_pay": 1000, "head": "RigHead_00", "tough": 2.0,
		"weight_m": [320.0, 560.0], "weight_f": [270.0, 390.0], "scale": [0.96, 1.18], "zone": 1.35, "lift": 0.25, "offset_z": 0.0, "eye_h": 1.6, "tint_f": Color(1.2, 1.17, 1.1), "cover": 0.5,
		"walk": 1.3, "trot": 4.5, "run": 13.0, "sight": 110.0, "hearing": 1.2, "smell": 170.0, "group": 1.0, "male_ratio": 0.5, "print": 2.0},
	"pronghorn": {"key": "pronghorn", "base": "pronghorn", "name": "Pronghorn", "male": "Buck", "female": "Doe", "base_pay": 290, "head": "RigHead_00", "tough": 0.9,
		"weight_m": [42.0, 62.0], "weight_f": [34.0, 50.0], "scale": [0.58, 0.68], "zone": 1.2, "offset_z": 0.0, "eye_h": 1.65, "cover": -1.2, "herd_min": 4,
		"walk": 1.3, "trot": 5.0, "run": 19.0, "sight": 260.0, "hearing": 0.8, "smell": 110.0, "group": 10.0, "male_ratio": 0.3, "print": 0.92},
	"bighorn": {"key": "bighorn", "base": "bighorn", "name": "Bighorn Sheep", "male": "Ram", "female": "Ewe", "base_pay": 1150, "head": "RigHead_00", "tough": 1.2,
		"weight_m": [75.0, 135.0], "weight_f": [50.0, 80.0], "scale": [0.55, 0.72], "zone": 1.15, "offset_z": 0.0, "eye_h": 1.6, "cover": -0.4, "up": 1.6, "steep": 0.26, "herd_min": 4,
		"walk": 1.1, "trot": 3.8, "run": 11.0, "sight": 230.0, "hearing": 0.9, "smell": 130.0, "group": 8.0, "male_ratio": 0.4, "print": 1.05},
	"bear": {"key": "bear", "base": "bear", "name": "Black Bear", "male": "Boar", "female": "Sow", "base_pay": 700, "head": "RigHead_021", "tough": 1.4,
		"weight_m": [110.0, 250.0], "weight_f": [70.0, 140.0], "scale": [0.78, 1.02], "zone": 1.2, "offset_z": 0.0, "eye_h": 0.9, "tint": Color(0.33, 0.29, 0.28),
		"walk": 1.1, "trot": 3.5, "run": 11.0, "sight": 75.0, "hearing": 1.1, "smell": 200.0, "group": 1.0, "male_ratio": 0.5, "print": 1.5},
	"grizzly": {"key": "grizzly", "base": "bear", "name": "Grizzly Bear", "male": "Boar", "female": "Sow", "base_pay": 1500, "head": "RigHead_021", "tough": 2.1,
		"weight_m": [190.0, 360.0], "weight_f": [130.0, 210.0], "scale": [1.0, 1.3], "zone": 1.2, "offset_z": 0.0, "eye_h": 1.1, "tint": Color(0.55, 0.4, 0.27),
		"walk": 1.1, "trot": 3.5, "run": 11.5, "sight": 85.0, "hearing": 1.1, "smell": 220.0, "group": 1.0, "male_ratio": 0.5, "print": 1.9},
	"coyote": {"key": "coyote", "base": "coyote", "name": "Coyote", "male": "Male", "female": "Female", "base_pay": 120, "head": "Head_08", "tough": 0.5,
		"weight_m": [11.0, 18.0], "weight_f": [9.0, 15.0], "scale": [0.56, 0.66], "zone": 0.72, "offset_z": 0.0, "eye_h": 0.52, "tint": Color(0.95, 0.82, 0.62),
		"walk": 1.2, "trot": 3.4, "run": 12.0, "sight": 170.0, "hearing": 1.35, "smell": 260.0, "group": 2.0, "male_ratio": 0.5, "print": 0.55},
	"fox": {"key": "fox", "base": "fox", "name": "Red Fox", "male": "Dog fox", "female": "Vixen", "base_pay": 90, "head": "Head_08", "tough": 0.35,
		"weight_m": [4.5, 7.5], "weight_f": [3.5, 6.0], "scale": [0.9, 1.08], "zone": 0.38, "offset_z": 0.0, "eye_h": 0.38,
		"walk": 1.0, "trot": 3.0, "run": 11.0, "sight": 130.0, "hearing": 1.45, "smell": 220.0, "group": 1.0, "male_ratio": 0.5, "print": 0.4},
	"raccoon": {"key": "raccoon", "base": "raccoon", "name": "Raccoon", "male": "Boar", "female": "Sow", "base_pay": 55, "head": "Head_M_032", "tough": 0.3,
		"weight_m": [6.0, 12.0], "weight_f": [5.0, 9.0], "scale": [0.9, 1.15], "zone": 0.45, "offset_z": 0.0, "eye_h": 0.25,
		"walk": 0.6, "trot": 1.8, "run": 4.5, "sight": 55.0, "hearing": 1.0, "smell": 170.0, "group": 1.0, "male_ratio": 0.5, "print": 0.35},
	"bobcat": {"key": "bobcat", "base": "bobcat", "name": "Bobcat", "male": "Tom", "female": "Queen", "base_pay": 165, "head": "spine.006_010", "tough": 0.45,
		"weight_m": [8.0, 15.0], "weight_f": [5.5, 10.0], "scale": [0.31, 0.38], "zone": 1.1, "offset_z": 0.0, "eye_h": 0.42, "tint": Color(1.0, 0.86, 0.7),
		"walk": 0.8, "trot": 2.2, "run": 11.0, "sight": 165.0, "hearing": 1.4, "smell": 110.0, "group": 1.0, "male_ratio": 0.5, "print": 0.45},
	"turkey": {"key": "turkey", "base": "turkey", "name": "Wild Turkey", "male": "Tom", "female": "Hen", "base_pay": 110, "head": "Head_020", "tough": 0.4,
		"weight_m": [7.5, 11.5], "weight_f": [3.6, 5.4], "scale": [0.82, 1.08], "model_scale": 235.0, "zone": 0.4, "offset_z": 0.0, "eye_h": 0.75,
		"walk": 0.8, "trot": 2.4, "run": 6.5, "sight": 175.0, "hearing": 1.25, "smell": 12.0, "group": 8.0, "male_ratio": 0.35, "print": 0.55},
}
## Kinds built on the same skeleton that carry antlers or horns: the males' weight goes by age, all of them stamp and look back.
const HOOFED := ["deer", "elk", "moose", "pronghorn", "bighorn"]
## Came with 0.21: put out once in a world saved before that.
const SINCE_21 := ["moose", "pronghorn", "bighorn"]
const SCENES := {"moose": MOOSE_SCENE, "pronghorn": PRONGHORN_SCENE, "bighorn": BIGHORN_SCENE, "deer": DOE_SCENE, "elk": ELK_SCENE, "bear": BEAR_SCENE, "turkey": TURKEY_SCENE, "coyote": COYOTE_SCENE, "fox": FOX_SCENE,
	"raccoon": RACCOON_SCENE, "bobcat": BOBCAT_SCENE}
## Animals with only a few clips (no death clip: they tip over). walk: paced to the ground speed (pace = m/s at
## speed_scale 1 and size 1); idle: standing still (idle_hold: freeze that clip at this time); alert: watching
## something; voice: the call clip; turn/shift: brings a model exported off to one side to the origin, facing +Z;
## bones: the skeleton's neck/chest/spine/pelvis (the head comes from the species).
const SIMPLE := {
	"coyote": {"walk": "Wolf|Wolf_WalkFast_F", "pace": 2.1, "idle": "stand_square", "alert": "stand_square", "pose": "Wolf|Wolf_Howl", "voice": "Wolf|Wolf_Howl",
		"bones": {"neck": "Neck1_05", "chest": "Chest_04", "spine": "Spine1_02", "pelvis": "Pelvis_00"}},
	"fox": {"walk": "Fox|Fox_WalkFast_F", "pace": 1.5, "idle": "Fox|Fox_Stand", "alert": "Fox|Fox_Stand", "voice": "Fox|Fox_Howl",
		"bones": {"neck": "Neck1_05", "chest": "Chest_04", "spine": "Spine1_02", "pelvis": "Pelvis_00"}},
	"raccoon": {"walk": "Racoon_Walk", "pace": 0.62, "idle": "Racoon_Idle", "alert": "Racoon_StandUp-Idle", "voice": "",
		"turn": 29.0, "shift": Vector3(-4.44, 0.0, 4.75),
		"bones": {"neck": "Neck_M_029", "chest": "Chest_M_014", "spine": "Spine1_M_013", "pelvis": "Root_M_01"}},
	# bobcat: exported facing +X with its feet 0.86 below the origin; it has a run clip and an eating clip
	"bobcat": {"walk": "metarig|walk", "pace": 1.95, "run": "metarig|run", "run_pace": 7.5, "run_from": 1.7, "idle": "metarig|idle",
		"graze": "metarig|eating", "alert": "metarig|idle_001", "voice": "", "turn": -90.0, "shift": Vector3(-0.24, 0.86, 0.0),
		"bones": {"neck": "spine.005_09", "chest": "spine.003_07", "spine": "spine.001_05", "pelvis": "spine_01"}},
}
## Small, quick animals: simulated in detail and animated at full rate only within a shorter range.
## The young of each kind: how heavy against a small female, how big, and what they are called.
const YOUNG := {"deer": {"weight": 0.42, "size": 0.7, "name": "Fawn"}, "elk": {"weight": 0.4, "size": 0.68, "name": "Calf"}, "bear": {"weight": 0.25, "size": 0.55, "name": "Cub"},
	"moose": {"weight": 0.32, "size": 0.62, "name": "Calf"}, "pronghorn": {"weight": 0.42, "size": 0.68, "name": "Fawn"}, "bighorn": {"weight": 0.38, "size": 0.66, "name": "Lamb"}}
var skins := {}                  # build -> skin (see Deer._shape_body)
const SMALL := ["turkey", "coyote", "fox", "raccoon", "bobcat"]
var targets := {}              # species key -> head count for the current reserve

var world
var deer: Array = []
var rng := RandomNumberGenerator.new()
var player_pos := Vector3.ZERO
var tracks = null              # TrackSystem
var signs = null               # BuckSign: rubs and scrapes
var gaits := {}                # base -> {baked gait clip: [m/s at size 1, ground speed at size 1 it starts at]}
var native_speed := {}         # species -> {animation -> m/s at speed_scale 1}
var rack_xf := Transform3D()   # rack space (see Antlers) -> doe head bone space
var blood_pool: Array[Decal] = []
var blood_tex: ImageTexture
# multiplayer: the host owns the animals; joined players show puppets that follow the host's stream
var net = null                 # Net, when a multiplayer game is running
var puppets := false           # true on a joined player's machine
var next_id := 1
var by_id := {}                # network id -> Deer

func setup(w) -> void:
	world = w
	rng.randomize()
	# how much game a fresh reserve holds: chosen with Reset game. Nothing comes back until the hunter asks for it.
	var k: float = Game.WILDLIFE[Game.settings.wildlife][1]
	targets = {}
	for key in Reserve.cfg.species: targets[key] = maxi(1, roundi(Reserve.cfg.species[key] * k))
	await _prepare_assets()
	blood_tex = _make_blood_texture(); color_blood()

# ------------------------------------------------------------ one-time asset prep
func _prepare_assets() -> void:
	var doe: Node3D = DOE_SCENE.instantiate()
	var holder := Node3D.new(); add_child(holder); holder.add_child(doe)
	_orient_model(doe)
	var ap: AnimationPlayer = doe.find_children("*", "AnimationPlayer", true, false)[0]
	var sk: Skeleton3D = doe.find_children("*", "Skeleton3D", true, false)[0]
	var model_scale := sk.global_transform.basis.get_scale().x
	native_speed["deer"] = normalize_doe_anims(ap, sk.global_transform.basis.get_scale().x, "deer")
	_set_loops(ap)
	for key in ["elk", "bear", "moose", "pronghorn", "bighorn"]:
		var m: Node3D = SCENES[key].instantiate(); add_child(m)
		var map: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
		var msk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
		native_speed[key] = normalize_doe_anims(map, msk.global_transform.basis.get_scale().x, key)
		_set_loops(map)
		m.queue_free()
	native_speed["turkey"] = {TURKEY_WALK: 0.62, TURKEY_STRUT: 0.62}
	for b in SIMPLE:
		native_speed[b] = {SIMPLE[b].walk: SIMPLE[b].pace}
		if SIMPLE[b].has("run"): native_speed[b][SIMPLE[b].run] = SIMPLE[b].run_pace
		var pm: Node3D = SCENES[b].instantiate()
		var pap: AnimationPlayer = pm.find_children("*", "AnimationPlayer", true, false)[0]
		for an in pap.get_animation_list():      # the voice clip plays once; everything else loops
			if an.begins_with("collapse"): continue
			pap.get_animation(an).loop_mode = Animation.LOOP_NONE if an == SIMPLE[b].voice else Animation.LOOP_LINEAR
		# the clips the model lacks (trot, gallop, collapse) are built once, on a copy standing at the origin
		var stand := Node3D.new(); add_child(stand); stand.add_child(pm)
		_orient_model(pm, SPECIES[b].offset_z)
		if SIMPLE[b].has("turn"):
			pm.rotation_degrees.y = SIMPLE[b].turn; pm.position = Basis(Vector3.UP, deg_to_rad(SIMPLE[b].turn)) * SIMPLE[b].shift
		var psk: Skeleton3D = pm.find_children("*", "Skeleton3D", true, false)[0]
		gaits[b] = AnimalRig.bake(b, psk, pap, stand.global_transform.affine_inverse() * psk.global_transform, SIMPLE[b].walk, SIMPLE[b].get("pose", SIMPLE[b].idle), float(SIMPLE[b].get("idle_hold", 0.0)))
		for gn in gaits[b]: native_speed[b][gn] = gaits[b][gn][0]
		stand.free()
	var tk: Node3D = TURKEY_SCENE.instantiate()
	var tap: AnimationPlayer = tk.find_children("*", "AnimationPlayer", true, false)[0]
	for an in tap.get_animation_list():
		if not an.begins_with("collapse"): tap.get_animation(an).loop_mode = Animation.LOOP_LINEAR
	add_child(tk)
	var tsk: Skeleton3D = tk.find_children("*", "Skeleton3D", true, false)[0]
	AnimalRig.bake("turkey", tsk, tap, tsk.global_transform, TURKEY_WALK, TURKEY_WALK, 0.0)
	tk.free()
	# antlers are procedural (Antlers); find where the rack sits on the doe skull in the rest pose:
	# model faces +Z, pedicles ~11 cm above and ~12 cm ahead of the head bone
	ap.play("Stand_Breathing_01"); ap.seek(0.0, true)
	await get_tree().process_frame; await get_tree().process_frame
	var hb := sk.find_bone("RigHead_00")
	var doe_head := sk.global_transform * sk.get_bone_global_pose(hb)
	rack_xf = doe_head.affine_inverse() * Transform3D(Basis(), doe_head.origin + Vector3(0.0, 0.1, 0.12))
	holder.queue_free()

static func _set_loops(ap: AnimationPlayer) -> void:
	for anim_name in ap.get_animation_list():
		if anim_name in ["Walk", "WalkSlow", "Trot", "Run", "Sprint", "Sneak", "Stand_Eating_01", "Stand_Breathing_01", "Stand_Idle_02", "Lying_Breathing_01"]:
			ap.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR

static func _orient_model(m: Node3D, offset_z := BODY_OFFSET_Z) -> void:
	# after normalize_doe_anims every clip stands upright facing +Z; centre the body over the origin
	m.rotation_degrees = Vector3.ZERO
	m.position = Vector3(0, 0, offset_z)

const BODY_OFFSET_Z := 0.28
## Half-width of each species' body for collisions (scaled by the animal's size).
const BODY_R := {"moose": 0.42, "pronghorn": 0.36, "bighorn": 0.38, "deer": 0.26, "elk": 0.4, "bear": 0.4, "turkey": 0.16, "coyote": 0.14, "fox": 0.1, "raccoon": 0.12, "bobcat": 0.12}
## Room a herd member needs where it is placed (spine half-length + width).
const SPAWN_CLEAR := {"moose": 2.3, "pronghorn": 1.3, "bighorn": 1.3, "deer": 1.4, "elk": 2.1, "bear": 1.6, "turkey": 0.6, "coyote": 0.9, "fox": 0.6, "raccoon": 0.6, "bobcat": 0.7}
static var _normalized_keys := {}

## The doe's clips disagree on the root bone (Walk is exported flipped 180°) and carry root motion.
## Measure each clip's travel speed, then pin the root bone of every clip to Run's first key so all
## clips share one upright, forward-facing frame and the AI drives movement. Returns {clip: m/s}.
static func normalize_doe_anims(ap: AnimationPlayer, model_scale: float, sp_key := "deer") -> Dictionary:
	model_scale = absf(model_scale)
	var _normalized: bool = _normalized_keys.has(sp_key)
	var speeds := {}
	var ref := ap.get_animation("Run")
	# reference values: Run's first key on the root bone and on the Doe_Animated container node
	var refs := {}
	for t in ref.get_track_count():
		var path := str(ref.track_get_path(t))
		if _is_frame_track(path): refs["%s|%d" % [_frame_id(path), ref.track_get_type(t)]] = ref.track_get_key_value(t, 0)
	for anim_name in ap.get_animation_list():
		var anim := ap.get_animation(anim_name)
		var seen := {}
		for t in anim.get_track_count():
			var path := str(anim.track_get_path(t))
			if not _is_frame_track(path): continue
			var typ := anim.track_get_type(t)
			var key := "%s|%d" % [_frame_id(path), typ]
			seen[key] = true
			var n := anim.track_get_key_count(t)
			if typ == Animation.TYPE_POSITION_3D and path.ends_with(":RigRoot_01") and n >= 1:
				var p0: Vector3 = anim.track_get_key_value(t, 0)
				var p1: Vector3 = anim.track_get_key_value(t, n - 1)
				speeds[anim_name] = (p1 - p0).length() * model_scale / maxf(anim.length, 0.01)
			if not _normalized and refs.has(key):
				for k in n: anim.track_set_key_value(t, k, refs[key])
		if not _normalized:
			for key in refs:   # clip lacks a frame track the reference has: add it pinned
				if seen.has(key): continue
				var parts: PackedStringArray = key.split("|")
				var full := ""
				for t in ref.get_track_count():
					if _frame_id(str(ref.track_get_path(t))) == parts[0]: full = str(ref.track_get_path(t)); break
				var nt := anim.add_track(int(parts[1]))
				anim.track_set_path(nt, NodePath(full))
				anim.track_insert_key(nt, 0.0, refs[key])
	_normalized_keys[sp_key] = true
	return speeds

static func _is_frame_track(path: String) -> bool:
	return path.ends_with(":RigRoot_01") or path.ends_with("_Animated")

static func _frame_id(path: String) -> String:
	return "root" if path.ends_with(":RigRoot_01") else "container"

func _make_blood_texture() -> ImageTexture:
	var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new(); n.frequency = 0.12
	for y in 64:
		for x in 64:
			var d := Vector2(x - 32, y - 32).length() / 32.0
			var a := clampf((1.0 - d) * 2.2 + n.get_noise_2d(x, y) * 1.2 - 0.4, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.32, 0.02, 0.02, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ------------------------------------------------------------ spawning
func spawn_group(center: Vector3, key := "deer") -> void:
	var sp: Dictionary = SPECIES[key]
	var size := 1 + int(rng.randf() * rng.randf() * sp.group)
	if sp.base == "elk": size = maxi(size, 3)
	size = maxi(size, int(sp.get("herd_min", 1)))
	var group := {"leader": null, "members": [], "alarm_at": -100.0, "need": "feed"}
	for i in size:
		var p: Vector3 = world.find_spawn(center.x, center.z, 14.0 + size * 2.0, false, SPAWN_CLEAR[sp.base])
		var d := Deer.new()
		d.mgr = self; d.world = world; d.group = group; d.sp = sp
		add_child(d)
		d.init(rng.randf() < sp.male_ratio, p, rng.randf() * TAU)
		d.set_meta("spawn", p.snapped(Vector3.ONE * 0.1))
		group.members.append(d)
		if group.leader == null: group.leader = d
		deer.append(d)
		d.nid = next_id; next_id += 1; by_id[d.nid] = d
		if net and net.is_host: net.animal_event("spawn", d.nid, d.describe())
	_add_young(group)

## About half the grown females have young with them: a fawn or two, a calf, one to three cubs.
func _add_young(group: Dictionary) -> void:
	for m in group.members.duplicate():
		if m.male or m.dead or m.young or not YOUNG.has(m.sp.base) or rng.randf() > (0.35 if m.sp.base == "deer" else (0.5 if m.sp.base == "bear" else 0.3)): continue
		var n := rng.randi_range(1, 3) if m.sp.base == "bear" else (1 + int(rng.randf() < 0.3) if m.sp.base in ["deer", "pronghorn"] else 1)
		for i in n:
			var d := Deer.new(); d.mgr = self; d.world = world; d.group = group; d.sp = m.sp; add_child(d)
			d.init(rng.randf() < 0.5, world.find_spawn(m.global_position.x, m.global_position.z, 5.0, false, 0.8), m.heading, {"yg": true, "yr": 0.4})
			d.mom = m; group.members.append(d); deer.append(d)
			d.nid = next_id; next_id += 1; by_id[d.nid] = d
			if net and net.is_host: net.animal_event("spawn", d.nid, d.describe())

## One animal exactly here, for a safety lesson: it stands (or runs back and forth across the view) until it is shot.
func put(key: String, male: bool, at: Vector3, h: float, pose: String):
	var sp: Dictionary = SPECIES[key]; var d := Deer.new()
	d.mgr = self; d.world = world; d.sp = sp; d.group = {"leader": d, "members": [d], "alarm_at": -100.0, "need": "feed"}
	add_child(d)
	d.init(male, at, h, {"yr": 4.5} if male else {})
	d.posed = pose; d.pose_t = 3.2; d.sense_t = 1e9; d.set_state("alert", 1e9); d.threat = at + Vector3(sin(h), 0, cos(h)) * 40.0
	deer.append(d); d.nid = next_id; next_id += 1; by_id[d.nid] = d
	return d

func _place(key: String, avoid: Vector3, min_dist: float) -> bool:
	var base: String = SPECIES[key].base; var picky: bool = base in ["moose", "pronghorn", "bighorn"]
	for i in (500 if picky else 60):
		# deer: half the herds on open feeding ground; elk like meadows; bears keep to timber
		var open: bool = base in ["elk", "pronghorn"] or (base == "deer" and rng.randf() < 0.5)
		var p: Vector3 = world.find_spawn(0, 0, 900.0, open)
		if p.distance_to(avoid) < min_dist or p.y > float(Reserve.cfg.treeline) + (110.0 if base == "bighorn" else 45.0): continue
		if picky and i < 440 and not haunt(base, p): continue
		if base == "bear" and world.density_at(p.x, p.z) < 0.3: continue
		spawn_group(p, key); return true
	return false

## Is this the kind of place it lives in? Moose keep by the water, pronghorn out in the wide open, bighorn beside steep ground.
func haunt(base: String, p: Vector3) -> bool:
	var wet := 0; var steep := 0; var bare := 0
	for k in 16:
		var a := k * TAU / 8.0; var r := 45.0 if k < 8 else 85.0; var x := p.x + sin(a) * r; var z := p.z + cos(a) * r
		if world.height_at(x, z) < world.WATER_LEVEL: wet += 1
		elif world.density_at(x, z) < 0.22: bare += 1
		if world.slope_at(x, z) > 0.17: steep += 1
	match base:
		"moose": return wet >= 1
		"pronghorn": return bare >= 13 and steep <= 2
		"bighorn": return steep >= 5
	return true

func count_alive(key: String) -> int:
	var n := 0
	for d in deer:
		if not d.dead and not d.young and d.sp.key == key: n += 1
	return n

func populate(avoid: Vector3, only := []) -> void:
	for key in targets:
		if only.size() and not key in only: continue
		var tries := 0
		while count_alive(key) < targets[key] and tries < 400:
			tries += 1; _place(key, avoid, 200.0)
	if only.is_empty(): first_count = alive()

## One alarm sound per herd, not one per animal.
func alarm_sound(src) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - src.group.alarm_at < 6.0: return
	src.group.alarm_at = now
	snort.emit(src); hooves.emit(src)

func herd_alarm(src, from: Vector3) -> void:
	for a in src.group.members:
		if a != src and not a.dead and a.global_position.distance_to(src.global_position) < 80.0:
			a.flee_from = from
			if a.state != "wounded": a.set_state("flee", 8.0 + rng.randf() * 8.0)
			a.awareness = 1.2

## One animal staring at something makes the herd mates near it stop feeding and look the same way.
func herd_alert(src, at: Vector3) -> void:
	for a in src.group.members:
		if a != src and not a.dead and a.state == "graze" and a.global_position.distance_to(src.global_position) < 60.0:
			a.threat = at; a.awareness = maxf(a.awareness, 0.4)
			a.set_state("alert", 3.0 + rng.randf() * 5.0)

func on_gunshot(origin: Vector3, loud := 650.0, muffled := false) -> void:
	var told := []
	for a in deer:
		a.hear_shot(origin, loud, muffled)
		if not a.dead and not told.has(a.group) and a.global_position.distance_to(origin) < loud:
			told.append(a.group); a.group.wary = minf(0.6, wary(a.group) + 0.2); a.group.wary_at = Time.get_ticks_msec()

## How much sharper a herd's senses are for having been shot at lately: 0 to 0.6, wearing off over an hour.
static func wary(group: Dictionary) -> float:
	return maxf(0.0, float(group.get("wary", 0.0)) - (Time.get_ticks_msec() - int(group.get("wary_at", 0))) / 3600000.0 * 0.6)

## One of them drops where it stands: the others near it freeze, stare, and a few seconds later they are gone.
func herd_shock(src) -> void:
	for a in src.group.members:
		if a != src and not a.dead and a.state in ["graze", "alert"] and a.global_position.distance_to(src.global_position) < 70.0:
			a.threat = src.global_position; a.set_state("alert", 9.0); a.shock_t = 1.5 + rng.randf() * 4.5

## The season turned, or the hunt begins: for the rut every grown buck goes his own way.
func new_season() -> void:
	if puppets or not Season.rut(): return
	for d in deer.duplicate():
		if not d.ruts() or d.dead: continue
		d.resting = false; d.roam_t = rng.randf_range(0.0, 30.0)
		var g: Dictionary = d.group
		if g.members.size() < 2: continue
		g.members.erase(d)
		if g.leader == d:
			g.leader = g.members[0]
			for o in g.members: if not o.dead and not o.young: g.leader = o; break
		d.group = {"leader": d, "members": [d], "alarm_at": -100.0, "need": "feed", "wary": wary(g), "wary_at": Time.get_ticks_msec()}

## A doe for a rutting buck to look up: one of the nearest few, not the one he has just left.
func doe_for(buck, last):
	var near := []
	for d in deer:
		if d.sp.base == "deer" and not d.male and not d.young and not d.dead and d != last and d.state == "graze":
			var gap: float = d.global_position.distance_to(buck.global_position)
			if gap < 900.0: near.append([gap, d])
	near.sort_custom(func(a, b): return a[0] < b[0])
	return near[rng.randi() % mini(near.size(), 4)][1] if near.size() else null

## What an undisturbed herd wants at this hour.
static func need_at(hr: float) -> String:
	if Season.winter():                                             # cold and short of food: on their feet most of the day
		if hr >= 11.0 and hr < 12.0: return "drink"
		return "feed" if (hr >= 6.0 and hr < 11.0) or (hr >= 13.5 and hr < 22.5) else "rest"
	if (hr >= 5.0 and hr < 9.5) or (hr >= 16.5 and hr < 23.0): return "feed"
	if (hr >= 9.5 and hr < 11.0) or (hr >= 15.0 and hr < 16.5): return "drink"
	return "rest"

## The hunter blew a game call at `pos`: some calm animals of that kind come to look.
func on_call(id: String, pos: Vector3) -> int:
	var base: String = {"call_deer": "deer", "call_elk": "elk", "call_turkey": "turkey", "call_predator": "predator", "ecaller": "predator", "call_grunt": "grunt", "rattle": "rattle"}.get(id, "deer")
	var reach: float = {"deer": 200.0, "elk": 450.0, "turkey": 350.0, "predator": 600.0 if id == "ecaller" else 400.0, "grunt": 230.0, "rattle": 450.0}[base]
	var n := 0
	for a in deer:
		if a.dead or a.state != "graze": continue
		var fight: bool = base in ["grunt", "rattle"] and a.sp.base == "deer" or base == "grunt" and a.sp.base == "moose"        # a rival: talk between bucks (or bulls)
		if a.sp.base != base and not fight and not (base == "predator" and a.sp.base in ["coyote", "fox", "bobcat"]): continue
		var d: float = a.global_position.distance_to(pos)
		if d > reach: continue
		if fight and (not a.male or a.young):
			if base == "rattle" and d < 90.0 and not a.young: a.awareness = maxf(a.awareness, 0.4); a.threat = pos; a.set_state("alert", 5.0)      # does want no part of it
			continue
		a.called_n += 1
		if d < 22.0:
			a.awareness = minf(1.0, a.awareness + 0.45); a.threat = pos; continue    # a call from right here is suspicious
		var chance := 0.55 if base == "deer" else (0.8 if a.male else (0.35 if base == "elk" else 0.0))
		if base == "deer" and Season.rut() and a.male: chance = 0.8                 # a doe's voice, in November
		if fight: chance = a.answers(base) if a.sp.base == "deer" else (0.7 if Season.rut() else 0.3)
		if base == "predator": chance = {"coyote": 0.75, "fox": 0.6}.get(a.sp.base, 0.45)   # a free meal: both sexes come; bobcats are warier
		if a.called_n > 3: chance *= 0.25                                          # call-shy
		if rng.randf() < chance:
			a.come_to(pos); n += 1
	return n

## Segment test against every deer's hit zones. Returns {t, zones, animal} for the nearest hit or null.
func raycast(a: Vector3, b: Vector3):
	var best = null
	for d in deer:
		var h = d.raycast(a, b)
		if h and (best == null or h.t < best.t):
			best = h; best.animal = d
	return best

## Blood is red, or blue for hunters who can't tell red from green (Settings: Colors).
func color_blood() -> void:
	if blood_tex == null: return
	var img := _make_blood_texture().get_image()
	if str(Game.settings.get("colors", "normal")) == "safe":
		if img.is_compressed(): img.decompress()
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y); var v := maxf(c.r, maxf(c.g, c.b))
				img.set_pixel(x, y, Color(v * 0.1, minf(1.0, v * 1.1), minf(1.0, v * 2.4), c.a))
	img.generate_mipmaps(); blood_tex.set_image(img)

## OpenGL draws no decals: there every stain is also laid down as a small mesh.
var _stains: GroundMark.Stains
func _stain(dec: Decal) -> void:
	if not world.compat: return
	if _stains == null: _stains = GroundMark.Stains.new(); _stains.setup(blood_tex, 502); add_child(_stains)
	var p := dec.global_position; _stains.put(int(dec.get_meta("slot")), p, world.normal_at(p.x, p.z), dec.rotation.y, Vector2(dec.size.x, dec.size.z))

func drop_blood(pos: Vector3, rate: float, relay := true) -> void:
	if relay and net and net.is_host: net.animal_event("blood", 0, [pos, rate])
	var dec: Decal
	if blood_pool.size() > 500:
		dec = blood_pool.pop_front()
	else:
		dec = Decal.new(); dec.texture_albedo = blood_tex; dec.cull_mask = 1
		dec.upper_fade = 0.3; dec.lower_fade = 0.3; dec.set_meta("slot", blood_pool.size())
		add_child(dec)
	var s := clampf(0.06 + rate * 3.0, 0.06, 0.28) * rng.randf_range(0.6, 1.4)
	dec.size = Vector3(s, 0.6, s * rng.randf_range(0.6, 1.4))
	var x := pos.x + rng.randf_range(-0.25, 0.25); var z := pos.z + rng.randf_range(-0.25, 0.25)
	dec.global_position = Vector3(x, world.ground_y(x, z), z)
	dec.rotation.y = rng.randf() * TAU
	blood_pool.append(dec); _stain(dec)

func remove(d) -> void:
	by_id.erase(d.nid)
	if net and net.is_host: net.animal_event("removed", d.nid)
	deer.erase(d)
	d.group.members.erase(d)
	if d.group.leader == d:
		d.group.leader = null
		for m in d.group.members:
			if not m.dead: d.group.leader = m; break
	d.queue_free()

func nearest_carcass(pos: Vector3, max_dist: float):
	var best = null; var bd := max_dist
	for d in deer:
		if d.dead:
			# measured across the ground, so a carcass just downhill still counts as in reach
			var dd := Vector2(d.global_position.x - pos.x, d.global_position.z - pos.z).length()
			if dd < bd and absf(d.global_position.y - pos.y) < 3.0: bd = dd; best = d
	return best

var prof := {}                  # per-frame timings (us) for the test's performance report
var _frame := 0
func update(dt: float, player: Hunter, wind, others := []) -> void:
	player_pos = player.global_position
	if puppets:
		_update_puppets(dt); return
	var t_sense := 0; var t_tick := 0
	_frame += 1
	for i in deer.size():
		var d = deer[i]
		var far_r: float = 350.0 if d.sp.base in SMALL else 700.0
		var d2: float = d.global_position.distance_squared_to(player_pos)
		for o in others: d2 = minf(d2, d.global_position.distance_squared_to(o.global_position))     # the nearest hunter decides
		var far: bool = d2 > far_r * far_r
		d.sense_t -= dt
		var t0 := Time.get_ticks_usec()
		if d.sense_t <= 0.0:
			d.sense(player, wind); d.sense_t = 0.2
			for o in others: d.sense(o, wind)        # every hunter can be seen, heard and smelled
		var t1 := Time.get_ticks_usec()
		d.set_far(d.global_position.distance_squared_to(player_pos) > far_r * far_r and not d.dead)
		# animals you can't see up close think and move less often (in larger steps): every 2nd frame past
		# 150 m, every 4th past the far range. Staggered so the work spreads evenly over frames.
		d.tick_acc += dt
		var every := 1 if d2 < 22500.0 or d.state in ["flee", "wounded"] else (4 if far else 2)
		if (_frame + i) % every != 0: continue
		d.tick(d.tick_acc, far); d.tick_acc = 0.0
		var t2 := Time.get_ticks_usec()
		t_sense += t1 - t0; t_tick += t2 - t1
		if far: prof.far = prof.get("far", 0) + t2 - t1; prof.n_far = prof.get("n_far", 0) + 1
		elif d.global_position.distance_squared_to(player_pos) > 22500.0: prof.mid = prof.get("mid", 0) + t2 - t1; prof.n_mid = prof.get("n_mid", 0) + 1
		else: prof.near = prof.get("near", 0) + t2 - t1; prof.n_near = prof.get("n_near", 0) + 1
	_decoys(dt)
	prof.sense = prof.get("sense", 0) + t_sense; prof.tick = prof.get("tick", 0) + t_tick; prof.frames = prof.get("frames", 0) + 1
	for d in deer:
		if d.floating: d.drift(dt)
		elif d.sliding: d.slide(dt)

# ------------------------------------------------------------ decoys
var stands = null
var _decoy_t := 0.0
## An animal that catches sight of a decoy of its own kind may walk over to it: toms nearly always, bucks in the rut mostly.
func _decoys(dt: float) -> void:
	_decoy_t -= dt
	if _decoy_t > 0.0 or stands == null: return
	_decoy_t = 1.0; var now := Time.get_ticks_msec()
	for k in stands.sets:
		var e: Dictionary = stands.sets[k]
		if not Stands.DECOYS.has(e.kind): continue
		var base: String = Stands.DECOYS[e.kind].base; var top: Vector3 = e.pos + Vector3(0, 0.9 if base == "deer" else 0.6, 0)
		for a in deer:
			if a.dead or a.young or a.sp.base != base or a.state != "graze" or a.lure != null or now - a.decoy_ms < 240000: continue
			var d: float = a.global_position.distance_to(e.pos)
			if d > 150.0 or d < 14.0: continue
			var eye: Vector3 = a.global_position + Vector3(0, a.sp.eye_h * a.scale_f, 0)
			if world.terrain_blocks_sight(eye, top) or world.sight_blockers(eye, top) > 1: continue
			a.decoy_ms = now
			if rng.randf() < decoy_odds(a):
				a.come_to(e.pos); a.fooled = true
				a.lure = e.pos + (a.global_position - e.pos).normalized() * a.rnd.randf_range(5.0, 11.0); a.goal = a.lure

static func decoy_odds(a) -> float:
	if a.sp.base == "turkey": return 0.85 if a.male else 0.35
	if a.male: return 0.8 if Season.rut() else 0.25
	return 0.2

## A decoy: the animal's own shape, standing still.
func statue(key: String, at: Vector3, yaw: float) -> Node3D:
	var d := Deer.new(); d.mgr = self; d.world = world; d.sp = SPECIES[key]; d.puppet = true
	d.group = {"leader": d, "members": [d], "alarm_at": -100.0, "need": "feed"}; add_child(d)
	d.init(false, at, yaw + PI, {"yr": 3.0}); d.posed = "stand"; d.state = "alert"
	return d

# ------------------------------------------------------------ the saved world
## Every animal as it stands, lies wounded or lies dead, for the save file. Blood trails of animals that are hit and not
## harvested go with it, so a hunt can be taken up again where it was left.
func save_world() -> Dictionary:
	var list := []; var herds := []; var who := {}
	for d in deer:
		if d.is_queued_for_deletion(): continue
		var g := herds.find(d.group)
		if g < 0: g = herds.size(); herds.append(d.group)
		var e := {"k": d.sp.key, "m": d.male, "w": snappedf(d.weight_kg, 0.01), "ps": d.antler_per_side, "av": d.antler_variant, "yr": d.years, "yg": d.young, "g": g, "l": d.group.leader == d,
			"p": _v(d.global_position), "h": snappedf(wrapf(d.heading, -PI, PI), 0.01), "hm": _v(d.home)}
		if d.dead or d.hit_pos != null or d.state == "wounded" or d.bleed_rate > 0.0:
			who[d.get_instance_id()] = list.size()
			e.hurt = {"dead": d.dead, "blood": d.blood, "rate": d.bleed_rate, "legs": d.leg_hits, "wounds": Array(d.wounds), "zones": Array(d.hit_zones), "bedded": d.bedded, "mine": d.shooter <= 1,
				"hit": _v(d.hit_pos), "at": d.hit_clock, "dist": d.first_hit_dist, "shots": d.shots_taken, "fell": _v(d.death_pos), "found": d.has_meta("found"), "gun": d.get_meta("weapon", ""), "cold": d.get_meta("died_clock", -1.0)}
		list.append(e)
	var prints := []; var drops := []
	if tracks != null:
		for i in tracks.count:
			if tracks.flags[i] & 4 and who.has(tracks.owner_id[i]):
				prints.append([who[tracks.owner_id[i]]] + _v(tracks.pos[i]) + [snappedf(tracks.head[i], 0.01), snappedf(tracks.stamp[i], 0.001), snappedf(tracks.spd[i], 0.1)])
	if not who.is_empty():
		for b in blood_pool: drops.append(_v(b.global_position) + [snappedf(b.size.x, 0.01), snappedf(b.size.z, 0.01), snappedf(b.rotation.y, 0.1)])
	return {"v": 1, "kinds": targets.keys(), "season": Season.id(), "sign": signs.save() if signs != null else [], "clock": tracks.clock if tracks != null else 0.0, "first": first_count, "herds": herds.map(func(g): return snappedf(wary(g), 0.01)), "animals": list, "prints": prints.slice(-1500), "blood": drops}

static func _v(p) -> Array: return [] if p == null else [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]
static func _from(a) -> Variant: return Vector3(a[0], a[1], a[2]) if a is Array and a.size() == 3 else null

var first_count := 0             # how many animals this reserve held when it was last filled
var _trails := {}                # prints and blood waiting for the track system (it is made after the animals)

## Puts a saved world back. False when there is none to put back (then the reserve is filled afresh).
func load_world(s: Dictionary, avoid := Vector3.ZERO) -> bool:
	if int(s.get("v", 0)) != 1 or not s.get("animals") is Array: return false
	var herds := []; var older := false
	for w in s.get("herds", []): herds.append({"leader": null, "members": [], "alarm_at": -100.0, "need": "feed", "wary": float(w), "wary_at": Time.get_ticks_msec()})
	for e in s.animals:
		if not SPECIES.has(e.get("k", "")) or int(e.g) >= herds.size(): continue
		var d := Deer.new(); var g: Dictionary = herds[int(e.g)]; var p: Vector3 = _from(e.p); var h: Dictionary = e.get("hurt", {})
		d.mgr = self; d.world = world; d.group = g; d.sp = SPECIES[e.k]; add_child(d)
		p.y = world.ground_y(p.x, p.z)
		# a world saved before 0.19: bucks nobody has shot at are drawn again, in the new sizes
		var look := {"w": e.w, "ps": e.ps, "av": e.av, "yr": e.get("yr", 3.5), "yg": e.get("yg", false)}
		if not e.has("yr"): older = true; if h.is_empty() and bool(e.m) and d.sp.base in ["deer", "elk"]: look = {}
		d.init(bool(e.m), p, float(e.h), look)
		var home = _from(e.hm); if home != null: d.home = home
		g.members.append(d)
		if bool(e.l) or g.leader == null: g.leader = d
		d.nid = next_id; next_id += 1; by_id[d.nid] = d; deer.append(d)
		if not h.is_empty():
			d.blood = float(h.blood); d.bleed_rate = float(h.rate); d.leg_hits = int(h.legs); d.wounds.assign(h.wounds); d.hit_zones.assign(h.zones)
			d.hit_pos = _from(h.hit); d.hit_clock = float(h.at); d.first_hit_dist = float(h.dist); d.shots_taken = int(h.shots)
			d.shooter = 1 if bool(h.mine) else 0             # a friend's kill from another day: whoever finds it may take it
			if str(h.gun) != "": d.set_meta("weapon", str(h.gun))
			if float(h.cold) >= 0.0: d.set_meta("died_clock", float(h.cold))
			if bool(h.found): d.set_meta("found", true)
		if bool(h.get("dead", false)):
			d.die(true); d.ap.advance(6.0); d.death_pos = _from(h.fell)
			continue
		# other graphics quality grows other trees: don't leave it standing inside one
		if d.body_blocked(p, d.heading, p.y, p.y):
			d.global_position = _room_near(d, p)
		if h.is_empty(): continue
		if d.bleed_rate > 0.0 or not d.wounds.is_empty():
			d.flee_from = d.hit_pos if d.hit_pos != null else p; d.set_state("wounded"); d.bedded = bool(h.bedded)
	if older: for g in herds: _add_young(g)
	# kinds that came to this reserve with a later version of the game are put out once; nothing else comes back
	var known: Array = s.get("kinds", targets.keys().filter(func(k): return not k in SINCE_21)); var fresh := targets.keys().filter(func(k): return not k in known); var had := alive()
	if fresh.size(): populate(avoid, fresh)
	first_count = maxi(int(s.get("first", 0)) + alive() - had, alive())
	_trails = s
	return true

## The nearest place its body fits, a step or two away; where it is if there is none (it works its own way out).
func _room_near(d, p: Vector3) -> Vector3:
	for ring in range(1, 28):
		for k in 12:
			var ang := k * TAU / 12.0 + ring * 0.4; var q := p + Vector3(sin(ang), 0, cos(ang)) * ring * 0.4
			q.y = world.ground_y(q.x, q.z)
			if world.in_bounds(q.x, q.z, 40.0) and not d.body_blocked(q, d.heading, q.y, q.y): return q
	return p

## The rest of a saved world: the clock, the blood and the prints of whatever is still to be followed up.
func load_trails() -> void:
	if _trails.is_empty(): return
	tracks.clock = float(_trails.get("clock", 0.0))
	for t in _trails.get("prints", []):
		if int(t[0]) < deer.size(): tracks.add(deer[int(t[0])], Vector3(t[1], t[2], t[3]), float(t[4]), float(t[6]), tracks.count % 2 == 0, tracks.clock - float(t[5]))
	for b in _trails.get("blood", []):
		drop_blood(Vector3(b[0], b[1], b[2]), 0.03, false)
		var dec: Decal = blood_pool[-1]; dec.global_position = Vector3(b[0], b[1], b[2]); dec.size = Vector3(b[3], 0.6, b[4]); dec.rotation.y = b[5]; _stain(dec)
	_trails = {}

func alive() -> int:
	var n := 0
	for d in deer: if not d.dead and not d.young: n += 1          # the young aren't game
	return n

# ------------------------------------------------------------ multiplayer
## Every animal, for a player who just joined.
func snapshot() -> Array:
	var out := []
	for d in deer: out.append(d.describe())
	return out

func load_snapshot(list: Array) -> void:
	for d in deer.duplicate(): d.queue_free()
	deer.clear(); by_id.clear()
	for desc in list: _make_puppet(desc)

func _make_puppet(desc: Dictionary) -> void:
	if by_id.has(int(desc.nid)): return
	var d := Deer.new()
	d.mgr = self; d.world = world; d.sp = SPECIES[desc.key]; d.puppet = true
	d.group = {"leader": d, "members": [d], "alarm_at": -100.0, "need": "feed"}
	add_child(d)
	d.init(bool(desc.male), desc.pos, float(desc.h), desc)
	d.nid = int(desc.nid); by_id[d.nid] = d; deer.append(d)
	d.net_pos = desc.pos; d.net_heading = float(desc.h)
	if bool(desc.get("dead", false)):
		d.global_position = desc.pos; d.die(true)
		d.wounds.assign(desc.get("wounds", [])); d.shooter = int(desc.get("shooter", 0))

func remove_by_id(nid: int) -> void:
	var d = by_id.get(nid)
	if d != null: remove(d)

## Host: positions of the animals a hunter at `center` can see (every 0.1 s) and of all the others (every 0.5 s).
## 9 floats each: id, x, y, z, heading, speed, state, animation, animation speed.
func pack_states(center: Vector3, near: bool, slow: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for d in deer:
		var close: bool = d.global_position.distance_squared_to(center) < 640000.0
		if (close and not near) or (not close and not slow): continue
		if d.dead and d.get_meta("sent_dead", false) and not d.floating and not d.sliding: continue
		if d.dead: d.set_meta("sent_dead", true)
		var p: Vector3 = d.global_position
		out.append_array([d.nid, p.x, p.y, p.z, d.heading, d.speed, Net.STATES.find(d.state), Net.ANIM_NAMES.find(d.cur_anim), d.ap.speed_scale])
	return out

## Joined player: apply the host's stream to the puppets.
func apply_states(data: PackedFloat32Array) -> void:
	for i in range(0, data.size() - 8, 9):
		var d = by_id.get(int(data[i]))
		if d == null: continue
		d.net_pos = Vector3(data[i + 1], data[i + 2], data[i + 3]); d.net_heading = data[i + 4]; d.speed = data[i + 5]
		var st := int(data[i + 6])
		if st >= 0 and st < Net.STATES.size(): d.state = Net.STATES[st]
		d.net_anim = int(data[i + 7]); d.net_anim_speed = data[i + 8]
		if d.state == "dead" and not d.dead: d.global_position = d.net_pos; d.die(true)

## Joined player: something happened to an animal on the host.
func on_net_event(kind: String, nid: int, data) -> void:
	if kind == "spawn": _make_puppet(data); return
	if kind == "blood": drop_blood(data[0], data[1], false); return
	var d = by_id.get(nid)
	if d == null: return
	match kind:
		"removed": remove(d)
		"snort": snort.emit(d)
		"hooves": hooves.emit(d)
		"called": called.emit(d, data)
		"spooked": spooked.emit(d, data)
		"died":
			d.global_position = data.pos; d.net_pos = data.pos
			d.wounds.assign(data.wounds); d.shooter = int(data.shooter)
			if not d.dead: d.die(bool(data.drop))
			d.death_pos = data.pos

func _update_puppets(dt: float) -> void:
	for d in deer:
		var far_r: float = 350.0 if d.sp.base in SMALL else 700.0
		var far: bool = d.global_position.distance_squared_to(player_pos) > far_r * far_r and not d.dead
		d.set_far(far)
		d.puppet_tick(dt, far)
		if d.dead and d.net_pos != Vector3.ZERO and d.global_position.distance_squared_to(d.net_pos) > 1e-4:
			d.global_position = d.global_position.lerp(d.net_pos, 1.0 - exp(-dt * 3.0))
			if d.global_position.y > world.WATER_LEVEL and world.height_at(d.global_position.x, d.global_position.z) > world.WATER_LEVEL - 0.3: d.lie_along(1.0 - exp(-dt * 5.0))          # it slid down a slope

# =================================================================== a single deer
class Deer extends Node3D:
	var mgr
	var world
	var group: Dictionary
	var sp: Dictionary = SPECIES.deer
	var call_t := 60.0
	var pivot: Node3D               # the scaled node that carries the model
	var resting := false          # bedded down through the middle of the day
	var need_t := 5.0
	var lure = null               # where a game call is drawing this animal
	var lure_t := 0.0
	var called_n := 0
	var came_at := -1e9          # the clock when it last set off toward a call or a decoy
	var fooled := false          # it is a decoy that draws it, and keeps its eyes busy
	var decoy_ms := -1000000     # when it last made up its mind about a decoy
	var shock_t := 0.0           # seconds until it bolts, having seen a herd mate drop
	var posed := ""              # held for a lesson: "stand" or "run"
	var pose_t := 0.0
	var sex_name: String:
		get: return YOUNG[sp.base].name if young else (sp.male if male else sp.female)
	var years := 3.0
	# the rut
	var roam_t := 0.0            # seconds until he looks for another doe, or walks to a scrape
	var doe = null               # the one he is after
	var scrape := -1             # or the scrape he is on his way to (BuckSign.marks)
	var chase_t := 8.0
	var hurry := 0.0             # walks (or trots) to where he is going at this speed; 0: at his ease
	func ruts() -> bool: return Season.rut() and male and not young and sp.base == "deer" and years >= 1.5 and posed == ""

	## How likely a buck is to come to a grunt or to antlers rattled together: in the rut the big ones want to know who it is.
	func answers(kind: String) -> float:
		if kind == "grunt": return (0.75 if years >= 2.5 else 0.5) if Season.rut() else 0.25
		if Season.rut(): return 0.7 if years >= 3.5 else (0.45 if years >= 2.5 else 0.15)
		return 0.18 if years >= 2.5 else 0.05

	## November: from doe to doe, and past the scrapes in between. He hardly lies down. False: nothing to do, he wanders.
	func _rut(dt: float) -> bool:
		if not ruts(): return false
		resting = false; roam_t -= dt; home = global_position
		if doe != null and (not is_instance_valid(doe) or doe.dead or doe.state in ["flee", "wounded"]): doe = null; roam_t = minf(roam_t, 5.0)
		if roam_t <= 0.0:
			var last = doe; doe = null; scrape = -1; hurry = 0.0; goal = null
			roam_t = rnd.randf_range(100.0, 260.0)
			if rnd.randf() < 0.45 and mgr.signs != null: scrape = mgr.signs.scrape_for(global_position)
			if scrape < 0: doe = mgr.doe_for(self, last)
		if doe == null and scrape < 0: return false
		var to: Vector3 = doe.global_position if doe != null else mgr.signs.marks[scrape].p
		var gap := Vector2(to.x - global_position.x, to.z - global_position.z).length()
		if scrape >= 0 and gap < 2.5:                                 # paws it over, and stands about there
			mgr.signs.freshen(scrape); scrape = -1; goal = null; hurry = 0.0; roam_t = rnd.randf_range(12.0, 30.0); state_t = roam_t; return true
		if doe != null and gap < 14.0:                                # with her: he stays close, and now and then pushes her on
			hurry = 0.0; chase_t -= dt
			if gap > 7.0 and goal == null: goal = to + (global_position - to).normalized() * 4.5; hurry = sp.walk
			if chase_t < 0.0:
				chase_t = rnd.randf_range(10.0, 30.0)
				if rnd.randf() < 0.7: mgr.called.emit(self, "grunt")
				if rnd.randf() < 0.6 and doe.state == "graze" and not doe.resting: doe.pushed_from(global_position); hurry = sp.trot * 0.8
			return true
		if goal == null:
			goal = _toward(to, gap); hurry = sp.trot * 0.75 if gap > 150.0 else sp.walk * 1.2
			if goal == null: roam_t = minf(roam_t, 4.0)
		return true

	## A stretch of the way there, over dry and not too steep ground: the nearest heading that has one.
	func _toward(to: Vector3, gap: float, steep := 0.2):
		var ang := atan2(to.x - global_position.x, to.z - global_position.z); var step := minf(gap - 1.5, rnd.randf_range(30.0, 65.0))
		for k in 11:
			var a := ang + 0.3 * ((k + 1) / 2) * (1.0 if k % 2 == 0 else -1.0)
			var q := global_position + Vector3(sin(a), 0, cos(a)) * step
			if world.height_at(q.x, q.z) > 0.6 and world.slope_at(q.x, q.z) < steep and world.in_bounds(q.x, q.z, 80.0): return q
		return null

	## Someone walks slowly through the woods toward it: it slips away ahead of them instead of bolting.
	var drive_t := 0.0
	func driven(from: Vector3, course: float) -> void:
		if drive_t > 0.0: return
		drive_t = 6.0
		var away := (global_position - from); away.y = 0.0
		var to := global_position + (away.normalized() + Vector3(-sin(course), 0, -cos(course)) * 1.3).normalized() * 70.0; var far := rnd.randf_range(50.0, 72.0)
		var g = _toward(to, far)
		if g == null: g = _toward(to, far, 0.5)                          # in the mountains there may be no gentle way out
		if g == null: return
		if state == "alert": set_state("graze", 12.0)
		goal = g; hurry = sp.trot * rnd.randf_range(0.6, 0.85); resting = false; state_t = 14.0

	## A buck bothers her: she trots off a little way.
	func pushed_from(p: Vector3) -> void:
		var g = _toward(global_position + (global_position - p).normalized() * rnd.randf_range(25.0, 45.0), rnd.randf_range(25.0, 45.0))
		if g != null: goal = g; hurry = sp.trot * 0.8; resting = false; state_t = 12.0

	var young := false           # a fawn, calf or cub: stays with its mother, and is protected
	var mom = null
	## Not to be shot: the young, and a sow with cubs.
	func protected() -> bool:
		if young: return true
		return sp.base == "bear" and not male and group.members.any(func(o): return o.young and not o.dead)
	## Beside its mother: walks when she walks, lies down when she lies down.
	func _stay_close(dt: float) -> bool:
		if not young: return false
		if mom == null or not is_instance_valid(mom) or mom.dead:
			mom = null
			for o in group.members: if not o.young and not o.dead and (mom == null or not o.male): mom = o
			if mom == null: return false
		var gap := Vector2(mom.global_position.x - global_position.x, mom.global_position.z - global_position.z).length()
		resting = mom.resting and gap < 6.0; state_t = 5.0
		pose_t -= dt
		if gap > 5.0 + body_r or pose_t < 0.0 and not resting:
			pose_t = rnd.randf_range(4.0, 12.0)
			var ang: float = mom.heading + (PI * 0.5 if nid % 2 == 0 else -PI * 0.5) + rnd.randf_range(-0.7, 0.7); var off: float = mom.body_r + body_r + rnd.randf_range(0.9, 2.6)
			goal = mom.global_position + Vector3(sin(ang) * off, 0, cos(ang) * off)
		return true
	var male := false
	var weight_kg := 50.0
	var scale_f := 1.0
	var model: Node3D
	var ap: AnimationPlayer
	var sk: Skeleton3D
	var bones := {}
	var heading := 0.0
	var speed := 0.0
	var state := "graze"
	var state_t := 0.0
	var awareness := 0.0
	var threat := Vector3.ZERO
	var flee_from = null
	var blood := 1.0
	var bleed_rate := 0.0
	var leg_hits := 0
	var wounds: Array[String] = []
	var hit_zones: Array[String] = []   # what this PC's hunter hit (a joined player is not told the wounds until it dies)
	var dead := false
	var goal = null
	var home := Vector3.ZERO
	var sense_t := 0.0
	var tick_acc := 0.0           # time owed to tick() when it is updated every few frames
	# multiplayer
	var nid := 0                  # network id (same on every machine)
	var shooter := 0              # peer id of the hunter who hit it first (who may harvest it)
	var puppet := false           # follows the host instead of thinking for itself
	var net_pos := Vector3.ZERO
	var net_heading := 0.0
	var net_anim := -1
	var net_anim_speed := 1.0
	var antler_per_side := 0
	var antler_variant := 0
	var snorted := false
	var blood_dist := 0.0
	var run_dist := 0.0
	var bedded := false
	var antler_big := false
	var points := 0
	var horn := 0.0               # horns that are measured, not counted: inches along the curve
	## What it carries, in the words the binoculars and the harvest screen use.
	func rack() -> String: return "%d pts" % points if points > 0 else ("horns %d in" % roundi(horn) if horn > 0.0 else "")
	var antler_size := 0.0
	var shots_taken := 0
	var first_hit_dist := -1.0
	var hit_pos = null            # where it stood when the hunter on this PC first hit it
	var hit_clock := 0.0          # and when (hours, the tracks' clock)
	var death_pos = null
	var cur_anim := ""
	var look_d := 0.0             # how far into a flight it stops to look back (0: it won't this time)
	var look_t := 0.0             # seconds left of that look back
	var flee_dir := Vector3.ZERO  # chosen escape line (away from danger, bending toward cover)
	var flee_pick_t := 0.0
	var rig: AnimalRig            # plants the feet and turns the head (see AnimalRig)
	var slope_pitch := 0.0
	var slope_roll := 0.0
	var climb := false            # ignores the rule about keeping off steep ground while calm (tests)
	var rnd := RandomNumberGenerator.new()
	# the body for collisions: three circles along the spine (nose end, middle, rump end), in metres from the origin
	var body_front := 0.5
	var body_back := 0.5
	var body_r := 0.3
	# steering round things: a detour heading held for a moment, and a watchdog for getting nowhere
	# a carcass in water floats at the surface and drifts to the nearest shallows, where it can be reached
	var floating := false
	var shore = null
	var float_t := 0.0
	var detour_h := 0.0
	var detour_t := 0.0
	var detour_side := 1.0
	var watch_p := Vector3.ZERO
	var watch_t := 0.0
	var stuck_n := 0
	var _anim_lod := false
	var _stride := 0.0
	var _foot := false
	var _anim_acc := 0.0
	var _anim_frame := 0

	func init(is_male: bool, pos: Vector3, h: float, fixed := {}) -> void:
		rnd.randomize()
		male = is_male
		var wr: Array = sp.weight_m if male else sp.weight_f
		young = bool(fixed.get("yg", false))
		years = float(fixed.get("yr", _roll_years()))
		weight_kg = lerpf(wr[0], wr[1], pow(rnd.randf(), 1.3))
		if male and sp.base in HOOFED: weight_kg = lerpf(wr[0], wr[1], clampf(pow(clampf((years - 1.0) / 5.5, 0.0, 1.0), 0.7) * 0.86 + rnd.randf() * 0.14, 0.0, 1.0))
		if young: weight_kg = sp.weight_f[0] * YOUNG[sp.base].weight * rnd.randf_range(0.85, 1.15)
		if fixed.has("w"): weight_kg = float(fixed.w)
		antler_per_side = int(fixed.get("ps", 0)); antler_variant = int(fixed.get("av", -1))
		scale_f = lerpf(sp.scale[0], sp.scale[1], inverse_lerp(sp.weight_f[0], sp.weight_m[1], weight_kg))
		if young: scale_f = sp.scale[0] * YOUNG[sp.base].size * rnd.randf_range(0.94, 1.06)
		model = SCENES[sp.base].instantiate()
		var holder := Node3D.new(); add_child(holder); holder.add_child(model)
		AnimalManager._orient_model(model, sp.offset_z)
		call_t = rnd.randf_range(20.0, 300.0)
		holder.scale = Vector3.ONE * scale_f * float(sp.get("model_scale", 1.0))
		pivot = holder
		if sp.base == "turkey":
			for junk in ["Sphere", "Ground", "Fence_001"]:          # the model ships with a display stand
				var j := model.find_child(junk, true, false)
				if j: j.free()
		ap = model.find_children("*", "AnimationPlayer", true, false)[0]
		sk = model.find_children("*", "Skeleton3D", true, false)[0]
		for b in ["RigNeck1_019", "RigChest_013", "RigSpine1_011", "RigPelvis_02"]:
			bones[b] = sk.find_bone(b)
		bones["RigHead_00"] = sk.find_bone(sp.head)
		if SIMPLE.has(sp.base):
			var bm: Dictionary = SIMPLE[sp.base].bones
			bones["RigNeck1_019"] = sk.find_bone(bm.neck); bones["RigChest_013"] = sk.find_bone(bm.chest)
			bones["RigSpine1_011"] = sk.find_bone(bm.spine); bones["RigPelvis_02"] = sk.find_bone(bm.pelvis)
			var sc: Dictionary = SIMPLE[sp.base]
			if sc.has("turn"):
				model.rotation_degrees.y = sc.turn
				model.position = Basis(Vector3.UP, deg_to_rad(sc.turn)) * sc.shift
		_measure_body()
		if sp.base == "turkey":
			bones["RigNeck1_019"] = sk.find_bone("Nexk.001_017"); bones["RigChest_013"] = sk.find_bone("Back.002_015")
			bones["RigSpine1_011"] = sk.find_bone("Back.001_014"); bones["RigPelvis_02"] = sk.find_bone("Back.001_014")
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			# the skinned mesh's bind-pose bounds are ~2 cm (0.01 export scale) — widen them so it isn't culled
			mi.custom_aabb = AABB(Vector3(-400, -400, -400), Vector3(800, 800, 800))
			# the Sketchfab export converts to a glossy spec/gloss material that reads grey: make it matte fur
			for si in mi.mesh.get_surface_count():
				var m = mi.get_active_material(si)
				if m is BaseMaterial3D:
					m = m.duplicate()
					m.metallic = 0.0; m.roughness = 0.92; m.metallic_specular = 0.25
					m.roughness_texture = null; m.metallic_texture = null
					m.rim_enabled = true; m.rim = 0.3 if sp.base in SMALL else 0.5; m.rim_tint = 0.75           # light catching the edge of the coat
					if sp.base == "bear": m.roughness = 0.62; m.metallic_specular = 0.4     # a glossy, oily coat
					if sp.has("tint"): m.albedo_color = sp.tint                     # coat colour of this kind
					if sp.has("tint_f") and not male: m.albedo_color = sp.tint_f
					mi.set_surface_override_material(si, m)
		_shape_body()
		if sp.base == "deer" and male and not young: _add_antlers()
		if sp.base == "elk":
			var age := clampf(inverse_lerp(sp.weight_m[0], sp.weight_m[1], weight_kg), 0.0, 1.0)
			for mi in model.find_children("Chifre*", "MeshInstance3D", true, false): mi.visible = male and not young
			if male and not young: points = 8 + int(age * 3.99) * 2; antler_size = lerpf(0.7, 1.0, age)
		if sp.base in SINCE_21:
			var grown := clampf((years - 1.5) / 5.0, 0.0, 1.0); var old := male and not young; climb = sp.has("steep")
			for mi in model.find_children("Horn*", "MeshInstance3D", true, false):
				var full := str(mi.name).begins_with("HornM"); mi.visible = old if full else (not old and (sp.base == "pronghorn" or not young))
				if full and sp.base != "pronghorn": mi.transform = mi.transform.scaled_local(Vector3.ONE * (lerpf(0.5, 1.0, pow(grown, 0.7)) if sp.base == "moose" else lerpf(0.55, 1.0, pow(grown, 0.7))))
			if old:
				antler_size = lerpf(0.5, 1.0, pow(grown, 0.7)); var bit := fposmod(weight_kg * 7.31, 1.0)              # the same on every PC
				if sp.base == "moose": points = 6 + int(grown * 5.5 + bit * 1.4) * 2
				elif sp.base == "bighorn": horn = lerpf(17.0, 37.0, pow(grown, 0.7)) + bit * 4.0
				else: horn = lerpf(9.0, 14.0, pow(grown, 0.7)) + bit * 2.5
		heading = h
		home = pos
		global_position = pos
		state_t = rnd.randf() * 10.0
		sense_t = rnd.randf() * 0.3
		rig = AnimalRig.new(); sk.add_child(rig); rig.setup(self, sk)
		_play(TURKEY_WALK if sp.base == "turkey" else (SIMPLE[sp.base].idle if SIMPLE.has(sp.base) else "Stand_Eating_01"))
		ap.seek(rnd.randf() * 1.7, true)

	## A herd's bucks: a few yearlings, mostly grown ones, and now and then an old one worth a long wait.
	func _roll_years() -> float:
		var r := rnd.randf(); var y := 7.0
		for c in [[0.08, 1.5], [0.24, 2.5], [0.5, 3.5], [0.76, 4.5], [0.93, 5.5]]:
			if r < c[0]: y = c[1]; break
		return y

	func _add_antlers() -> void:
		# whitetails grow tines off one beam; mule and black-tailed deer grow forked racks
		var style := "typical" if sp.key == "whitetail" else "forked"
		var r := rnd.randf(); var top := 7 if style == "typical" else 6
		var per_side := 1 if years < 2.0 and r < 0.35 else 2
		if years >= 5.0: per_side = 4 if r < 0.12 else (5 if r < 0.62 or years < 6.0 and r < 0.8 else (6 if r < 0.93 else top))
		elif years >= 4.0: per_side = 4 if r < 0.5 else 5
		elif years >= 3.0: per_side = 3 if r < 0.22 else (4 if r < 0.88 else 5)
		elif years >= 2.0: per_side = 2 if r < 0.15 else (3 if r < 0.7 else 4)
		if antler_per_side > 0: per_side = antler_per_side
		if antler_variant < 0: antler_variant = rnd.randi() % 3
		antler_per_side = per_side
		antler_big = per_side >= 4
		var grown := clampf((years - 1.5) / 5.5, 0.0, 1.0)
		antler_size = lerpf(0.6, 1.2, pow(grown, 0.62)) * sp.antler[1] / 1.1          # the widest mule deer rack is about 33 inches across
		points = per_side * 2
		var att := BoneAttachment3D.new()
		att.bone_name = "RigHead_00"
		sk.add_child(att)
		var mi := MeshInstance3D.new(); mi.mesh = Antlers.get_mesh(style, per_side, antler_variant, 0 if years < 3.0 else (1 if years < 5.0 else 2))
		mi.transform = mgr.rack_xf * Transform3D(Basis().scaled(Vector3.ONE * antler_size), Vector3.ZERO)
		att.add_child(mi)

	## Every deer is the same model, so the build is changed in the skin: a grown buck has a thick neck and a deep chest, a
	## yearling is slim, a fawn has a big head on a thin neck. Done in the bind poses, so it costs nothing while it moves.
	func _shape_body() -> void:
		if not sp.base in HOOFED and sp.base != "bear": return
		var k := {"neck": 1.0, "chest": 1.0, "belly": 1.0, "head": 1.0}; var id := "f"
		if young: k = {"neck": 0.84, "chest": 0.9, "belly": 0.88, "head": 1.2}; id = "y"
		elif male and sp.base != "bear":
			var g := clampf((years - 1.5) / 4.0, 0.0, 1.0); id = "m%d" % roundi(g * 4.0); g = roundi(g * 4.0) / 4.0
			k = {"neck": lerpf(1.0, {"deer": 1.42, "bighorn": 1.2, "pronghorn": 1.08}.get(sp.base, 1.15), g), "chest": lerpf(0.98, 1.17, g), "belly": lerpf(0.96, 1.08, g), "head": lerpf(1.0, 1.05, g)}
		elif male: k = {"neck": 1.12, "chest": 1.08, "belly": 1.05, "head": 1.06}; id = "m"
		else: return
		var part := {}                                    # bone -> how much thicker
		for c in [["RigNeck1_019", "neck"], ["RigChest_013", "chest"], ["RigSpine1_011", "belly"]]: part[bones[c[0]]] = k[c[1]]
		var up: int = sk.get_bone_parent(bones["RigHead_00"])
		while up >= 0 and up != bones["RigChest_013"]: part[up] = k.neck; up = sk.get_bone_parent(up)
		up = sk.get_bone_parent(bones["RigChest_013"])
		while up >= 0 and up != bones["RigPelvis_02"]: part[up] = k.belly; up = sk.get_bone_parent(up)
		var head: int = bones["RigHead_00"]
		for mi in model.find_children("*", "MeshInstance3D", true, false):
			if mi.skin == null: continue
			var key := "%s|%s|%s" % [sp.base, id, mi.name]
			if not mgr.skins.has(key):
				var skin: Skin = mi.skin.duplicate()
				for i in skin.get_bind_count():
					var b := skin.get_bind_bone(i)
					if b < 0 or skin.get_bind_name(i) != "": b = sk.find_bone(skin.get_bind_name(i))
					if b < 0: continue
					var on_head := b; while on_head >= 0 and on_head != head: on_head = sk.get_bone_parent(on_head)
					if on_head == head:                               # the whole head, ears and jaw, grows from the head bone
						if k.head == 1.0: continue
						var rel := sk.get_bone_global_rest(head).affine_inverse() * sk.get_bone_global_rest(b)
						skin.set_bind_pose(i, rel.affine_inverse() * Transform3D(Basis().scaled(Vector3.ONE * k.head), Vector3.ZERO) * rel * skin.get_bind_pose(i)); continue
					if not part.has(b) or part[b] == 1.0: continue
					var axis := Vector3.UP                            # thicker round the bone, not longer
					var kids := sk.get_bone_children(b)
					for c in kids: if part.has(c) or c == head: axis = sk.get_bone_rest(c).origin.normalized()
					var s: float = part[b]; var e := 1.0 - s
					var basis := Basis(Vector3(s + e * axis.x * axis.x, e * axis.x * axis.y, e * axis.x * axis.z), Vector3(e * axis.x * axis.y, s + e * axis.y * axis.y, e * axis.y * axis.z), Vector3(e * axis.x * axis.z, e * axis.y * axis.z, s + e * axis.z * axis.z))
					skin.set_bind_pose(i, Transform3D(basis, Vector3.ZERO) * skin.get_bind_pose(i))
				mgr.skins[key] = skin
			mi.skin = mgr.skins[key]

	## What another machine needs to show this animal exactly.
	func describe() -> Dictionary:
		return {"nid": nid, "key": sp.key, "male": male, "w": weight_kg, "ps": antler_per_side, "av": antler_variant, "yr": years, "yg": young,
			"pos": global_position, "h": heading, "dead": dead, "wounds": Array(wounds), "shooter": shooter}

	var trophy_score: float:
		get:
			if young: return 0.0
			if sp.base == "turkey": return snappedf(weight_kg * (5.0 if male else 3.0), 0.1)
			if sp.base == "bear": return snappedf(weight_kg * 1.1, 0.1)
			if SIMPLE.has(sp.base): return snappedf(weight_kg * 1.5, 0.1)          # predators: scored on the pelt (body size)
			if sp.base == "elk": return snappedf(points * 14.0 + antler_size * 90.0 + weight_kg * 0.2, 0.1) if male else snappedf(weight_kg * 0.35, 0.1)
			if sp.base == "moose": return snappedf(points * 9.0 + antler_size * 110.0 + weight_kg * 0.2, 0.1) if male else snappedf(weight_kg * 0.3, 0.1)
			if horn > 0.0: return snappedf(horn * (4.4 if sp.base == "bighorn" else 5.2), 0.1)
			if male: return snappedf(points * 9.0 + antler_size * 60.0 + weight_kg * 0.35, 0.1)
			return snappedf(weight_kg * 0.6, 0.1)

	func set_state(s: String, t := 0.0) -> void:
		state = s; state_t = t
		if s != "graze": resting = false; lure = null; hurry = 0.0; roam_t = minf(roam_t, 40.0)

	## Walk in toward a game call (stopping a little short of it).
	func come_to(pos: Vector3) -> void:
		var ang := rnd.randf() * TAU; var r := rnd.randf_range(8.0, 22.0)
		lure = pos + Vector3(sin(ang) * r, 0, cos(ang) * r); lure_t = 150.0; goal = lure; resting = false
		if mgr.tracks != null: came_at = mgr.tracks.clock
		fooled = false
		if sp.base in ["elk", "turkey"] and male: call_t = rnd.randf_range(2.0, 6.0)        # the bull (or tom) answers

	func set_far(far: bool) -> void:
		visible = not far
		ap.active = not far

	var howl_t := 0.0          # coyotes and foxes: seconds left of a howl / bark (plays the voice clip)

	func _play(n: String, blend := 0.3) -> void:
		if not ap.has_animation(n): n = SIMPLE[sp.base].idle if SIMPLE.has(sp.base) else "Stand_Breathing_01"
		if n == cur_anim: return
		cur_anim = n
		ap.play(n, blend)

	## Spine length from the rest skeleton: how far the head and rump reach in front of and behind the origin.
	func _measure_body() -> void:
		var r: float = BODY_R.get(sp.base, 0.3) * scale_f
		body_r = r
		var head_i: int = bones.get("RigHead_00", -1); var tail_i: int = bones.get("RigPelvis_02", -1)
		if head_i < 0 or tail_i < 0 or sp.base == "turkey" or sp.base == "raccoon":
			body_front = 0.25 * scale_f; body_back = 0.2 * scale_f; return
		var to_me := global_transform.affine_inverse() * sk.global_transform
		var hz: float = (to_me * sk.get_bone_global_rest(head_i).origin).z
		var tz: float = (to_me * sk.get_bone_global_rest(tail_i).origin).z
		# the circles sit inside the body: the nose circle's centre a radius behind the snout, the rump's a bit in from the tail
		body_front = clampf(hz - r * 0.6, 0.2, 2.0)
		body_back = clampf(-tz + r * 0.2, 0.2, 2.0)

	## Would the body (feet between lo and hi) overlap anything solid standing at p facing h?
	func body_blocked(p: Vector3, h: float, lo: float, hi: float) -> bool:
		return body_hits(p, h, lo, hi) > 0

	## How many of the body's three circles (nose end, middle, rump end) overlap something solid.
	func body_hits(p: Vector3, h: float, lo: float, hi: float) -> int:
		var f := Vector3(sin(h), 0.0, cos(h))
		var n := 0
		for off in [0.0, body_front, -body_back]:
			var q: Vector3 = p + f * off
			if world.obs.overlaps(Vector3(q.x, lo, q.z), body_r, hi): n += 1
		return n

	## Is the way ahead along heading h closed (water, cliff, edge of the reserve, or something solid)?
	func way_closed(p: Vector3, h: float, look: float) -> bool:
		var f := Vector3(sin(h), 0.0, cos(h))
		var a: Vector3 = p + f * (body_front + look)
		var ha: float = world.height_at(a.x, a.z)
		if (ha < world.WATER_LEVEL - (1.1 if lure != null or sp.base == "moose" else 0.2) and state == "graze") or ha < world.WATER_LEVEL - 1.9: return true
		var steep: float = world.slope_at(a.x, a.z)               # 1 - cos(angle): 0.24 is 40 degrees
		if steep > 0.55 or (state == "graze" and lure == null and not climb and steep > 0.24 and steep > world.slope_at(p.x, p.z)) or not world.in_bounds(a.x, a.z, 60.0): return true
		# anything solid in the body's path: probe halfway and at the far end, a little wider than the body
		for t in [0.5, 1.0]:
			var q: Vector3 = p + f * ((body_front + look) * t)
			if world.obs.near(q.x, q.z, body_r + 0.15): return true
		return false

	## Pick a way round: the smallest turn either side that opens the way, keeping to the side chosen last time.
	func _start_detour(p: Vector3, look: float) -> void:
		for off in [0.5, 0.9, 1.3, 1.75, 2.2, 2.7]:
			for side in [detour_side, -detour_side]:
				var h2: float = heading + side * off
				if not way_closed(p, h2, look):
					detour_h = h2; detour_side = side; detour_t = 0.8 + off * 0.6; return
		detour_h = heading + PI; detour_t = 2.0            # boxed in: turn right round

	func bone_pos(b: String) -> Vector3:
		if rig != null and rig.active and rig.cache.has(bones[b]): return sk.global_transform * Vector3(rig.cache[bones[b]])
		return sk.global_transform * sk.get_bone_global_pose(bones[b]).origin

	## What it is watching, or null: the hunter it has noticed (it looks before it runs).
	func look_at_point():
		if dead or speed > 2.0 or resting or sp.base == "turkey": return null
		if puppet: return mgr.player_pos + Vector3(0, 1.4, 0) if state == "alert" and mgr.player_pos.distance_squared_to(global_position) < 22500.0 else null
		if look_t > 0.0 and flee_from != null: return flee_from + Vector3(0, 1.4, 0)
		if state == "alert" or (state == "graze" and awareness > 0.15): return threat + Vector3(0, 1.4, 0)
		return null

	## Close animals are posed to the ground; the body leans with the hill, and the legs make up the rest.
	func _settle(dt: float, dist_p: float) -> void:
		var on: bool = visible and dist_p < (45.0 if sp.base in SMALL else 80.0)
		rig.set_on(on)
		pivot.position.y = rig.body_dy
		var p := global_position
		var fwd := Vector3(sin(heading), 0, cos(heading)); var side := Vector3(fwd.z, 0, -fwd.x)
		var fl := clampf(body_front, 0.25, 0.9)
		var hy: float = world.height_at(p.x + fwd.x * fl, p.z + fwd.z * fl) - world.height_at(p.x - fwd.x * fl, p.z - fwd.z * fl)
		var hs: float = world.height_at(p.x + side.x * 0.3, p.z + side.z * 0.3) - world.height_at(p.x - side.x * 0.3, p.z - side.z * 0.3) if on else 0.0
		var k := 1.0 - exp(-dt * 8.0)
		slope_pitch = lerp_angle(slope_pitch, clampf(-atan2(hy, 2.0 * fl) * (0.62 if on else 0.8), -0.65, 0.65), k)
		slope_roll = lerp_angle(slope_roll, clampf(atan2(hs, 0.6) * 0.3, -0.25, 0.25), k)
		rotation = Vector3(slope_pitch, heading, slope_roll)

	# --------------------------------------------------------- senses
	func sense(player, wind) -> void:          # the local Hunter or a RemoteHunter (same fields)
		if dead: return
		var pp: Vector3 = player.global_position
		var to_p := pp - global_position; to_p.y = 0.0
		var d := to_p.length()
		if d > 420.0:
			awareness = maxf(0.0, awareness - 0.04); return
		var stim := 0.0
		var eye := global_position + Vector3(0, sp.eye_h * scale_f, 0)
		var p_eye: Vector3 = pp + Vector3(0, float(player.eye), 0)
		# sight: wide field of view, much better at catching movement
		var rel := wrapf(atan2(to_p.x, to_p.z) - heading, -PI, PI)
		var ang := absf(rel)
		if ang < 2.6:
			var head_down := cur_anim == "Stand_Eating_01" or resting
			# in the dark: predators keep most of their eyesight, everything else loses most of it
			var night_eyes: float = lerpf(0.75 if SIMPLE.has(sp.base) else 0.45, 1.0, world.daylight)
			var rng_s: float = sp.sight * player.visibility * night_eyes * (1.4 if state == "alert" else 1.0) * (0.45 if head_down else 1.0) * world.weather.sight()
			if d < rng_s and not world.terrain_blocks_sight(eye, p_eye):
				var cover: int = world.sight_blockers(eye, p_eye)
				var veg: float = world.density_at(pp.x, pp.z) * 0.5 if player.stance != "stand" else 0.0
				var vis := pow(0.6, cover) * (1.0 - veg) * (1.0 - d / rng_s) * (1.0 if ang < 1.2 else 0.45)
				stim += vis * (1.4 if player.moving else 0.3)
		var s_sight := stim
		# hearing
		var hear_r: float = player.noise * 120.0 * player.noise_reach * sp.hearing * (1.0 - 0.4 * minf(1.0, wind.speed / 8.0)) * world.weather.hearing()
		var s_hear := 0.0
		if d < hear_r: s_hear = (1.0 - d / hear_r) * 1.6; stim += s_hear
		# scent: is this deer downwind of the hunter?
		var h2a := -to_p / maxf(d, 0.001)
		var dot: float = wind.dir.x * h2a.x + wind.dir.z * h2a.z
		var smell_r: float = sp.smell * (0.35 + minf(wind.speed, 8.0) / 8.0 * 0.45) * player.scent_factor() * world.weather.smell()
		if dot > 0.88 and d < smell_r:
			var s := (dot - 0.88) / 0.12 * (1.0 - d / smell_r)
			stim += s * 3.0
			if s > 0.55 and not (player.driving and d > 28.0):
				spook(pp, "scent"); return
		stim *= 1.0 + AnimalManager.wary(group)
		if fooled and lure != null: stim *= 0.6                         # its eyes are on the decoy
		if doe != null: stim *= 0.6                                       # his mind is on her
		if stim > 0.02:
			awareness = clampf(awareness + stim * 0.12, 0.0, 1.2); threat = pp
		else:
			awareness = maxf(0.0, awareness - 0.03)
		if state == "flee" or state == "wounded": return
		if player.driving and d > 28.0:
			drive_t -= 0.2
			if stim > 0.03 or d < 60.0: awareness = minf(awareness, 0.3); driven(pp, player.yaw)
			return
		if stim > 0.02: last_cause = "scent" if stim - s_sight - s_hear > maxf(s_sight, s_hear) else ("sight" if s_sight >= s_hear else "sound")
		if awareness > 1.0: spook(pp, last_cause)
		elif awareness > 0.35 and state != "alert":
			set_state("alert", 4.0 + rnd.randf() * 6.0)
			mgr.herd_alert(self, threat)
			if not snorted and rnd.randf() < 0.3: snorted = true; mgr.snort.emit(self)
			elif sp.base in HOOFED and rnd.randf() < 0.45: mgr.stomped.emit(self)      # stamp to make the danger move

	func hear_shot(origin: Vector3, loud := 650.0, muffled := false) -> void:
		if dead: return
		var d := global_position.distance_to(origin)
		# a suppressed shot is mostly the bullet's crack, which seems to come from anywhere: past 80 m the
		# animal guesses where the danger is, and as often as not runs the wrong way
		if muffled and d > 80.0:
			var guess := rnd.randf_range(-PI, PI) * clampf((d - 80.0) / 120.0, 0.0, 1.0)
			origin = global_position + (origin - global_position).rotated(Vector3.UP, guess)
		if d < loud: spook(origin, "shot")
		elif d < loud * 2.0 and state != "flee":
			awareness = maxf(awareness, 0.6); threat = origin; set_state("alert", 8.0)

	var last_cause := "sight"
	func spook(from: Vector3, cause := "") -> void:
		if dead: return
		if cause == "": cause = last_cause
		var was_calm := state != "flee" and state != "wounded"
		flee_from = from; awareness = 1.2
		look_t = 0.0; flee_pick_t = 0.0
		if was_calm:
			# deer and elk that weren't shot at often stop once, 60-170 m out, to look back at what scared them
			var odds := 0.15 if cause == "shot" else (0.35 if cause == "scent" else 0.55)
			look_d = rnd.randf_range(60.0, 170.0) if sp.base in HOOFED and rnd.randf() < odds else 0.0
		if state != "wounded": set_state("flee", 10.0 + rnd.randf() * 10.0)
		if was_calm:
			mgr.alarm_sound(self); mgr.spooked.emit(self, cause); mgr.herd_alarm(self, from)
			if mgr.net and mgr.net.is_host: mgr.net.animal_event("spooked", nid, cause)

	# --------------------------------------------------------- wounds
	func apply_hit(zones: Array, energy: float, from: Vector3, cut := 1.0) -> void:
		if dead: return
		var instant := false
		for z in zones:
			wounds.append(z.name)
			if z.type == "brain" or z.type == "spine": instant = true
			if z.type == "leg": leg_hits += 1
			bleed_rate += z.bleed * energy * cut / float(sp.tough)
			# small predators: a body-cavity hit from a bullet with plenty of punch for their size drops them there
			if SIMPLE.has(sp.base) and z.type == "organ" and cut <= 1.0 and energy / float(sp.tough) >= 1.1: instant = true
		if instant: die(true); mgr.herd_shock(self); return
		flee_from = from
		set_state("wounded", 0.0)
		mgr.alarm_sound(self); mgr.herd_alarm(self, from)

	## What its blood tells a hunter about the hit. Nothing it says is a trick: a bedded animal does get up and
	## run again if it is pushed too soon.
	func blood_sign() -> String:
		var z := wounds + hit_zones
		if "Heart" in z: return "bright red and sprayed wide, a heart hit. It won't go far."
		if "Lungs" in z: return "pink and frothy, a lung hit. It won't go far."
		if "Neck" in z: return "bright red and plenty of it, a neck hit. It won't go far."
		if "Liver" in z: return "dark red, a liver hit. Give it a while before you follow."
		if "Stomach" in z: return "dark, with green in it, a gut shot. Give it time to lie down: push it now and it runs again."
		if z.is_empty(): return "this animal is wounded."
		return "a few red drops, a muscle hit. It can go a long way."

	## What it is doing, in the words the binoculars use. Dead comes first: nothing else matters after that.
	func doing() -> String:
		if dead or state == "dead": return "Dead"
		var lying: bool = bedded or resting or (puppet and cur_anim == "Lying_Breathing_01")      # a joined player only gets the animation
		if state == "wounded": return "Wounded, lying down" if lying else "Wounded"
		if lying: return "Bedded"
		if lure != null: return "Coming to the decoy" if fooled else "Coming to the call"
		if state == "graze" and doe != null and is_instance_valid(doe): return "Following a doe"
		if state == "graze" and scrape >= 0: return "On the move"
		return {"graze": "Feeding", "alert": "Alert", "flee": "Fleeing"}.get(state, "")

	func die(drop := false) -> void:
		if dead: return
		dead = true; speed = 0.0; state = "dead"; death_pos = global_position
		bedded = false; resting = false; lure = null            # it was often lying up when it died
		if world.height_at(global_position.x, global_position.z) < world.WATER_LEVEL - 0.35:
			floating = not puppet            # the host's copy drifts; joined players follow its stream
			global_position.y = float_y()
			mgr.floated.emit(self)
		if mgr.net and mgr.net.is_host: mgr.net.animal_event("died", nid, {"pos": global_position, "drop": drop, "wounds": Array(wounds), "shooter": shooter})
		ap.speed_scale = 1.0
		# animals far from the hunter animate at a reduced, manual rate; a carcass must play its fall normally
		_anim_lod = false; ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE; ap.active = true
		if not floating and not puppet and world.slope_at(global_position.x, global_position.z) > SLIDE_FROM: sliding = true; slide_v = 0.4; slide_wait = 1.0
		if sp.base == "turkey" or SIMPLE.has(sp.base):         # no death clip: it stops and tips over
			_collapse(); return
		_lie_on_slope(0.9)
		_play("Death_Stand_R01", 0.12 if drop else 0.3)

	## The legs give way, it drops, rolls onto its side and goes slack.
	func _collapse() -> void:
		var side := 1.0 if nid % 2 == 0 else -1.0                 # which way it goes over (the same on every machine)
		_play("collapse_r" if side > 0.0 else "collapse_l", 0.1)
		var leg: float = rig.leg_len if rig.legs.size() else 0.3 * scale_f
		var r: float = BODY_R.get(sp.base, 0.15) * scale_f
		_lie_on_slope(0.6)
		var tw := create_tween()
		tw.tween_property(pivot, "position:y", -leg * 0.34, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(pivot, "rotation:z", side * 0.28, 0.22)
		# over onto its side, landing near where it stood instead of a body's height away
		tw.tween_property(pivot, "rotation:z", side * 1.6, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(pivot, "position:y", r * 0.75, 0.3)
		tw.parallel().tween_property(pivot, "position:x", side * leg * 0.55, 0.3)
		tw.tween_property(pivot, "rotation:z", side * 1.5, 0.12).set_trans(Tween.TRANS_SINE)
		tw.tween_property(pivot, "rotation:z", side * 1.54, 0.16).set_trans(Tween.TRANS_SINE)

	## A carcass lies flat along the hill it fell on.
	func _lie_on_slope(t: float) -> void:
		if floating: return
		var n: Vector3 = world.normal_at(global_position.x, global_position.z)
		var f := Vector3(sin(heading), 0, cos(heading)); f = (f - n * f.dot(n)).normalized()
		var tw := create_tween().set_parallel()
		tw.tween_property(self, "quaternion", Basis(n.cross(f).normalized(), n, f).get_rotation_quaternion(), t)
		if sp.base != "turkey" and not SIMPLE.has(sp.base): tw.tween_property(pivot, "position:y", 0.0, t)

	## Nothing stays lying on a cliff: it slides down until the ground levels out, or until a rock or a tree stops it.
	const SLIDE_FROM := 0.2                # 1 - cos of the slope: about 37 degrees
	var sliding := false
	var slide_v := 0.0
	var slide_wait := 0.0
	var _smear := 0.0
	func slide(dt: float) -> void:
		slide_wait -= dt
		if slide_wait > 0.0: return
		var p := global_position; var n: Vector3 = world.normal_at(p.x, p.z); var down := Vector3(n.x, 0, n.z)
		slide_v = minf(slide_v + 9.8 * (down.length() - 0.62 * n.y) * dt, 8.0)
		var stop := slide_v <= 0.05 or down.length() < 0.05
		if not stop:
			var q := p + down.normalized() * slide_v * n.y * dt; q.y = world.height_at(q.x, q.z)
			if not world.in_bounds(q.x, q.z, 10.0) or (world.obs.overlaps(q, 0.4) and not world.obs.overlaps(p, 0.4)): stop = true
			else:
				global_position = q; lie_along(1.0 - exp(-dt * 6.0))
				_smear += slide_v * dt
				if _smear > 1.6: _smear = 0.0; mgr.drop_blood(q, 0.02)
				if q.y < world.WATER_LEVEL - 0.35:
					sliding = false; floating = true; global_position.y = float_y(); set_meta("sent_dead", false); mgr.floated.emit(self); return
		if stop: sliding = false; slide_v = 0.0; set_meta("sent_dead", false)          # one last update to joined players: where it came to rest

	## Turns the carcass to lie along the ground it is on now (k: how much of the way).
	func lie_along(k: float) -> void:
		var n: Vector3 = world.normal_at(global_position.x, global_position.z)
		var f := global_transform.basis.z; f = f - n * f.dot(n)
		if f.length_squared() < 1e-4: return
		f = f.normalized()
		quaternion = quaternion.slerp(Basis(n.cross(f).normalized(), n, f).get_rotation_quaternion(), k)

	# --------------------------------------------------------- behaviour
	func tick(dt: float, far: bool) -> void:
		if dead: return
		state_t -= dt
		if shock_t > 0.0:
			shock_t -= dt
			if shock_t <= 0.0 and state in ["graze", "alert"]: spook(threat, "shot")
		if howl_t > 0.0: howl_t -= dt
		var target_speed := 0.0
		var turn_to = null
		if bleed_rate > 0.0:
			blood -= bleed_rate * dt * (1.4 if speed > 3.0 else 1.0)
			if blood <= 0.0: die(); return
			blood_dist += speed * dt
			var every := clampf(6.0 - bleed_rate * 300.0, 0.6, 6.0)
			if blood_dist > every or (speed < 0.2 and rnd.randf() < dt * bleed_rate * 40.0):
				blood_dist = 0.0; mgr.drop_blood(global_position, bleed_rate)
		if posed != "" and state == "alert":
			speed = 0.0
			if posed == "run":
				speed = sp.run * 0.75; pose_t -= dt
				if pose_t <= 0.0: pose_t = 6.4; heading += PI                    # back the other way
				global_position += Vector3(sin(heading), 0, cos(heading)) * speed * dt
			global_position.y = world.ground_y(global_position.x, global_position.z)
			_settle(dt, global_position.distance_to(mgr.player_pos)); _animate(); return
		match state:
			"graze":
				call_t -= dt
				if call_t < 0.0:
					var hr: float = world.time_of_day
					var rut: bool = (hr > 5.0 and hr < 10.0) or (hr > 16.5 and hr < 21.0)
					if sp.base == "elk":
						call_t = rnd.randf_range(50.0, 140.0) if male and rut else rnd.randf_range(150.0, 400.0)
						mgr.called.emit(self, "bugle" if male else "mew")
					elif sp.base == "moose":
						call_t = rnd.randf_range(60.0, 160.0) if male and rut else rnd.randf_range(300.0, 800.0)
						if male and rut: mgr.called.emit(self, "moose")
					elif sp.base == "deer":
						call_t = rnd.randf_range(240.0, 700.0)
						if not male: mgr.called.emit(self, "bleat")
					elif sp.base == "turkey":
						call_t = rnd.randf_range(60.0, 170.0) if rut else rnd.randf_range(250.0, 600.0)
						if male: mgr.called.emit(self, "gobble")
					elif sp.base in ["coyote", "fox"]:
						call_t = rnd.randf_range(180.0, 600.0)
						if speed < 0.2: howl_t = 3.0 if sp.base == "coyote" else 2.0
						mgr.called.emit(self, "yip" if sp.base == "coyote" else "bark")
					else: call_t = 9999.0
				if lure != null:
					lure_t -= dt; goal = lure
					if lure_t < 0.0: lure = null; goal = null
				elif _stay_close(dt) or _rut(dt): pass
				elif sp.base != "bear": _routine(dt)
				if goal == null: hurry = 0.0
				if goal != null and not resting:
					target_speed = hurry if hurry > 0.0 and lure == null else (sp.trot * 0.7 if lure != null and ruts() and lure.distance_squared_to(global_position) > 900.0 else 0.0)
					if target_speed == 0.0: target_speed = sp.trot * 0.8 if young and mom != null and mom.global_position.distance_to(global_position) > 10.0 else (sp.trot if lure != null and SIMPLE.has(sp.base) and sp.base != "raccoon" else sp.walk * (1.0 if lure != null else 0.6))      # predators come to a call at a trot (a bobcat's "trot" is a slow stalk)
					turn_to = goal
					if Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < 2.0:
						goal = null
						if lure != null: lure = null; state_t = 20.0 + rnd.randf() * 25.0      # arrived: stand and look for the caller
				if state_t < 0.0 and lure == null and not young:
					state_t = 6.0 + rnd.randf() * 18.0
					if not resting and doe == null and scrape < 0 and rnd.randf() < 0.55: _pick_goal()
			"alert":
				turn_to = threat
				if state_t < 0.0:
					if awareness > 0.6: spook(threat, last_cause)
					else: set_state("graze", 3.0); snorted = false
			"flee", "wounded":
				var away: Vector3 = global_position - (flee_from if flee_from != null else global_position); away.y = 0.0
				if away.length_squared() < 1.0: away = Vector3(sin(heading), 0, cos(heading))
				away = away.normalized()
				# run for cover: of the lines leading away, take the one into the thickest timber
				flee_pick_t -= dt
				if flee_pick_t <= 0.0 or flee_dir == Vector3.ZERO:
					flee_pick_t = 1.2
					flee_dir = away; var best := -9.0
					for k in 7:
						var off := (k - 3) * 0.3
						var dv := away.rotated(Vector3.UP, off)
						var q := global_position + dv * 45.0
						var score: float = world.density_at(q.x, q.z) * float(sp.get("cover", 0.8)) + cos(off) * 1.0          # pronghorn trust their legs, and keep to the open
						if sp.has("up"): score += clampf((world.height_at(q.x, q.z) - global_position.y) / 30.0, -0.6, 0.6) * float(sp.up)          # sheep go up
						if not world.in_bounds(q.x, q.z, 60.0): score -= 2.0
						if score > best: best = score; flee_dir = dv
				turn_to = global_position + flee_dir * 30.0
				var leg_slow := clampf(1.0 - leg_hits * 0.35, 0.3, 1.0)
				var blood_slow := lerpf(0.15, 1.0, blood / 0.35) if blood < 0.35 else 1.0
				target_speed = sp.run * leg_slow * blood_slow
				var dist_from: float = global_position.distance_to(flee_from) if flee_from != null else 999.0
				if state == "flee":
					if look_t > 0.0:                                 # stopped broadside-ish, staring back
						look_t -= dt; target_speed = 0.0; turn_to = null
						var back := atan2(flee_from.x - global_position.x, flee_from.z - global_position.z)
						var want := back + (1.2 if nid % 2 == 0 else -1.2)        # head turned back over the shoulder
						heading += clampf(wrapf(want - heading, -PI, PI), -1.5 * dt, 1.5 * dt)
						if look_t <= 0.0: state_t = maxf(state_t, 6.0)
					elif look_d > 0.0 and dist_from > look_d:
						look_d = 0.0; look_t = rnd.randf_range(1.8, 4.0)
				if state == "flee" and state_t < 0.0 and dist_from > 220.0:
					set_state("alert", 6.0); awareness = 0.5
				if state == "wounded":
					if run_dist == 0.0: run_dist = 60.0 + rnd.randf() * 130.0
					var d_h := global_position.distance_to(mgr.player_pos)
					if bedded:
						target_speed = 0.0
						if d_h < 40.0 and blood > 0.15:
							bedded = false; run_dist = dist_from + 60.0 + rnd.randf() * 80.0; flee_from = mgr.player_pos; mgr.hooves.emit(self)
					elif dist_from > run_dist:
						target_speed = sp.walk
						if world.density_at(global_position.x, global_position.z) > 0.35 or dist_from > run_dist + 90.0: bedded = true
					if blood < 0.12: target_speed = minf(target_speed, 1.0)
		var rate := 2.5 if speed > 5.0 else 1.8
		var old_heading := heading
		if detour_t > 0.0:                      # going round something: hold the detour heading for a moment
			detour_t -= dt
			heading += clampf(wrapf(detour_h - heading, -PI, PI), -rate * 1.6 * dt, rate * 1.6 * dt)
		elif turn_to != null:
			var desired := atan2(turn_to.x - global_position.x, turn_to.z - global_position.z)
			heading += clampf(wrapf(desired - heading, -PI, PI), -rate * dt, rate * dt)
		if heading != old_heading:
			var gp := global_position
			var hits_new := body_hits(gp, heading, gp.y, gp.y)
			if hits_new > 0 and hits_new >= body_hits(gp, old_heading, gp.y, gp.y):
				heading = old_heading                         # the turn would swing the body into something
				if detour_t <= 0.0 or absf(wrapf(detour_h - heading, -PI, PI)) < 0.3:
					detour_side = -detour_side; detour_h = heading + detour_side * 1.2; detour_t = 1.0
		speed = lerpf(speed, target_speed, 1.0 - exp(-dt * (3.0 if target_speed > speed else 4.0)))
		_watchdog(dt, target_speed)
		if speed > 0.05:
			var dx := sin(heading); var dz := cos(heading)
			var p := global_position
			var look := 1.2 + speed * 0.35
			if detour_t <= 0.0 and way_closed(p, heading, look): _start_detour(p, look)
			var np := Vector3(p.x + dx * speed * dt, p.y, p.z + dz * speed * dt)     # y = feet: low things are stepped over
			var nh: float = world.height_at(np.x, np.z)
			np.y = minf(p.y, nh)
			np = _keep_apart(np)
			var hits_here := body_hits(p, heading, p.y, p.y)
			np = world.collide_trees(np, body_r, maxf(p.y, nh))
			# the push may slide it sideways down the slope: check the body over every footing it passed
			var fh: float = world.height_at(np.x, np.z)
			var lo_f := minf(minf(p.y, nh), fh); var hi_f := maxf(maxf(p.y, nh), fh)
			if hits_here > 0:
				# already overlapping something: any step that doesn't make it worse, so it can work its way out
				if body_hits(np, heading, lo_f, hi_f) <= hits_here and world.in_bounds(np.x, np.z, 40.0): p.x = np.x; p.z = np.z
				elif detour_t <= 0.0: _start_detour(p, look)
			elif body_blocked(np, heading, lo_f, hi_f):
				speed *= 0.5                                       # nose against it: slow, and go round
				if detour_t <= 0.0: _start_detour(p, look)
			elif world.in_bounds(np.x, np.z, 40.0): p.x = np.x; p.z = np.z
			p.y = world.ground_y(p.x, p.z)
			global_position = p
			_stride += speed * dt
			if _stride > (1.5 if speed < 2.5 else (2.8 if speed < 7.0 else 5.0)):
				_stride = 0.0; _foot = not _foot
				if state == "graze" and not puppet and p.distance_squared_to(mgr.player_pos) < 900.0: mgr.stepped.emit(self)
				if mgr.tracks and p.distance_squared_to(mgr.player_pos) < 122500.0 and p.y > world.WATER_LEVEL:
					mgr.tracks.add(self, p, heading, speed, _foot)
		elif not far:
			global_position.y = world.ground_y(global_position.x, global_position.z)
		if far: return
		# animation LOD: deer beyond 150 m update their skeleton at a quarter rate
		var dist_p := global_position.distance_to(mgr.player_pos)
		var lod := dist_p > (45.0 if sp.base in SMALL else 150.0)
		if lod != _anim_lod:
			_anim_lod = lod
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL if lod else AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		if lod:          # 15 updates a second, however often tick() itself runs
			_anim_acc += dt
			if _anim_acc >= 1.0 / 15.0: ap.advance(_anim_acc); _anim_acc = 0.0
		_settle(dt, dist_p)
		_animate()

	## A joined player's copy of a host animal: glide to the streamed position, play the host's animation.
	func puppet_tick(dt: float, far: bool) -> void:
		if dead: return
		var p := global_position
		var gap := p.distance_to(net_pos)
		if gap > 25.0: p = net_pos                                  # first update, or it was far and hidden
		else: p = p.lerp(net_pos, 1.0 - exp(-dt * 8.0))
		heading = lerp_angle(heading, net_heading, 1.0 - exp(-dt * 8.0))
		p.y = world.ground_y(p.x, p.z)
		var moved := Vector2(p.x - global_position.x, p.z - global_position.z).length()
		global_position = p
		if far: return
		_stride += moved
		if _stride > (1.5 if speed < 2.5 else (2.8 if speed < 7.0 else 5.0)):
			_stride = 0.0; _foot = not _foot
			if mgr.tracks and p.y > world.WATER_LEVEL: mgr.tracks.add(self, p, heading, speed, _foot)
			if state == "graze" and speed < 2.5 and p.distance_squared_to(mgr.player_pos) < 900.0: mgr.stepped.emit(self)
		_settle(dt, p.distance_to(mgr.player_pos))
		if net_anim >= 0 and net_anim < Net.ANIM_NAMES.size(): _play(Net.ANIM_NAMES[net_anim], 0.25)
		ap.speed_scale = net_anim_speed

	func _animate() -> void:
		var n := "Stand_Breathing_01"
		var s := speed
		if sp.base == "turkey":
			# toms strut with the fan spread while calm; one walk clip is paced to the ground speed
			n = TURKEY_STRUT if male and state == "graze" and s < 1.0 and (get_instance_id() / 7) % 3 != 0 else TURKEY_WALK
			_play(n, 0.4)
			ap.speed_scale = clampf(s / (0.62 * scale_f), 0.0, 3.6) if s > 0.08 else 0.0
			return
		if SIMPLE.has(sp.base):
			var sc: Dictionary = SIMPLE[sp.base]
			var gait: Dictionary = mgr.gaits.get(sp.base, {})
			if s > 0.08:
				n = sc.run if sc.has("run") and s > sc.run_from else sc.walk
				for gn in gait:                                        # trot, then gallop (with slack so it doesn't flicker between them)
					if s > gait[gn][1] * scale_f * (0.85 if cur_anim == gn else 1.0): n = gn
			elif howl_t > 0.0 and sc.voice != "": n = sc.voice
			elif state == "alert" or look_t > 0.0: n = sc.alert
			else: n = sc.graze if sc.has("graze") and state == "graze" and posmod(int(home.x * 13.0 + home.z * 7.0) + Time.get_ticks_msec() / 9000, 2) == 0 else sc.idle      # feed and look up by turns
			_play(n, 0.3)
			var hold: bool = n == sc.idle and sc.has("idle_hold")
			if n == sc.walk: ap.speed_scale = clampf(s / (sc.pace * scale_f), 0.3, 4.0)
			elif gait.has(n): ap.speed_scale = clampf(s / (gait[n][0] * scale_f), 0.45, 2.4)
			elif sc.has("run") and n == sc.run: ap.speed_scale = clampf(s / (sc.run_pace * scale_f), 0.5, 2.5)
			else: ap.speed_scale = 0.0 if hold else 1.0
			if hold and absf(ap.current_animation_position - float(sc.idle_hold)) > 0.05: ap.seek(float(sc.idle_hold), true)
			return
		if bedded or (resting and s < 0.15): n = "Lying_Breathing_01"
		elif s < 0.15: n = "Stand_Eating_01" if state == "graze" and awareness < 0.15 else ("Stand_Idle_02" if state == "alert" or look_t > 0.0 else "Stand_Breathing_01")
		elif s < 2.6: n = "Walk"
		elif s < 6.5: n = "Trot"
		elif s < 10.5: n = "Run"
		else: n = "Sprint"
		if posed == "stand": n = "Stand_Breathing_01"                  # head up, looking on
		_play(n, 0.25)
		var ns: float = mgr.native_speed[sp.base].get(n, 0.0)
		ap.speed_scale = clampf(s / (ns * scale_f), 0.4, 2.2) if ns > 0.1 and s > 0.15 else 1.0

	## Herd mates and hunters are solid too: step aside from them (middle circles; their noses may brush).
	func _keep_apart(np: Vector3) -> Vector3:
		for o in group.members:
			if o == self or o.dead: continue
			np = _apart_from(np, o.global_position, body_r + o.body_r + 0.25)
		np = _apart_from(np, mgr.player_pos, body_r + 0.35)
		return np

	func _apart_from(np: Vector3, c: Vector3, rr: float) -> Vector3:
		var dx := np.x - c.x; var dz := np.z - c.z; var d2 := dx * dx + dz * dz
		if d2 >= rr * rr or d2 < 1e-8: return np
		var d := sqrt(d2)
		np.x = c.x + dx / d * rr; np.z = c.z + dz / d * rr
		return np

	## Where a floating carcass rides: mostly under, the flank showing (it lies on its side).
	func float_y() -> float:
		return world.WATER_LEVEL - (0.12 if sp.base == "turkey" else 0.3) * scale_f

	## A floating carcass drifts (about walking pace in still water, faster with the wind behind it) to the nearest
	## shallows, then settles on the bottom there, within reach of a wading hunter.
	func drift(dt: float) -> void:
		float_t += dt
		var p := global_position
		if shore == null:
			shore = _nearest_shallows(p)
			if shore == null: floating = false; return          # no shore anywhere near (cannot happen on these maps)
		var to: Vector3 = shore - p; to.y = 0.0
		var dist := to.length()
		var h: float = world.height_at(p.x, p.z)
		if h > world.WATER_LEVEL - 0.3 or dist < 0.3:
			floating = false
			p.y = world.ground_y(p.x, p.z)
			global_position = p
			set_meta("sent_dead", false)                     # one last update to joined players: where it beached
			return
		var v := minf(0.7, dist) * to / maxf(dist, 1e-4)
		p.x += v.x * dt; p.z += v.z * dt
		p.y = float_y() + sin(float_t * 1.3) * 0.025          # a gentle bob
		heading = lerp_angle(heading, atan2(to.x, to.z) + PI * 0.5, 1.0 - exp(-dt * 0.3))   # swings broadside to its drift
		rotation.y = heading
		global_position = p

	## The nearest spot where the water is shallow enough to wade up to the carcass (searched outward in rings).
	func _nearest_shallows(p: Vector3):
		for ring in range(1, 90):
			var r := ring * 2.0
			var n := 12 + ring * 2
			var best = null; var best_h := -INF
			for k in n:
				var a := k * TAU / n
				var x := p.x + sin(a) * r; var z := p.z + cos(a) * r
				var h: float = world.height_at(x, z)
				if h > world.WATER_LEVEL - 0.3 and world.in_bounds(x, z, 40.0) and h > best_h: best = Vector3(x, 0.0, z); best_h = h
			if best != null:
				# aim a little past the edge so it grounds in the shallows rather than stopping just short
				var dir: Vector3 = (best - Vector3(p.x, 0.0, p.z)).normalized()
				return best + dir * 1.0
		return null

	## Getting nowhere for a while despite trying to move (penned in by rocks, cliffs and water): drop the goal
	## and head off the other way; after a few tries the herd's home moves too.
	func _watchdog(dt: float, want: float) -> void:
		watch_t += dt
		if watch_t < 6.0: return
		var moved := Vector2(global_position.x - watch_p.x, global_position.z - watch_p.z).length()
		if want > 0.5 and moved < 1.5:
			stuck_n += 1
			goal = null
			detour_h = heading + PI + rnd.randf_range(-0.8, 0.8); detour_t = 3.0
			if stuck_n >= 3 and group.leader == self:
				home += Vector3(rnd.randf_range(-80, 80), 0, rnd.randf_range(-80, 80))
		else: stuck_n = 0
		watch_t = 0.0; watch_p = global_position

	## Daily routine: the herd leader moves the herd between open feed, water and bedding cover.
	func _routine(dt: float) -> void:
		var leader = group.leader
		if leader == self or leader == null or leader.dead:
			need_t -= dt
			if need_t < 0.0:
				need_t = rnd.randf_range(30.0, 70.0)
				group.need = AnimalManager.need_at(world.time_of_day)
				if not _suits(home, group.need):
					for i in 16:
						var ang := rnd.randf() * TAU; var r := rnd.randf_range(45.0, 230.0)
						var c := home + Vector3(sin(ang) * r, 0, cos(ang) * r)
						if world.in_bounds(c.x, c.z, 90.0) and world.slope_at(c.x, c.z) < float(sp.get("steep", 0.13)) and _suits(c, group.need):
							home = c; goal = c; break
			resting = group.need == "rest" and goal == null and _suits(global_position, "rest")
		else:
			resting = leader.resting and leader.global_position.distance_to(global_position) < 28.0 and goal == null

	func _suits(p: Vector3, need: String) -> bool:
		var h: float = world.height_at(p.x, p.z); var d: float = world.density_at(p.x, p.z)
		if sp.base == "moose" and need == "feed": return h > -0.7 and h < 1.6                              # water plants and willows, belly deep if need be
		if sp.base == "pronghorn" and need == "rest": return h > 1.5 and d < 0.15                          # in the open, where they see anything coming
		if sp.base == "bighorn" and need == "rest": return h > 1.5 and d < 0.4 and world.slope_at(p.x, p.z) > 0.06          # on the slope
		match need:
			"feed": return h > 1.2 and d < 0.2
			"drink": return h > 0.15 and h < 1.7
		return h > 1.5 and d > 0.38

	func _pick_goal() -> void:
		var leader = group.leader
		var base: Vector3 = leader.global_position if leader != null and leader != self and not leader.dead else home
		var r := 12.0 if leader != null and leader != self else 60.0
		for i in 6:
			var g := Vector3(base.x + rnd.randf_range(-r, r), 0, base.z + rnd.randf_range(-r, r))
			if world.height_at(g.x, g.z) > (-0.7 if sp.base == "moose" else 1.0) and world.slope_at(g.x, g.z) < float(sp.get("steep", 0.13)) and world.in_bounds(g.x, g.z, 80.0):
				goal = g; return
		if self == leader and rnd.randf() < 0.15:
			home += Vector3(rnd.randf_range(-100, 100), 0, rnd.randf_range(-100, 100))

	# --------------------------------------------------------- hit zones (world space, from the live skeleton)
	func zones() -> Array:
		if sp.base == "turkey":
			var th := bone_pos("RigHead_00"); var tb := bone_pos("RigChest_013"); var tn := bone_pos("RigNeck1_019")
			var ts: float = scale_f
			return [
				{"name": "Head", "type": "brain", "a": th, "r": 0.04 * ts, "bleed": 1.0},
				{"name": "Neck", "type": "spine", "a": tn, "b": th, "r": 0.03 * ts, "bleed": 0.5},
				{"name": "Heart", "type": "organ", "a": tb - Vector3(0, 0.1 * ts, 0), "r": 0.06 * ts, "bleed": 0.11},
				{"name": "Lungs", "type": "organ", "a": tb - Vector3(0, 0.05 * ts, 0), "r": 0.09 * ts, "bleed": 0.06},
				{"name": "Body", "type": "muscle", "a": tb - Vector3(0, 0.1 * ts, 0), "r": 0.17 * ts, "bleed": 0.012},
			]
		var up := global_transform.basis.y.normalized()
		var head := bone_pos("RigHead_00"); var neck := bone_pos("RigNeck1_019")
		var chest := bone_pos("RigChest_013"); var spine := bone_pos("RigSpine1_011"); var pelvis := bone_pos("RigPelvis_02")
		if sp.has("lift"): var lift: Vector3 = up * scale_f * float(sp.lift); neck += lift; chest += lift; spine += lift; pelvis += lift          # a moose stands taller than its bones: its chest is carried above them
		var fwd := (chest - pelvis).normalized()
		var s: float = scale_f * sp.zone
		return [
			{"name": "Brain", "type": "brain", "a": head + up * 0.02 * s, "r": 0.065 * s, "bleed": 1.0},
			{"name": "Neck", "type": "organ", "a": neck, "b": head.lerp(neck, 0.35), "r": 0.085 * s, "bleed": 0.03},
			{"name": "Spine", "type": "spine", "a": pelvis + up * 0.03 * s, "b": neck + up * 0.03 * s, "r": 0.055 * s, "bleed": 0.2},
			{"name": "Heart", "type": "organ", "a": chest - up * 0.27 * s + fwd * 0.12 * s, "r": 0.075 * s, "bleed": 0.11},
			{"name": "Lungs", "type": "organ", "a": chest - up * 0.16 * s, "r": 0.15 * s, "bleed": 0.055},
			{"name": "Liver", "type": "organ", "a": chest - up * 0.2 * s - fwd * 0.3 * s, "r": 0.1 * s, "bleed": 0.012},
			{"name": "Stomach", "type": "organ", "a": spine.lerp(chest, 0.5) - up * 0.22 * s, "r": 0.17 * s, "bleed": 0.0035},
			{"name": "Body", "type": "muscle", "a": pelvis - up * 0.15 * s, "b": chest - up * 0.15 * s, "r": 0.24 * s, "bleed": 0.0015},
			{"name": "Hindquarter", "type": "muscle", "a": pelvis - up * 0.12 * s, "r": 0.17 * s, "bleed": 0.002},
		]

	func raycast(a: Vector3, b: Vector3):
		var c: Vector3 = global_position + Vector3(0, 0.9 * scale_f * sp.zone, 0)
		if _seg_sphere(a, b, c, 1.6 * scale_f * sp.zone) < 0.0: return null
		var first := -1.0; var hit := []
		for z in zones():
			var t := _seg_capsule(a, b, z.a, z.b, z.r) if z.has("b") else _seg_sphere(a, b, z.a, z.r)
			if t >= 0.0:
				hit.append(z)
				if first < 0.0 or t < first: first = t
		if hit.is_empty(): return null
		var has_organ := hit.any(func(z): return z.type != "muscle")
		var out := []
		for z in hit:
			if z.type == "muscle" and has_organ: continue
			out.append(z)
		return {"t": first, "zones": out}

	## A shot that struck the skin at `at`, followed along its line for `reach` metres: everything it went through,
	## nearest first, as {zones (what counts), through: [[name, distance in]], reach}. (raycast() only covers one short
	## step of the shot's flight, which may end under the skin, short of the heart.)
	func shot_path(at: Vector3, dir: Vector3, reach: float) -> Dictionary:
		var a := at - dir * 0.02; var b := at + dir * reach
		var seen := []
		for z in zones():
			var t := _seg_capsule(a, b, z.a, z.b, z.r) if z.has("b") else _seg_sphere(a, b, z.a, z.r)
			if t >= 0.0: seen.append([z, maxf(0.0, a.distance_to(b) * t - 0.02)])
		seen.sort_custom(func(x, y): return x[1] < y[1])
		var has_organ := seen.any(func(s): return s[0].type != "muscle")
		var out := []; var through := []
		for s in seen:
			through.append([s[0].name, s[1]])
			if s[0].type != "muscle" or not has_organ: out.append(s[0])
		# how far it was inside the animal, and whether it came out again
		var depth := 0.0; var s2 := 0.0
		while s2 <= reach + 0.03:
			var q := at + dir * s2
			for z in zones():
				if _near_line(q, z.a, z.b if z.has("b") else z.a) < z.r: depth = s2; break
			s2 += 0.03
		return {"zones": out, "through": through, "reach": reach, "depth": minf(depth, reach), "out": depth < reach - 0.03}

	static func _near_line(q: Vector3, a: Vector3, b: Vector3) -> float:
		var d := b - a; var l := d.length_squared()
		return q.distance_to(a + d * clampf((q - a).dot(d) / l, 0.0, 1.0)) if l > 1e-9 else q.distance_to(a)

	static func _seg_sphere(a: Vector3, b: Vector3, c: Vector3, r: float) -> float:
		var d := b - a; var f := a - c
		var A := d.dot(d); var B := 2.0 * f.dot(d); var C := f.dot(f) - r * r
		var disc := B * B - 4.0 * A * C
		if disc < 0.0 or A < 1e-12: return -1.0
		var sq := sqrt(disc)
		var t1 := (-B - sq) / (2.0 * A); var t2 := (-B + sq) / (2.0 * A)
		if t1 >= 0.0 and t1 <= 1.0: return t1
		if t1 < 0.0 and t2 >= 0.0: return 0.0
		return -1.0

	static func _seg_capsule(a: Vector3, b: Vector3, p: Vector3, q: Vector3, r: float) -> float:
		var best := -1.0
		for i in 6:
			var t := _seg_sphere(a, b, p.lerp(q, i / 5.0), r)
			if t >= 0.0 and (best < 0.0 or t < best): best = t
		return best
