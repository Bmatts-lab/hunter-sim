extends Control
class_name TrophyRoom
## The lodge's trophy room: a log hall with a fire going, where the animals the hunter has had mounted hang on the walls
## and stand on the cupboards, and the best trophy photos are framed by the door. It is a small world of its own in a
## viewport over the lodge screen, so it can be visited from the main menu too, and nothing in the field is touched.
## The static part keeps the books: which harvests are mounted, what it costs, and where each one goes.

signal left

const PRICE := {"deer": 650, "pronghorn": 600, "bighorn": 1100, "elk": 1200, "moose": 1700, "bear": 1900, "turkey": 500, "coyote": 450, "fox": 400, "raccoon": 350, "bobcat": 500}
## How each kind is mounted: a big or a small head on the wall, whole on a cupboard, or whole on the floor.
const KIND := {"deer": "head", "pronghorn": "head", "bighorn": "head", "elk": "big", "moose": "big", "bear": "floor", "turkey": "top", "coyote": "top", "fox": "top", "raccoon": "top", "bobcat": "top"}
const HX := 6.4                     # half the hall, wall to wall
const HZ := 4.4
const WALL := 4.3
const EYE := 1.68
## Places, best first: [x, height, z, facing]. Facing 0 looks to +Z (the back wall looks at the door).
const PLACES := {
	"big": [[0.0, 3.05, -3.55, 0.0], [-3.0, 3.1, -4.2, 0.0], [3.0, 3.1, -4.2, 0.0], [-4.8, 3.1, -4.2, 0.0], [4.8, 3.1, -4.2, 0.0],
		[-6.2, 3.1, -1.8, 90.0], [6.2, 3.1, -1.8, -90.0], [-6.2, 3.1, 2.1, 90.0], [6.2, 3.1, 2.1, -90.0]],
	"head": [[-2.1, 1.72, -4.2, 0.0], [2.1, 1.72, -4.2, 0.0], [-3.25, 1.72, -4.2, 0.0], [3.25, 1.72, -4.2, 0.0], [-4.4, 1.72, -4.2, 0.0], [4.4, 1.72, -4.2, 0.0], [-5.45, 1.72, -4.2, 0.0], [5.45, 1.72, -4.2, 0.0],
		[-6.2, 1.72, -2.55, 90.0], [6.2, 1.72, -2.55, -90.0], [-6.2, 1.72, -1.45, 90.0], [6.2, 1.72, -1.45, -90.0], [-6.2, 1.72, 1.55, 90.0], [6.2, 1.72, 1.55, -90.0], [-6.2, 1.72, 2.65, 90.0], [6.2, 1.72, 2.65, -90.0]],
	"top": [[-2.35, 0.78, -3.75, 0.0], [2.35, 0.78, -3.75, 0.0], [-3.85, 0.78, -3.75, 0.0], [3.85, 0.78, -3.75, 0.0], [-5.3, 0.78, -3.75, 0.0], [5.3, 0.78, -3.75, 0.0],
		[-5.75, 0.78, 0.0, 90.0], [5.75, 0.78, 0.0, -90.0]],
	"floor": [[-4.7, 0.16, 2.75, 128.0], [4.7, 0.16, 2.75, -128.0]],
}

# ------------------------------------------------------------ the books
static func key_of(h: Dictionary) -> String:
	for k in AnimalManager.SPECIES: if AnimalManager.SPECIES[k].name == h.species: return k
	return ""
static func base_of(h: Dictionary) -> String:
	var k := key_of(h); return AnimalManager.SPECIES[k].base if k != "" else ""
static func price(h: Dictionary) -> int: return int(PRICE.get(base_of(h), 0)) + (700 if key_of(h) == "grizzly" else 0)
static func can(h: Dictionary) -> bool: return int(h.pay) >= 0 and KIND.has(base_of(h))        # the warden kept the others
## On the wall now, in the order they were hung.
static func hung() -> Array:
	var out: Array = Game.profile.harvests.filter(func(h): return int(h.get("mount", 0)) == 1)
	out.sort_custom(func(a, b): return float(a.get("mount_n", 0)) < float(b.get("mount_n", 0)))
	return out
## Every one that has ever been mounted, hanging or put away.
static func made() -> int: return Game.profile.harvests.filter(func(h): return int(h.get("mount", 0)) > 0).size()
static func free_places(kind: String) -> int: return PLACES[kind].size() - hung().filter(func(h): return KIND[base_of(h)] == kind).size()
static func places() -> int:
	var n := 0
	for k in PLACES: n += PLACES[k].size()
	return n

## Hangs it (and pays the taxidermist the first time). Returns "" or why not.
static func hang(h: Dictionary) -> String:
	if not can(h) or int(h.get("mount", 0)) == 1: return "It is already on the wall."
	if free_places(KIND[base_of(h)]) <= 0: return "There is no room left for one of these. Take one down first."
	var cost := 0 if int(h.get("mount", 0)) == 2 else price(h)
	if int(Game.profile.cash) < cost: return "You need $%d for that." % cost
	Game.profile.cash = int(Game.profile.cash) - cost
	var n := 0.0
	for o in Game.profile.harvests: n = maxf(n, float(o.get("mount_n", 0)))
	h.mount = 1; h.mount_n = n + 1.0; Game.save_profile()
	return ""
static func take_down(h: Dictionary) -> void: h.mount = 2; Game.save_profile()

## The best of each kind that isn't on the wall: what the taxidermist's list offers (what was already paid for comes first).
static func offers(per_kind := 2) -> Array:
	var by := {}
	for h in Game.profile.harvests:
		if not can(h) or int(h.get("mount", 0)) == 1: continue
		if not by.has(h.species): by[h.species] = []
		by[h.species].append(h)
	var out := []
	for s in by:
		var l: Array = by[s]
		l.sort_custom(func(a, b): return (int(a.get("mount", 0)) > int(b.get("mount", 0))) if int(a.get("mount", 0)) != int(b.get("mount", 0)) else float(a.score) > float(b.score))
		out.append_array(l.slice(0, per_kind))
	return out

## The animal again as it was: its build and its rack, from the log. Logs from before 0.21 don't have the points and the
## age, but the weight gives the age and the score gives the points.
static func looks(h: Dictionary) -> Dictionary:
	var sp: Dictionary = AnimalManager.SPECIES[key_of(h)]; var male: bool = str(h.sex) == str(sp.male); var w := float(h.weight)
	var out := {"w": w, "yg": false, "av": int(h.get("av", int(float(h.get("date", 0.0))) % 3))}
	if h.has("years"): out.yr = float(h.years)
	elif male and sp.base in AnimalManager.HOOFED:
		out.yr = clampf(1.0 + 5.5 * pow(clampf((inverse_lerp(sp.weight_m[0], sp.weight_m[1], w) - 0.07) / 0.86, 0.0, 1.0), 1.0 / 0.7), 1.5, 7.0)
	else: out.yr = 4.0
	if sp.base == "deer" and male:
		var pts := int(h.get("points", 0))
		if pts <= 0:
			var size: float = lerpf(0.6, 1.2, pow(clampf((float(out.yr) - 1.5) / 5.5, 0.0, 1.0), 0.62)) * sp.antler[1] / 1.1
			pts = roundi((float(h.score) - size * 60.0 - w * 0.35) / 18.0) * 2
		out.ps = clampi(pts / 2, 1, 7)
	return out

static func about(h: Dictionary) -> String:
	var gun: Dictionary = Catalog.WEAPONS.get(str(h.get("weapon", "")), {})
	var d := Time.get_datetime_dict_from_unix_time(int(float(h.get("date", 0.0)) + Time.get_time_zone_from_system().bias * 60.0))
	var where: String = Reserve.DEFS[h.reserve].name if Reserve.DEFS.has(h.get("reserve", "")) else ""
	var months := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
	return "  ·  ".join([Game.dist(h.distance) + (" with the %s" % gun.name if not gun.is_empty() else ""), where, "%s %d, %d" % [months[int(d.month) - 1], d.day, d.year]].filter(func(s): return s != ""))
static func title(h: Dictionary) -> String:
	var pts := int(h.get("points", 0)); if pts == 0 and base_of(h) == "deer" and str(h.sex) == "Buck": pts = int(looks(h).ps) * 2
	return "%s, %s%s  ·  score %s" % [h.species, h.sex, "  ·  %d points" % pts if pts > 0 else "", str(h.score)]

# ------------------------------------------------------------ the hall
var am: AnimalManager             # knows how to build the animals (the hunt's own, or one made for the visit)
var crackle: AudioStream
var daylight := 1.0
var vp: SubViewport
var cam: Camera3D
var kit: Structures               # its boxes, logs, materials and fire
var ready_to_walk := false
var pos := Vector3(0.0, EYE, 3.1)
var yaw := 0.0
var pitch := -0.02
var solid: Array[Rect2] = []      # furniture and cupboards, seen from above
var things := []                  # what can be looked at: {at, r, h, node} or {at, r, photo, cap}
var at = null                     # the one in view
var _cap: Label
var _sub: Label
var _keys: Label
var _veil: ColorRect
var _snd: AudioStreamPlayer
var _fire_l: OmniLight3D
var _t := 0.0
var _bob := 0.0
var _was_mouse := Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); mouse_filter = Control.MOUSE_FILTER_STOP; z_index = 4
	var box := SubViewportContainer.new(); box.stretch = true; box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); box.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(box)
	vp = SubViewport.new(); vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_4X if RenderingServer.get_current_rendering_method() == "forward_plus" else Viewport.MSAA_2X; vp.handle_input_locally = false; vp.positional_shadow_atlas_size = 4096; box.add_child(vp)
	_veil = ColorRect.new(); _veil.color = Color(0.03, 0.025, 0.02); _veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _veil.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_veil)
	var foot := VBoxContainer.new(); foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE); foot.offset_top = -128.0; foot.offset_bottom = -22.0; foot.alignment = BoxContainer.ALIGNMENT_END; foot.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(foot)
	_cap = _text(foot, 22, Color(1.0, 0.93, 0.78)); _sub = _text(foot, 15, Color(0.9, 0.88, 0.82)); _keys = _text(foot, 14, Color(0.72, 0.74, 0.7))
	_keys.text = "The lamps are being lit…"
	_was_mouse = Input.mouse_mode
	if not Game.testing: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_viewport().disable_3d = true                   # nobody sees the country outside meanwhile
	await get_tree().process_frame; await get_tree().process_frame
	await _build()
	if not is_inside_tree(): return
	ready_to_walk = true
	create_tween().tween_property(_veil, "color:a", 0.0, 0.5)

func _text(p: Control, size_: int, c: Color) -> Label:
	var l := Label.new(); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.add_theme_font_size_override("font_size", size_); l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85)); l.add_theme_constant_override("outline_size", 6); l.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(l); return l

func leave() -> void:
	if not is_inside_tree(): return
	get_viewport().disable_3d = false
	if not Game.testing: Input.mouse_mode = _was_mouse
	left.emit(); queue_free()

func _exit_tree() -> void:
	if get_viewport() != null: get_viewport().disable_3d = false

func _build() -> void:
	var r := Node3D.new(); vp.add_child(r)
	kit = Structures.new(); r.add_child(kit)
	cam = Camera3D.new(); cam.fov = clampf(float(Game.settings.fov), 60.0, 80.0); cam.near = 0.05; cam.far = 60.0; vp.add_child(cam); cam.current = true
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.02, 0.02, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(1.0, 0.92, 0.82); env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_white = 4.0; env.glow_enabled = true; env.glow_intensity = 0.35; env.glow_bloom = 0.02
	if RenderingServer.get_current_rendering_method() == "forward_plus": env.ssao_enabled = true; env.ssao_radius = 0.6; env.ssao_intensity = 1.6
	cam.environment = env
	var t0 := Time.get_ticks_msec(); _shell(kit); _hearth(kit); _furnish(kit); var t1 := Time.get_ticks_msec(); _photos(kit); _light(kit); var t2 := Time.get_ticks_msec()
	if am == null:
		am = AnimalManager.new(); am.visible = false; vp.add_child(am); await am._prepare_assets()
	var used := {"big": 0, "head": 0, "top": 0, "floor": 0}
	var fresh := []
	for h in hung():
		var kind: String = KIND[base_of(h)]
		if used[kind] >= PLACES[kind].size(): continue
		fresh.append(_mount(h, PLACES[kind][used[kind]], kind, used[kind])); used[kind] += 1
		if fresh.size() % 6 == 0:
			await get_tree().process_frame
			if not is_inside_tree(): return
	for i in 2:                                                        # the skins take hold a frame later
		await get_tree().process_frame
		if not is_inside_tree(): return
	for f in fresh: _stuff(f[0], f[1])
	if Game.testing: print("hall: building %d ms, photos %d ms, animals %d ms" % [t1 - t0, t2 - t1, Time.get_ticks_msec() - t2])
	_look()
	for i in 3:
		await get_tree().process_frame
		if not is_inside_tree(): return

# ------------------------------------------------------------ the building
func _shell(k: Structures) -> void:
	var bark := k._m("bark_brown_02", 0.55, Color(1.0, 0.86, 0.72)); var planks := k._m("weathered_brown_planks", 0.55, Color(0.95, 0.8, 0.66)); var dark := k._m("weathered_brown_planks", 0.8, Color(0.5, 0.38, 0.29))
	k._box(k, Vector3(HX * 2 + 1, 0.2, HZ * 2 + 1), Vector3(0, -0.1, 0), planks)
	for i in 15:
		var y := 0.14 + i * 0.29
		for s in [-1.0, 1.0]:
			k._log(k, Vector3(-HX - 0.3, y, s * (HZ + 0.02)), Vector3(HX + 0.3, y, s * (HZ + 0.02)), 0.155, bark, 14)
			k._log(k, Vector3(s * (HX + 0.02), y + 0.145, -HZ - 0.3), Vector3(s * (HX + 0.02), y + 0.145, HZ + 0.3), 0.155, bark, 14)
	for s in [-1.0, 1.0]:
		k._box(k, Vector3(HX * 2 + 1, WALL + 0.4, 0.1), Vector3(0, WALL * 0.5, s * (HZ + 0.16)), dark); k._box(k, Vector3(0.1, WALL + 3.0, HZ * 2 + 1), Vector3(s * (HX + 0.16), WALL * 0.5 + 1.4, 0), dark)
		for i in 7:                                                    # the gables
			var gy := WALL + 0.17 + i * 0.29; var half := (1.0 - (gy - WALL) / 2.2) * HZ
			if half > 0.3: k._log(k, Vector3(s * (HX + 0.02), gy, -half), Vector3(s * (HX + 0.02), gy, half), 0.155, bark, 14)
		# the roof, and the rafters under it
		var slope := atan2(2.2, HZ); var long := HZ / cos(slope) + 0.3
		k._box(k, Vector3(HX * 2 + 1, 0.12, long), Vector3(0, WALL + 1.1 + 0.14, s * HZ * 0.5), k._m("weathered_brown_planks", 0.6, Color(0.72, 0.56, 0.44)), Vector3(rad_to_deg(slope) * s, 0, 0))
		for i in 7: k._log(k, Vector3(-6.0 + i * 2.0, WALL + 0.02, s * HZ), Vector3(-6.0 + i * 2.0, WALL + 2.2, 0.0), 0.09, bark, 10)
	k._log(k, Vector3(-HX, WALL + 2.18, 0), Vector3(HX, WALL + 2.18, 0), 0.14, bark)
	for x in [-4.0, 0.0, 4.0]: k._log(k, Vector3(x, WALL - 0.02, -HZ), Vector3(x, WALL - 0.02, HZ), 0.17, bark, 14); k._log(k, Vector3(x, WALL, 0), Vector3(x, WALL + 2.1, 0), 0.1, bark)
	# the door, and a window in each gable end with the country behind it
	var z := HZ - 0.15
	things.append({"at": Vector3(0, 1.35, z), "r": 0.6, "door": true})
	k._box(k, Vector3(1.06, 2.1, 0.08), Vector3(0, 1.05, z), k._m("wood_planks_dirt", 0.8, Color(0.82, 0.64, 0.5)))
	for s in [-1.0, 1.0]: k._box(k, Vector3(0.14, 2.24, 0.14), Vector3(s * 0.6, 1.12, z - 0.02), dark)
	k._box(k, Vector3(1.44, 0.15, 0.16), Vector3(0, 2.2, z - 0.02), dark); k._box(k, Vector3(0.05, 0.2, 0.05), Vector3(0.4, 1.05, z - 0.08), k._flat(Color(0.15, 0.13, 0.1), 0.35, 0.8))
	var view: Texture2D = load("res://assets/ui/window_view.jpg") if ResourceLoader.exists("res://assets/ui/window_view.jpg") else null
	for s in [-1.0, 1.0]:
		var x: float = s * (HX - 0.17); var gm := StandardMaterial3D.new(); gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.albedo_color = Color(0.03, 0.035, 0.06).lerp(Color(1.15, 1.12, 1.05), daylight)
		if view != null: gm.albedo_texture = view; gm.uv1_scale = Vector3(-1.0 if s > 0.0 else 1.0, 1, 1)
		var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(1.9, 1.25); q.mesh = qm; q.material_override = gm; q.position = Vector3(x, 1.95, 0); q.rotation.y = -s * PI / 2.0; k.add_child(q)
		for t in [-1.0, 1.0]:
			k._box(k, Vector3(0.14, 1.45, 0.12), Vector3(x - s * 0.02, 1.95, t * 1.0), dark); k._box(k, Vector3(0.16, 0.12, 2.24), Vector3(x - s * 0.03, 1.95 + t * 0.68, 0), dark)
		k._box(k, Vector3(0.07, 1.3, 0.05), Vector3(x - s * 0.02, 1.95, 0), dark); k._box(k, Vector3(0.07, 0.05, 1.9), Vector3(x - s * 0.02, 1.95, 0), dark)
	# cupboards for the small ones
	for p in PLACES.top:
		var wide: float = 1.42 if p[3] == 0.0 else 1.5; var turned: bool = p[3] != 0.0; var c := Vector3(p[0], 0.38, p[2])
		var size_ := Vector3(wide, 0.7, 0.62) if not turned else Vector3(0.62, 0.7, wide)
		k._box(k, size_, c, k._m("wood_planks_dirt", 0.9, Color(0.62, 0.46, 0.35))); k._box(k, size_ + Vector3(0.06, -0.66, 0.06), c + Vector3(0, 0.37, 0), dark)
		var out := Vector3(sin(deg_to_rad(p[3])), 0, cos(deg_to_rad(p[3]))); var side := Vector3(out.z, 0, -out.x)
		for s in [-1.0, 1.0]:
			k._box(k, (side.abs() * (wide * 0.44) + out.abs() * 0.02 + Vector3(0, 0.52, 0)), c + out * 0.315 + side * s * wide * 0.235, k._m("weathered_brown_planks", 1.1, Color(0.7, 0.54, 0.42)))
			k._box(k, Vector3(0.03, 0.09, 0.03), c + out * 0.34 + side * s * 0.07, k._flat(Color(0.35, 0.27, 0.14), 0.4, 0.9))
		solid.append(Rect2(c.x - size_.x * 0.5, c.z - size_.z * 0.5, size_.x, size_.z))
	for p in PLACES.floor:                                            # low stands for the bears
		var c := Vector3(p[0], 0.08, p[2]); k._box(k, Vector3(1.15, 0.16, 2.3), c, k._m("wood_planks_dirt", 0.7, Color(0.5, 0.37, 0.28)), Vector3(0, p[3], 0))
		solid.append(Rect2(c.x - 1.0, c.z - 0.9, 2.0, 1.9))

func _hearth(k: Structures) -> void:
	var stone := k._m("rustic_stone_wall", 0.55, Color(0.92, 0.88, 0.84)); var z := -HZ + 0.35
	for s in [-1.0, 1.0]: k._box(k, Vector3(0.62, 1.3, 0.9), Vector3(s * 0.94, 0.65, z), stone)
	k._box(k, Vector3(2.5, WALL + 1.6 - 1.2, 0.9), Vector3(0, 1.2 + (WALL + 0.4) * 0.5, z), stone)                 # breast and chimney
	k._box(k, Vector3(1.4, 1.3, 0.1), Vector3(0, 0.65, z - 0.42), k._flat(Color(0.05, 0.04, 0.035), 1.0)); k._box(k, Vector3(2.7, 0.12, 1.5), Vector3(0, 0.06, z + 0.32), stone)
	k._log(k, Vector3(-1.45, 1.5, z + 0.52), Vector3(1.45, 1.5, z + 0.52), 0.11, k._m("bark_brown_02", 0.6, Color(0.8, 0.66, 0.54)))                # the mantel, a split log
	k._box(k, Vector3(2.8, 0.05, 0.34), Vector3(0, 1.62, z + 0.54), k._m("weathered_brown_planks", 0.8, Color(0.62, 0.48, 0.38)))
	for i in 3: k._log(k, Vector3(-0.38 + i * 0.05, 0.2 + i * 0.1, z + 0.02 - i * 0.1), Vector3(0.38 - i * 0.04, 0.2 + i * 0.12, z - 0.08 + i * 0.09), 0.075, k._m("bark_brown_02", 0.9, Color(0.35, 0.28, 0.24)), 9)
	k._fire(k, Vector3(0, 0.34, z - 0.02), 0.95)
	var puffs := k.find_children("*", "CPUParticles3D", false, false)
	for i in range(1, puffs.size()): puffs[i].free()              # the chimney draws well: no smoke in the room
	_fire_l = k._fire_lights[0]; _fire_l.position = Vector3(0, 0.75, z + 0.75); _fire_l.omni_range = 9.0; _fire_l.shadow_enabled = true; _fire_l.shadow_bias = 0.06
	var clock := k._prop(k, "mantel_clock_01", Vector3(0.72, 1.645, z + 0.5), 0.0)
	if clock != null: clock.scale *= 0.9
	solid.append(Rect2(-1.4, -HZ, 2.8, 1.25))
	_snd = AudioStreamPlayer.new(); add_child(_snd)
	if crackle != null: _snd.stream = crackle; _snd.volume_db = -20.0; _snd.play()

func _furnish(k: Structures) -> void:
	# rug
	var rug := MeshInstance3D.new(); var rm := BoxMesh.new(); rm.size = Vector3(4.6, 0.025, 3.0); rug.mesh = rm; rug.position = Vector3(0, 0.012, -0.7); k.add_child(rug)
	var mat := StandardMaterial3D.new(); mat.roughness = 1.0; mat.metallic_specular = 0.1; mat.uv1_scale = Vector3(3, 2, 1); mat.albedo_texture = _rug_tex(); rug.material_override = mat
	k._prop(k, "sofa_02", Vector3(0, 0.02, 0.55), PI)
	solid.append(Rect2(-1.0, 0.1, 2.0, 0.95))
	for s in [-1.0, 1.0]: k._prop(k, "ArmChair_01", Vector3(s * 1.95, 0.02, -1.1), -s * 1.25); solid.append(Rect2(s * 1.95 - 0.42, -1.52, 0.84, 0.84))
	# a low table: a slab on two short logs
	var wood := k._m("weathered_brown_planks", 0.9, Color(0.72, 0.55, 0.42))
	k._box(k, Vector3(1.15, 0.07, 0.58), Vector3(0, 0.42, -0.72), wood)
	for s in [-1.0, 1.0]: k._log(k, Vector3(s * 0.38, 0.02, -0.72), Vector3(s * 0.38, 0.39, -0.72), 0.13, k._m("bark_brown_02", 0.6), 12)
	solid.append(Rect2(-0.6, -1.03, 1.2, 0.62))
	k._prop(k, "Lantern_01", Vector3(0.36, 0.455, -0.7), 0.5)
	k._prop(k, "vintage_grandfather_clock_01", Vector3(2.55, 0.0, HZ - 0.36), PI); solid.append(Rect2(2.2, HZ - 0.65, 0.7, 0.65))
	for x in [-2.0, 2.0]:
		var lamp := k._prop(k, "lantern_chandelier_01", Vector3(x * 1.55, 3.05, 0.0), 0.0)
		if lamp != null:
			var bx: AABB = ShapeFit.node_aabb(lamp); lamp.position.y = WALL - 0.55 - bx.end.y * lamp.scale.y
			var glow := MeshInstance3D.new(); var gs := SphereMesh.new(); gs.radius = 0.055; gs.height = 0.13; glow.mesh = gs; glow.position = Vector3(x * 1.55, lamp.position.y + bx.position.y * lamp.scale.y + 0.26, 0)          # the bulb inside
			var gl := StandardMaterial3D.new(); gl.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gl.albedo_color = Color(2.6, 2.0, 1.2); glow.material_override = gl; glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; k.add_child(glow)
			k._log(k, Vector3(x * 1.55, WALL - 0.6, 0), Vector3(x * 1.55, WALL + 2.0, 0), 0.012, k._flat(Color(0.1, 0.08, 0.06), 0.5, 0.7), 6)

## Woven stripes and diamonds, in the colours of a trade blanket.
func _rug_tex() -> ImageTexture:
	var img := Image.create_empty(192, 128, true, Image.FORMAT_RGB8); var rnd := RandomNumberGenerator.new(); rnd.seed = 4
	var cols := [Color(0.42, 0.1, 0.07), Color(0.13, 0.12, 0.13), Color(0.72, 0.62, 0.45), Color(0.2, 0.26, 0.24)]
	for y in 128:
		for x in 192:
			var c: Color = cols[0]; var band := y % 64
			if band < 5 or (band > 27 and band < 32): c = cols[1]
			elif band < 8 or (band > 24 and band < 28): c = cols[2]
			elif band < 25: c = cols[2] if absi(x % 32 - 16) + absi(band - 16) < 6 else (cols[3] if absi(x % 32 - 16) + absi(band - 16) < 11 else cols[0])
			elif absi((x + 16) % 24 - 12) + absi(band - 47) < 8: c = cols[1]
			img.set_pixel(x, y, c * (0.86 + 0.14 * float((x + y) % 2)) * rnd.randf_range(0.93, 1.05))
	img.generate_mipmaps(); return ImageTexture.create_from_image(img)

func _light(k: Structures) -> void:
	for x in [-3.1, 3.1]:
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.86, 0.68); l.light_energy = 2.6; l.omni_range = 8.5; l.omni_attenuation = 1.1; l.position = Vector3(x, 3.05, 0.0); l.shadow_enabled = x > 0.0; k.add_child(l)
	# picture lights: soft pools on the walls
	for p in [[-3.9, -2.3], [3.9, -2.3], [-4.3, 1.6], [4.3, 1.6]]:
		var l := OmniLight3D.new(); l.light_color = Color(1.0, 0.93, 0.82); l.light_energy = 1.5; l.omni_range = 5.0; l.position = Vector3(p[0], 2.7, p[1]); k.add_child(l)
	for s in [-1.0, 1.0]:                                              # day through the windows
		var d := SpotLight3D.new(); d.light_color = Color(0.86, 0.93, 1.0); d.light_energy = 3.2 * daylight; d.spot_range = 7.0; d.spot_angle = 52.0; d.position = Vector3(s * (HX - 0.3), 2.1, 0); d.rotation = Vector3(-0.35, s * PI / 2.0, 0); k.add_child(d)

## The best photo of each kind, framed on both sides of the door.
func _photos(k: Structures) -> void:
	var best := {}
	for h in Game.profile.harvests:
		if str(h.get("photo", "")) == "" or int(h.pay) < 0: continue
		if not best.has(h.species) or float(h.score) > float(best[h.species].score): best[h.species] = h
	var spots := []
	for y in [1.78, 2.62]: for x in [1.35, 2.42, 3.49]: for s in [-1.0, 1.0]: spots.append(Vector3(s * x, y, HZ - 0.18))
	spots = spots.filter(func(p): return p.y > 2.2 or p.x < 2.0 or p.x > 3.2)            # the clock stands there
	var i := 0
	for s in best:
		if i >= spots.size(): break
		var img: Image = Game.load_photo(str(best[s].photo))
		if img == null: continue
		img.resize(720, 450, Image.INTERPOLATE_LANCZOS); img.generate_mipmaps()
		var p: Vector3 = spots[i]; i += 1
		var m := StandardMaterial3D.new(); m.albedo_texture = ImageTexture.create_from_image(img); m.roughness = 0.35; m.metallic_specular = 0.3; m.emission_enabled = true; m.emission_texture = m.albedo_texture; m.emission_energy_multiplier = 0.25
		var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(0.94, 0.5875); q.mesh = qm; q.material_override = m; q.position = p + Vector3(0, 0, -0.045); q.rotation.y = PI; k.add_child(q)
		k._box(k, Vector3(1.05, 0.7, 0.05), p, k._m("wood_planks_dirt", 1.3, Color(0.45, 0.32, 0.24)))
		things.append({"at": p, "r": 0.42, "h": best[s], "photo": true})

# ------------------------------------------------------------ the mounts
func _mount(h: Dictionary, p: Array, kind: String, n: int) -> Array:
	var key := key_of(h); var sp: Dictionary = AnimalManager.SPECIES[key]; var male: bool = str(h.sex) == str(sp.male)
	var spot := Node3D.new(); kit.add_child(spot); spot.position = Vector3(p[0], p[1], p[2]); spot.rotation.y = deg_to_rad(p[3])
	var d := AnimalManager.Deer.new(); d.mgr = am; d.sp = sp; d.puppet = true; d.set_process(false)
	d.group = {"leader": d, "members": [d], "alarm_at": -100.0, "need": "feed"}; spot.add_child(d)
	d.init(male, spot.global_position, 0.0, looks(h)); d.transform = Transform3D.IDENTITY
	if d.rig != null: d.rig.set_on(false)
	# one frame of a clip, held
	var clip: String = AnimalManager.TURKEY_STRUT if sp.base == "turkey" and male else (AnimalManager.TURKEY_WALK if sp.base == "turkey" else (AnimalManager.SIMPLE[sp.base].idle if AnimalManager.SIMPLE.has(sp.base) else "Stand_Breathing_01"))
	d.ap.speed_scale = 1.0; d.ap.play(clip); d.ap.seek(float(AnimalManager.SIMPLE[sp.base].get("idle_hold", 0.3)) if AnimalManager.SIMPLE.has(sp.base) else 0.3, true); d.ap.pause(); d.ap.active = false
	d.sk.force_update_all_bone_transforms()
	var bone := func(b: String) -> Vector3: return spot.global_transform.affine_inverse() * (d.sk.global_transform * d.sk.get_bone_global_pose(d.bones[b]).origin)
	var size_: float = d.scale_f
	if kind in ["head", "big"]:
		# hung through the wall up to the shoulder: the wall hides the rest, and the front legs draw up into the chest
		var turn: float = [0.0, 0.34, -0.34, 0.2, -0.2][n % 5]; var nod: float = 0.55 if kind == "big" else 0.12          # the high ones look down at you
		for part in AnimalRig.body_of(sp.base).neck.slice(0, 3):
			var b := AnimalRig.bone(d.sk, part)
			if b < 0: continue
			var inv: Basis = d.sk.global_transform.basis.inverse()
			AnimalRig.turn_bone(d.sk, b, Quaternion((inv * Vector3.UP).normalized(), turn / 3.0) * Quaternion((inv * spot.global_transform.basis.x).normalized(), nod / 3.0))
		for l in AnimalRig.leg_bones(d.sk, sp.base): d.sk.set_bone_pose_scale(l[2], Vector3.ONE * 0.01)
		d.sk.force_update_all_bone_transforms()
		var chest: Vector3 = bone.call("RigChest_013"); var neck: Vector3 = bone.call("RigNeck1_019")
		var base_y := (chest.y + neck.y) * 0.5; var g: float = maxf(d.body_r, 0.2)
		d.position = Vector3(-chest.x, -base_y, -chest.z + g * 0.15)
		var board := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.94; cm.bottom_radius = 1.0; cm.height = 0.05; cm.radial_segments = 40; board.mesh = cm
		board.basis = Basis(Vector3.RIGHT, PI / 2.0).scaled_local(Vector3(g * 1.25, 1.0, g * 1.62)); board.position = Vector3(0, -g * 0.12, 0.0); board.material_override = kit._m("wood_planks_dirt", 1.0, Color(0.55, 0.38, 0.27)); spot.add_child(board)
		_plate(spot, h, Vector3(0, -g * 1.53, 0.034))
		var head: Vector3 = bone.call("RigHead_00")
		things.append({"at": spot.to_global(head), "r": 0.45 if kind == "head" else 0.7, "h": h, "node": spot})
	else:
		var lift := 0.0
		if kind == "top":
			var slab := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.96; cm.bottom_radius = 1.0; cm.height = 0.04; cm.radial_segments = 36; slab.mesh = cm
			var long: float = clampf(d.body_front + d.body_back, 0.5, 1.2); slab.scale = Vector3(0.27, 1.0, long * 0.52); slab.rotation.y = 1.25 if n % 2 == 0 else -1.25; slab.position.y = 0.02
			slab.material_override = kit._m("wood_planks_dirt", 1.1, Color(0.5, 0.35, 0.25)); spot.add_child(slab); lift = 0.04; d.rotation.y = slab.rotation.y
		d.position.y = lift
		_plate(spot, h, Vector3(0, -0.12, 0.34) if kind == "top" else Vector3(0, -0.02, 1.17))
		things.append({"at": spot.to_global(Vector3(0, 0.35 * size_ if kind == "top" else 0.8, 0)), "r": 0.5 if kind == "top" else 1.0, "h": h, "node": spot})
	return [d, spot]

## The posed animal as plain meshes (no skeleton, no clips): cheap to draw, however many there are.
func _stuff(d, spot: Node3D) -> void:
	var into := spot.global_transform.affine_inverse()
	for mi: MeshInstance3D in d.model.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null: continue
		var mesh: ArrayMesh = mi.bake_mesh_from_current_skeleton_pose() if mi.skin != null and mi.skeleton != NodePath() else mi.mesh
		if mesh == null: continue
		var out := MeshInstance3D.new(); var x: Transform3D = into * mi.global_transform
		out.mesh = mesh
		for k in mesh.get_surface_count(): out.set_surface_override_material(k, mi.get_active_material(k))
		out.transform = x; spot.add_child(out)
	d.queue_free(); spot.remove_child(d)

func _plate(p: Node3D, h: Dictionary, o: Vector3) -> void:
	var l := Label3D.new(); l.text = "%s  %s" % [str(h.species).to_upper(), str(h.score)]; l.font_size = 40; l.pixel_size = 0.00055; l.outline_size = 0; l.modulate = Color(0.12, 0.08, 0.03); l.position = o + Vector3(0, 0, 0.008); l.shaded = true
	var wide: float = l.text.length() * 0.0125 + 0.04
	kit._box(p, Vector3(wide, 0.05, 0.012), o, kit._flat(Color(0.86, 0.66, 0.3), 0.3, 0.85)); p.add_child(l)

# ------------------------------------------------------------ walking about
func _input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if ready_to_walk and not Game.testing: turn(-e.relative.x * 0.0022 * float(Game.settings.sensitivity), -e.relative.y * 0.0022 * float(Game.settings.sensitivity))
		get_viewport().set_input_as_handled(); return
	if (e is InputEventJoypadMotion) and not Controls.edge: return
	if Controls.mode() == "mouse" and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:          # one hand on the mouse: hold to walk, click for the photo
		_held = 0.0 if e.pressed else -1.0
		if not e.pressed and _walk_t < 0.25: use()
		_walk_t = 0.0; get_viewport().set_input_as_handled(); return
	if not e.is_pressed(): return
	if e.is_action_pressed("pause") or e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _open != null: use()                                 # first the photo, then the room
		else: leave()
		return
	if not ready_to_walk: return
	if e.is_action_pressed("interact") or e.is_action_pressed("do") or e.is_action_pressed("fire"): get_viewport().set_input_as_handled(); use()
	elif e.is_action_pressed("set_up"): put_away()
	get_viewport().set_input_as_handled()                 # nothing else hears the keys in here

func turn(dx: float, dy: float) -> void: yaw = wrapf(yaw + dx, -PI, PI); pitch = clampf(pitch + dy, -1.2, 1.2)

var _held := -1.0
var _walk_t := 0.0
var _open: TextureRect
## The photo of what he is looking at, large; again to put it away.
func use() -> void:
	if _open != null: _open.queue_free(); _open = null; return
	if at == null: return
	if at.has("door"): leave(); return
	var img: Image = Game.load_photo(str(at.h.get("photo", "")))
	if img == null: return
	_open = TextureRect.new(); _open.texture = ImageTexture.create_from_image(img); _open.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _open.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_open.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _open.offset_top = 24; _open.offset_bottom = -140; _open.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_open)

func put_away() -> void:
	if at == null or at.has("photo") or at.has("door"): return
	take_down(at.h); at.node.queue_free(); things.erase(at); at = null

func _blocked(x: float, z: float) -> bool:
	const M := 0.3
	if absf(x) > HX - 0.22 - M or absf(z) > HZ - 0.22 - M: return true
	for s in solid: if s.grow(M).has_point(Vector2(x, z)): return true
	return false

func _process(dt: float) -> void:
	if not ready_to_walk: return
	_t += dt
	var by := Controls.look(dt, 1.0, false); turn(-by.x, by.y)
	if _held >= 0.0: _walk_t += dt
	var mv := Controls.move() if _open == null else Vector2.ZERO
	if _held >= 0.0 and _walk_t > 0.25 and _open == null: mv.y = 1.0
	var step := (Vector3(sin(yaw), 0, cos(yaw)) * -mv.y + Vector3(cos(yaw), 0, -sin(yaw)) * mv.x) * 2.3 * dt
	if not _blocked(pos.x + step.x, pos.z): pos.x += step.x
	if not _blocked(pos.x, pos.z + step.z): pos.z += step.z
	_bob = _bob + dt * 7.5 if mv.length() > 0.1 else 0.0
	_look()
	if _fire_l != null: _fire_l.light_energy = 1.9 * (0.82 + 0.18 * sin(_t * 11.0) + 0.1 * sin(_t * 23.7) + 0.06 * sin(_t * 41.0))
	if _snd != null and _snd.playing: _snd.volume_db = -13.0 - 2.2 * Vector2(pos.x, pos.z + HZ).length()
	# what is he looking at?
	var f := -cam.global_transform.basis.z; var best := 0.0; at = null
	for th in things:
		var to: Vector3 = th.at - cam.position; var s: float = 1.0 - f.angle_to(to) / maxf(atan(float(th.r) / to.length()), 0.06)
		if s > best: best = s; at = th
	if at != null and at.has("door"):
		_cap.text = ""; _sub.text = ""; _keys.text = Controls.t("[{interact}]  Back to the lodge")
	elif at != null:
		_cap.text = title(at.h); _sub.text = about(at.h)
		var l := []
		if str(at.h.get("photo", "")) != "": l.append("[{interact}]  " + ("Close" if _open != null else "The photo"))
		if not at.has("photo") and _open == null: l.append("[{set_up}]  Take it down")
		l.append("[{pause}]  Leave"); _keys.text = Controls.t("        ".join(l))
	else:
		var n := hung().size()
		_cap.text = ""; _sub.text = "Nothing hangs here yet. The taxidermist's list is on the Trophy Room page." if n == 0 else ""
		_keys.text = Controls.t("%d of %d places filled        [{pause}]  Leave" % [n, places()])

func _look() -> void:
	cam.position = pos + Vector3(0, sin(_bob) * 0.018, 0); cam.rotation = Vector3(pitch, yaw, 0)
