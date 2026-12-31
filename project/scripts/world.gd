extends Node3D
class_name World
## Builds the current reserve at runtime: Terrain3D ground, dynamic sky, sun, fog, water, vegetation, props
## and the lodge, camps and hunting towers (see Structures).

const SIZE := 2048
const HALF := SIZE / 2
const WATER_LEVEL := 0.0
# ground texture slots painted by the control map (tools/build_terrain_data.gd): [name, uv scale]
const TEXTURES := [["Forest floor", 0.22], ["Rock", 0.07], ["Leaf litter", 0.3], ["Grass", 0.4], ["Sand", 0.3],
	["Pebbles", 0.5], ["Trail dirt", 0.42], ["Snow", 0.15], ["Mud", 0.35], ["Dry meadow", 0.38]]

signal built
signal progress(text: String)

var terrain: Terrain3D
var sun: DirectionalLight3D
var env: Environment
var flash := 0.0                # lightning, 0..1, fades in a fraction of a second
var sky_mat: ShaderMaterial
var density_img: Image
var time_of_day := 6.0      # hours
var daylight := 1.0
var cover := 0.4            # cloud cover 0..1 (drifts through the day)
var cover_target := 0.4
var cloud_off := Vector2.ZERO
var quality := "medium"
var rng := RandomNumberGenerator.new()
var structures: Structures
var _sky_t := 0.0
var _weather_t := 0.0
var weather: Weather
var mist: Mist

# [scene, visibility range (m), casts shadow, has impostor LOD]
var mesh_defs := [
	["douglas_fir", 1100.0, true, true],   # 0
	["pack_00", 1000.0, true, true],       # 1 pine
	["pack_01", 1000.0, true, true],       # 2 pine
	["pack_02", 600.0, true, true],        # 3 young pine
	["pack_03", 800.0, true, true],        # 4 broad conifer
	["pack_04", 120.0, true, false],       # 5 sapling
	["pack_06", 800.0, true, true],        # 6 dead snag
	["pack_07", 500.0, true, true],        # 7 broken snag
	["fern_02_0", 55.0, false, false],     # 8
	["fern_02_1", 55.0, false, false],     # 9
	["shrub_02", 110.0, false, false],     # 10
	["rock_moss_set_01_0", 260.0, true, false], # 11
	["rock_moss_set_01_3", 260.0, true, false], # 12
	["rock_moss_set_02_3", 160.0, true, false], # 13
	["pack_09", 400.0, true, false],       # 14 big mossy boulder
	["tree_stump_01", 90.0, true, false],  # 15
	["moss_01", 1.0, false, false],        # 16 (unused)
	["moss_01", 1.0, false, false],        # 17 (unused)
	["moss_01", 1.0, false, false],        # 18 (unused)
	["pack_05", 120.0, false, false],      # 19 roots / debris
	# made in code (ProcPlants)
	["cottonwood_a", 900.0, true, true],   # 20
	["cottonwood_b", 800.0, true, true],   # 21
	["sagebrush", 150.0, false, true],     # 22
	["cattail", 130.0, false, true],       # 23
]
const PROC_FROM := 20

func build(q: String = "medium") -> void:
	quality = q
	rng.seed = int(Reserve.cfg.seed)
	var dir := Reserve.dir()
	progress.emit("Reading the survey maps")
	await get_tree().process_frame
	density_img = Game.load_image(dir + "density.png")
	_load_heights()
	trail_img = Game.load_image(dir + "trail.png")
	cover = clampf(float(Reserve.cfg.air.clouds) + rng.randf_range(-0.2, 0.2), 0.05, 0.9); cover_target = cover
	_build_environment()
	progress.emit("Laying the ground")
	await get_tree().process_frame
	await _build_terrain()
	_build_water()
	progress.emit("Raising the lodge and camps")
	await get_tree().process_frame
	structures = Structures.new(); add_child(structures); structures.build(self)
	progress.emit("Planting the forest")
	await get_tree().process_frame
	_scatter()
	structures.build_towers()
	if Reserve.id == "prairie": structures.build_ranch()
	_scatter_props()
	progress.emit("Growing the grass")
	await get_tree().process_frame
	_build_grass()
	mist = Mist.new(); add_child(mist); mist.setup(self)
	built.emit()

# ---------------------------------------------------------------- environment
func _build_environment() -> void:
	sky_mat = ShaderMaterial.new(); sky_mat.shader = load("res://scripts/sky.gdshader")
	var cn := FastNoiseLite.new(); cn.seed = 5; cn.frequency = 0.008; cn.fractal_octaves = 5; cn.fractal_gain = 0.55
	var ct := NoiseTexture2D.new(); ct.noise = cn; ct.width = 512; ct.height = 512; ct.seamless = true; ct.generate_mipmaps = true; ct.normalize = true
	sky_mat.set_shader_parameter("cloud_tex", ct)
	sky_mat.set_shader_parameter("haze", Reserve.cfg.air.haze)
	var sky := Sky.new(); sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = quality != "low"
	env.ssao_radius = 1.5; env.ssao_intensity = 2.0
	env.ssil_enabled = quality == "high"
	env.glow_enabled = true; env.glow_intensity = 0.35; env.glow_bloom = 0.04
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_aerial_perspective = 0.7
	env.fog_sky_affect = 0.0
	env.fog_depth_begin = 80.0; env.fog_depth_end = 2400.0
	env.fog_depth_curve = 1.4
	env.volumetric_fog_enabled = quality != "low"
	env.volumetric_fog_albedo = Color(0.85, 0.88, 0.9)
	env.volumetric_fog_anisotropy = 0.6
	env.volumetric_fog_length = 200.0
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_ambient_inject = 0.4
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.0
	env.adjustment_contrast = 1.06
	# "Older PCs" (OpenGL) mode has no volumetric fog or ambient occlusion: plain exponential fog stands in for the
	# haze, and a touch less brightness and more colour make up for the missing contact shadows
	compat = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	if compat:
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.adjustment_brightness = COMPAT_LOOK.brightness
		env.adjustment_saturation = COMPAT_LOOK.saturation
	var we := WorldEnvironment.new(); we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = {"low": 80.0, "medium": 130.0, "high": 220.0}[quality]
	for a in OS.get_cmdline_user_args():          # test overrides: shadow_splits=2 shadow_dist=100
		if a.begins_with("shadow_splits="): sun.directional_shadow_mode = {1: DirectionalLight3D.SHADOW_ORTHOGONAL, 2: DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, 4: DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS}[int(a.split("=")[1])]
		if a.begins_with("shadow_dist="): sun.directional_shadow_max_distance = float(a.split("=")[1])
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.5
	sun.light_angular_distance = 0.5
	sun.light_volumetric_fog_energy = 1.0
	add_child(sun)
	update_sun(1.0)

## Vector toward the sun at this hour: rises in the east at 6:00, sets in the west at 18:00 (north = -Z).
func sun_vector() -> Vector3:
	var ang := (time_of_day - 6.0) / 24.0 * TAU
	return Vector3(cos(ang) * 0.9, sin(ang), 0.35).normalized()

func weather_text() -> String:
	if weather != null and weather.text() != "": return weather.text()
	return "Clear" if cover < 0.25 else ("Fair" if cover < 0.45 else ("Partly cloudy" if cover < 0.65 else ("Mostly cloudy" if cover < 0.82 else "Overcast")))

func update_sun(dt := 0.0, wind = null) -> void:
	var dir := sun_vector()
	var elev := dir.y
	daylight = smoothstep(-0.12, 0.25, elev)
	var golden := smoothstep(-0.1, 0.05, elev) * (1.0 - smoothstep(0.05, 0.35, elev))
	var overcast := smoothstep(0.55, 0.95, cover)
	var moon := Vector3(-dir.x, absf(dir.y) * 0.8 + 0.25, -dir.z).normalized()
	if elev > -0.08:
		sun.look_at_from_position(Vector3.ZERO, -dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.FORWARD)
		sun.light_energy = 2.3 * smoothstep(-0.05, 0.15, elev) * lerpf(1.0, 0.3, overcast)
		sun.light_color = Color(1.0, lerpf(0.97, 0.66, golden), lerpf(0.92, 0.45, golden)).lerp(Color(0.9, 0.93, 1.0), overcast * 0.6)
		sun.shadow_enabled = true
	else:
		sun.look_at_from_position(Vector3.ZERO, -moon, Vector3.UP)
		sun.light_energy = (1.15 if Reserve.night_only() else 0.24) * lerpf(1.0, 0.45, overcast)          # the night map hunts by a bright moon
		sun.light_color = Color(0.6, 0.7, 1.0)
	if Reserve.night_only():        # moonlight fills the shadows: you can make out the ground and an animal nearby without thermal
		env.ambient_light_color = Color(0.36, 0.43, 0.6); env.ambient_light_sky_contribution = lerpf(0.3, 1.0, daylight)
	env.ambient_light_energy = lerpf((0.6 if compat else 0.32) if Reserve.night_only() else 0.9, 1.0, daylight)        # the sky shader itself darkens at night
	if compat and not Reserve.night_only():          # OpenGL gets little light from the sky: fill the shadows with a plain sky colour
		env.ambient_light_sky_contribution = 0.35; env.ambient_light_color = Color(0.85, 0.95, 1.1) * lerpf(0.1, 1.0, daylight)
	if flash > 0.0:                  # lightning: the whole landscape lights up for a moment
		env.ambient_light_energy += flash * lerpf(3.0, 1.0, daylight)
		flash = maxf(0.0, flash - dt * 7.0)
	# weather: cloud cover wanders slowly, clouds drift on the wind
	_weather_t -= dt
	if _weather_t < 0.0:
		_weather_t = 240.0
		cover_target = clampf(float(Reserve.cfg.air.clouds) + rng.randf_range(-0.38, 0.38), 0.03, 0.95)
		if weather != null: weather.roll()
	var storm := 0.0
	if weather != null:
		weather.update(dt, wind); storm = weather.amount
		if weather.target > 0.0: cover_target = maxf(cover_target, 0.9)
	cover = move_toward(cover, cover_target, dt * (0.004 if weather != null and weather.target > 0.0 else 0.0012))
	sun.shadow_opacity = 1.0 - storm * 0.65
	sun.light_energy *= 1.0 - storm * (0.6 if daylight > 0.1 else 0.3)
	if wind != null: cloud_off += Vector2(wind.dir.x, wind.dir.z) * wind.speed * dt * 0.00018
	_sky_t -= dt
	if _sky_t <= 0.0:
		_sky_t = 0.25
		sky_mat.set_shader_parameter("sun_dir", dir)
		sky_mat.set_shader_parameter("moon_dir", moon)
		sky_mat.set_shader_parameter("cover", cover); sky_mat.set_shader_parameter("storm", storm); sky_mat.set_shader_parameter("storm_lum", 0.75 if compat else 0.46)
		sky_mat.set_shader_parameter("cloud_off", cloud_off)
	var air: Dictionary = Reserve.cfg.air
	var fogk: float = air.fog
	var dawn := smoothstep(4.0, 5.5, time_of_day) * (1.0 - smoothstep(7.5, 9.5, time_of_day))      # morning mist burns off
	env.fog_density = (0.0005 + 0.0006 * overcast + 0.0012 * dawn) * fogk
	if compat: env.fog_density = (COMPAT_LOOK.fog + 0.0005 * overcast + 0.0009 * dawn + 0.0002 * golden) * fogk
	env.volumetric_fog_density = (0.0012 + 0.0045 * dawn + 0.001 * overcast + golden * 0.0015) * fogk
	var murk := storm * (2.2 if weather != null and weather.snow else 1.0)
	env.fog_density += murk * 0.0011; env.volumetric_fog_density += murk * 0.0012
	var haze: Color = air.haze
	env.fog_light_color = haze.lerp(Color(0.95, 0.68, 0.48), golden * 0.55).lerp(Color(0.6, 0.63, 0.67), overcast * 0.5).lerp(Color(0.66, 0.69, 0.72), storm * 0.6) * lerpf(0.035, 0.72 if compat else 1.0, daylight)
	if mist != null:
		var lit: Color = env.fog_light_color.lerp(Color(1.0, 0.98, 0.95) * lerpf(0.05, 1.0, daylight), 0.35)
		mist.update(dt, dawn if not thermal else 0.0, lit, wind, (1.0 - overcast * 0.6) * (1.0 - storm))
	if thermal:                     # heat, not light: the same flat picture by day or night
		env.ambient_light_energy = 1.0; sun.light_energy = 0.0; sun.shadow_enabled = false

# ---------------------------------------------------------------- terrain
func _tex(path: String) -> ImageTexture:
	var img := Game.load_image(path)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_terrain() -> void:
	terrain = Terrain3D.new()
	terrain.name = "Terrain3D"
	terrain.collision_mode = 0      # DISABLED: nothing uses physics; ground height comes from terrain.data (saves CPU every frame)
	add_child(terrain)
	for i in TEXTURES.size():
		var ta := Terrain3DTextureAsset.new(); ta.name = TEXTURES[i][0]
		ta.albedo_texture = _tex("res://assets/terrain/tex/t%d_albedo_height.webp" % i)
		ta.normal_texture = _tex("res://assets/terrain/tex/t%d_normal_rough.webp" % i)
		ta.uv_scale = TEXTURES[i][1]
		ta.detiling_rotation = 0.12; ta.detiling_shift = 0.25      # break up visible repeats
		terrain.assets.set_texture_asset(i, ta)
	terrain.material.world_background = Terrain3DMaterial.NONE
	terrain.material.auto_shader_enabled = false                   # every square metre is painted by the control map
	terrain.material.set_shader_param("blend_sharpness", 0.85)
	terrain.region_size = Terrain3D.SIZE_1024
	var dir := Reserve.dir()
	var h := Game.load_raw_f32(dir + "height.bin")
	var ctl := Game.load_raw_f32(dir + "control.bin")
	var col := Game.load_image(dir + "color.png")
	terrain.data.import_images([h, ctl, col], Vector3(-HALF, 0, -HALF), 0.0, 1.0)
	var mat := terrain.material
	mat.shader_override = load("res://scripts/terrain.gdshader"); mat.shader_override_enabled = true
	var gc: Dictionary = Reserve.cfg.grass
	mat.set_shader_param("hs_grass_base", gc.base); mat.set_shader_param("hs_grass_tip", gc.tip)
	mat.set_shader_param("hs_grass_dry", gc.dry); mat.set_shader_param("hs_dry_amount", gc.dry_amount)
	_grass_img = Game.load_image(dir + "grass.png"); _grass_img.generate_mipmaps()
	_grass_tex = ImageTexture.create_from_image(_grass_img)
	mat.set_shader_param("hs_grass_map", _grass_tex)
	mat.set_shader_param("hs_grass_radius", {"low": 30.0, "medium": 48.0, "high": 60.0}[quality])
	_build_mesh_assets()
	await get_tree().process_frame

func _build_mesh_assets() -> void:
	var dist_mul: float = {"low": 0.6, "medium": 0.8, "high": 1.0}[quality]
	for i in mesh_defs.size():
		var d: Array = mesh_defs[i]
		var ma := Terrain3DMeshAsset.new()
		ma.name = d[0]
		ma.scene_file = ProcPlants.scene(d[0]) if i >= PROC_FROM else load("res://assets/foliage/%s%s.tscn" % [d[0], "_lod" if d[3] else ""])
		ma.height_offset = 0.0
		if d[3] and i < PROC_FROM: _fix_impostor(ma.scene_file)
		if d[3]:
			ma.last_lod = 1
			ma.last_shadow_lod = 0          # only the full-detail mesh casts shadows
			ma.lod0_range = (110.0 if quality != "low" else 75.0) if d[1] > 200.0 else 35.0
			ma.lod1_range = d[1] * dist_mul
		else:
			ma.last_lod = 0
			ma.lod0_range = d[1] * dist_mul
		if not d[2]: ma.cast_shadows = RenderingServer.SHADOW_CASTING_SETTING_OFF
		terrain.assets.set_mesh_asset(i, ma)

var _kept := []                 # keeps the re-lit impostor meshes loaded
func _fix_impostor(ps: PackedScene) -> void:
	var n := ps.instantiate()
	var lod: MeshInstance3D = n.get_node_or_null("LOD1")
	if lod != null:
		var old = lod.mesh.surface_get_material(0)
		if old is StandardMaterial3D:
			var sm := ShaderMaterial.new(); sm.shader = load("res://scripts/impostor.gdshader")
			sm.set_shader_parameter("tex", old.albedo_texture); sm.set_shader_parameter("tint", old.albedo_color)
			lod.mesh.surface_set_material(0, sm)
		_kept.append(lod.mesh)
	n.free()

var _hdata := PackedFloat32Array()
func _load_heights() -> void:
	_hdata = FileAccess.get_file_as_bytes(Reserve.dir() + "height.bin").to_float32_array()

## Height of the ground as drawn. (Not terrain.data.get_height: that returns the nearest vertex, in 1 m stair steps.)
func height_at(x: float, z: float) -> float:
	if _hdata.is_empty(): return 0.0
	var fx := clampf(x + HALF, 0.0, SIZE - 1.001); var fz := clampf(z + HALF, 0.0, SIZE - 1.001)
	var i := int(fx); var j := int(fz); var tx := fx - i; var tz := fz - j
	var k := j * SIZE + i
	var a := lerpf(_hdata[k], _hdata[k + 1], tx); var b := lerpf(_hdata[k + SIZE], _hdata[k + SIZE + 1], tx)
	return lerpf(a, b, tz)

## Where feet rest at (x, z): the terrain (or the shallows' floor), or a porch/step top within a step of feet_y.
func ground_y(x: float, z: float, feet_y := -INF) -> float:
	var g := maxf(height_at(x, z), WATER_LEVEL - 0.6)
	if feet_y > -1e9: g = maxf(g, obs.ground(x, z, feet_y))
	return g

func normal_at(x: float, z: float) -> Vector3:
	var e := 1.5
	return Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()

func slope_at(x: float, z: float) -> float:
	return 1.0 - normal_at(x, z).y

func density_at(x: float, z: float) -> float:
	var px := clampi(int((x + HALF) / 4.0), 0, density_img.get_width() - 1)
	var pz := clampi(int((z + HALF) / 4.0), 0, density_img.get_height() - 1)
	return density_img.get_pixel(px, pz).r

func in_bounds(x: float, z: float, margin := 20.0) -> bool:
	return absf(x) < HALF - margin and absf(z) < HALF - margin

static func river_x(z: float) -> float:
	return Reserve.river_x(z)

var trail_img: Image
## 1 on the centre line of a trail, falling to 0 twelve metres away.
func trail_at(x: float, z: float) -> float:
	if trail_img == null: return 0.0
	var px := clampi(int((x + HALF) / 2.0), 0, trail_img.get_width() - 1)
	var pz := clampi(int((z + HALF) / 2.0), 0, trail_img.get_height() - 1)
	return trail_img.get_pixel(px, pz).r

## Too deep to wade (lake / sea).
func deep_water(x: float, z: float) -> bool:
	return height_at(x, z) < WATER_LEVEL - 2.2

# ---------------------------------------------------------------- grass
var grass: GrassField
var _grass_img: Image
var _grass_tex: ImageTexture
func _build_grass() -> void:
	var hi := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RF, _hdata.to_byte_array())
	grass = GrassField.new()
	add_child(grass)
	var ht := ImageTexture.create_from_image(hi)
	grass.setup(SIZE, ht, _grass_tex, quality)
	weather = Weather.new(); add_child(weather); weather.setup(self, ht, quality)

# ---------------------------------------------------------------- water
var water_mat: ShaderMaterial
func _ripple(seed_v: int, freq: float) -> NoiseTexture2D:
	var n := FastNoiseLite.new(); n.seed = seed_v; n.frequency = freq; n.fractal_octaves = 4
	var t := NoiseTexture2D.new(); t.noise = n; t.width = 512; t.height = 512
	t.seamless = true; t.as_normal_map = true; t.bump_strength = 5.0; t.generate_mipmaps = true
	return t

func _build_water() -> void:
	water_mat = ShaderMaterial.new(); water_mat.shader = load("res://scripts/water.gdshader")
	water_mat.set_shader_parameter("ripple_a", _ripple(3, 0.02))
	water_mat.set_shader_parameter("ripple_b", _ripple(8, 0.012))
	# the reserve itself, then (on the coast) the open sea out to the horizon west of it
	var rects := [[0.0, 0.0, SIZE, SIZE]]
	if Reserve.cfg.sea: rects.append_array([[-HALF - 4000.0, 0.0, 8000.0, 14000.0], [-HALF + 300.0, -HALF - 3000.0, 600.0, 6000.0], [-HALF + 300.0, HALF + 3000.0, 600.0, 6000.0]])
	for r in rects:
		var plane := PlaneMesh.new(); plane.size = Vector2(r[2], r[3])
		var w := MeshInstance3D.new(); w.mesh = plane; w.material_override = water_mat
		w.position = Vector3(r[0], WATER_LEVEL, r[1])
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(w)

# ---------------------------------------------------------------- props (logs, driftwood, shore rocks)
## Places copies of a glTF model as separate nodes so each one uses the engine's automatic mesh LOD.
func _prop_nodes(path: String, xfs: Array, vis: float) -> void:
	if xfs.is_empty() or not ResourceLoader.exists(path): return
	var scene: PackedScene = load(path)
	for xf in xfs:
		var n: Node3D = scene.instantiate()
		n.transform = xf
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = vis; mi.visibility_range_end_margin = 15.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		add_child(n)

## 0..1 patchiness from two coarse sine waves: used so rocks and deadfall come in bands and pockets
## instead of an even sprinkle over the whole map.
func _patch(x: float, z: float, f: float, seed := 0.0) -> float:
	var v := sin(x * f + seed) * sin(z * f * 0.83 + 1.7 + seed) + 0.6 * sin((x + z) * f * 1.7 + 2.3 + seed)
	return clampf(v * 0.6 + 0.55, 0.0, 1.0)

## Storm blowdown: in a few pockets of old timber, a dozen trees are down, all lying the same way, with
## root plates and broken-off stumps. Hard going on foot, impassable on the quad, and deer bed in it.
func _scatter_blowdowns(lists: Dictionary) -> Array:
	var out := []
	var want := 10 if Reserve.id != "prairie" else 3
	var placed := 0
	var centres := []
	for i in 600:
		if placed >= want: break
		var cx := rng.randf_range(-HALF + 120.0, HALF - 120.0)
		var cz := rng.randf_range(-HALF + 120.0, HALF - 120.0)
		# old timber on ground the wind can get at, well away from the trails and from the last patch
		if density_at(cx, cz) < (0.45 if i < 300 else 0.3) or height_at(cx, cz) < 3.0 or slope_at(cx, cz) > 0.35: continue
		if trail_at(cx, cz) > 0.2: continue
		var crowded := false
		for c in centres:
			if c.distance_to(Vector2(cx, cz)) < 150.0: crowded = true; break
		if crowded: continue
		centres.append(Vector2(cx, cz)); placed += 1
		var fall := rng.randf() * TAU                       # the way the wind laid them
		var n := rng.randi_range(5, 10)
		for k in n:
			var ang := rng.randf() * TAU; var rad := sqrt(rng.randf()) * rng.randf_range(10.0, 22.0)
			var px := cx + cos(ang) * rad; var pz := cz + sin(ang) * rad
			if not in_bounds(px, pz, 40.0) or trail_at(px, pz) > 0.3 or slope_at(px, pz) > 0.4: continue
			var h := height_at(px, pz)
			var yaw := Basis(Vector3.UP, fall + rng.randf_range(-0.45, 0.45))
			out.append(Transform3D(yaw.scaled(Vector3.ONE * rng.randf_range(1.3, 2.4)), Vector3(px, h - 0.05, pz)))
			if rng.randf() < 0.45:                          # the stump it broke off, and the root plate
				var sxf := _xf(px + cos(fall) * rng.randf_range(4.0, 7.0), pz + sin(fall) * rng.randf_range(4.0, 7.0), rng.randf_range(0.9, 1.5), 0.1, 0.1, 0.4)
				lists[15].append(sxf); _add_stump(sxf)
			if rng.randf() < 0.5:
				lists[19].append(_xf(px + rng.randf_range(-3.0, 3.0), pz + rng.randf_range(-3.0, 3.0), rng.randf_range(0.9, 1.6), 0.1, 0.2, 0.3))
	return out

func _scatter_props() -> void:
	var logs := []; var logs2 := []; var drift := []
	logs += _blowdown
	var step := 30.0
	var z: float = -HALF + step
	while z < HALF - step:
		var x: float = -HALF + step
		while x < HALF - step:
			var px: float = x + rng.randf_range(-0.5, 0.5) * step; var pz: float = z + rng.randf_range(-0.5, 0.5) * step
			var h := height_at(px, pz); var d := density_at(px, pz); var r := rng.randf()
			x += step
			if trail_at(px, pz) > 0.3 or slope_at(px, pz) > 0.35 or tree_near(px, pz, 1.2) or ShootingRange.in_lane(px, pz, 4.0): continue
			var yaw := Basis(Vector3.UP, rng.randf() * TAU)
			if d > 0.35 and r < 0.022 and h > 2.0:
				if r < 0.014: logs.append(Transform3D(yaw.scaled(Vector3.ONE * rng.randf_range(1.4, 2.6)), Vector3(px, h - 0.05, pz)))
				else: logs2.append(Transform3D(yaw.scaled(Vector3.ONE * rng.randf_range(0.8, 1.25)), Vector3(px, h + 0.18, pz)))
			elif not Reserve.cfg.sea and Reserve.id != "prairie" and h > 0.3 and h < 1.3 and r > 0.75:          # logs washed up round the lakes and river bars
				drift.append(Transform3D(yaw.scaled(Vector3.ONE * rng.randf_range(0.6, 1.0)), Vector3(px, h + 0.1, pz)))
			elif Reserve.cfg.sea and h > 0.5 and h < 2.4 and px < Reserve.coast_x(pz) + 70.0 and r < 0.5:
				drift.append(Transform3D(yaw.scaled(Vector3.ONE * rng.randf_range(0.7, 1.2)), Vector3(px, h + 0.12, pz)))
		z += step
	var md := "res://assets/polyhaven/models/"
	var log_a := md + "dead_tree_trunk/dead_tree_trunk_2k.gltf"; var log_b := md + "dead_tree_trunk_02/dead_tree_trunk_02_1k.gltf"
	_prop_nodes(log_a, logs, 70.0)
	_prop_nodes(log_b, logs2 + drift, 80.0)
	var fit_a := ShapeFit.log_fit(log_a); var fit_b := ShapeFit.log_fit(log_b)
	for xf in logs: _add_log(xf, fit_a, "log")
	for xf in logs2: _add_log(xf, fit_b, "log")
	for xf in drift: _add_log(xf, fit_b, "driftwood")
	print("props: %d logs, %d driftwood" % [logs.size() + logs2.size(), drift.size()])

# ---------------------------------------------------------------- vegetation
## base_r: footprint radius; on a slope the object is sunk by the rise across it so no edge floats.
func _xf(x: float, z: float, s: float, sink := 0.15, tilt := 0.04, base_r := 0.0) -> Transform3D:
	var b := Basis(Vector3.UP, rng.randf() * TAU)
	b = Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf() * tilt) * b
	var n := normal_at(x, z)
	var grad := sqrt(maxf(0.0, 1.0 - n.y * n.y)) / maxf(n.y, 0.2)
	return Transform3D(b.scaled(Vector3.ONE * s), Vector3(x, height_at(x, z) - sink - grad * base_r * s, z))

var _blowdown := []       # fallen trees of the storm patches, laid out with the rest of the scatter

func _scatter() -> void:
	var spacing: float = {"low": 11.0, "medium": 8.5, "high": 7.0}[quality]
	var prairie := Reserve.id == "prairie"
	var lists := {}
	for i in mesh_defs.size(): lists[i] = [] as Array[Transform3D]
	var t0 := Time.get_ticks_msec()
	# --- trees
	var z: float = -HALF + spacing
	while z < HALF - spacing:
		var x: float = -HALF + spacing
		while x < HALF - spacing:
			var px: float = x + rng.randf_range(-0.45, 0.45) * spacing
			var pz: float = z + rng.randf_range(-0.45, 0.45) * spacing
			var d := density_at(px, pz)
			var h := height_at(px, pz)
			var on_trail := trail_at(px, pz) > 0.6 or slope_at(px, pz) > 0.3          # (nothing takes root on a cliff either)
			if h > 1.5 and not on_trail and _open_view(px, pz, 42.0): pass
			elif h > 1.5 and not on_trail and rng.randf() < d * (0.75 if prairie else 0.95):
				var r := rng.randf()
				var id := 0
				var s := 1.0
				if prairie:
					id = 20 if r < 0.42 else (21 if r < 0.8 else (22 if r < 0.93 else 6)); s = rng.randf_range(0.8, 1.25)
				elif r < 0.48: id = 0; s = rng.randf_range(0.8, 1.35)
				elif r < 0.66: id = 1; s = rng.randf_range(0.9, 1.5)
				elif r < 0.80: id = 2; s = rng.randf_range(0.9, 1.5)
				elif r < 0.88: id = 3; s = rng.randf_range(0.8, 1.3)
				elif r < 0.93: id = 4; s = rng.randf_range(0.9, 1.4)
				elif r < 0.97: id = 5; s = rng.randf_range(0.8, 1.6)
				elif r < 0.985: id = 6; s = rng.randf_range(0.9, 1.3)
				else: id = 7; s = rng.randf_range(0.9, 1.3)
				var txf := _xf(px, pz, s, 0.3, 0.03, 1.1 if id == 0 else 0.8)
				lists[id].append(txf)
				if id == 22: pass                                  # sagebrush: you push through it
				elif id != 5: _add_tree_fit(id, txf)
				else: obs.add_cylinder(px, pz, 0.12 * s, h - 1.0, h + 2.6 * s, TRUNK, Obstacles.WOOD, "sapling")
			# lone trees in meadows
			elif h > 1.5 and not on_trail and d < 0.1 and rng.randf() < 0.015:
				var lxf := _xf(px, pz, rng.randf_range(1.0, 1.4), 0.3, 0.02, 0.75)
				lists[20 if prairie else 0].append(lxf); _add_tree_fit(20 if prairie else 0, lxf)
			x += spacing
		z += spacing
	# --- understory, rocks, grass
	var us: float = {"low": 4.5, "medium": 3.2, "high": 2.6}[quality]
	z = -HALF + us
	while z < HALF - us:
		var x: float = -HALF + us
		while x < HALF - us:
			var px: float = x + rng.randf_range(-0.5, 0.5) * us
			var pz: float = z + rng.randf_range(-0.5, 0.5) * us
			var h := height_at(px, pz)
			if h > 0.8 and trail_at(px, pz) < 0.7:
				var d := density_at(px, pz)
				var sl := slope_at(px, pz)
				var r := rng.randf()
				if prairie and d < 0.3 and h > 1.2 and r > 0.9 and (_sage(px, pz) > 0.12 and r < 0.9 + 0.09 * _sage(px, pz) * 4.0):
					lists[22].append(_xf(px, pz, rng.randf_range(0.6, 1.25), 0.04, 0.1, 0.3))
				elif sl > 0.42:
					# broken rock on the steep ground: cliff bands and outcrops, in patches rather than evenly
					if r < (0.10 + (sl - 0.42) * 0.6) * _patch(px, pz, 0.013) and not _open_view(px, pz, 14.0):
						var cid: int = [11, 12, 13, 14, 14][rng.randi() % 5]
						var cxf := _xf(px, pz, rng.randf_range(0.9, 2.3), 0.5, 0.5, 1.15)
						lists[cid].append(cxf)
						_add_rock(cid, cxf, h)
				elif sl > 0.25 and r < 0.04 + sl * 0.25 and not _open_view(px, pz, 14.0):
					var rid: int = [11, 12, 13, 14][rng.randi() % 4]
					var rxf := _xf(px, pz, rng.randf_range(0.6, 1.6), 0.35, 0.6, 1.15)
					lists[rid].append(rxf)
					_add_rock(rid, rxf, h)
				elif d > 0.3 and r < 0.18 * d:
					lists[[8, 9][rng.randi() % 2]].append(_xf(px, pz, rng.randf_range(1.1, 2.0), 0.02, 0.15, 0.3))
				elif d > 0.25 and r < 0.2 * d:
					lists[10].append(_xf(px, pz, rng.randf_range(0.5, 0.9), 0.05, 0.1, 0.5))
				elif d > 0.4 and r < 0.205 * d:
					var did: int = [15, 19][rng.randi() % 2]
					var dxf := _xf(px, pz, rng.randf_range(0.8, 1.3), 0.1, 0.1, 0.4)
					lists[did].append(dxf)
					if did == 15: _add_stump(dxf)       # 19 is a low tangle of roots and twigs: you push through it
			x += us
		z += us
	_scatter_shores(lists)
	_blowdown = _scatter_blowdowns(lists)
	_clear_lane(lists)
	_index_trees(lists)
	for id in BRUSH: _brush[id] = lists.get(id, [])
	var total := 0
	for id in lists:
		if lists[id].size():
			terrain.instancer.add_transforms(id, lists[id])
			total += lists[id].size()
	print("Scattered %d instances in %d ms" % [total, Time.get_ticks_msec() - t0])

## Plants you walk through but can't see through: [kind -> how much it hides].
const BRUSH := {5: 1.5, 8: 0.35, 9: 0.35, 10: 1.2, 19: 0.4, 22: 1.0, 23: 1.4}
var _brush := {}
## Those within r of a spot: Vector3(x, z, how much it hides) each.
func brush_near(p: Vector3, r: float) -> Array:
	var out := []; var rr := r * r
	for id in _brush:
		for xf: Transform3D in _brush[id]:
			var dx := xf.origin.x - p.x
			if absf(dx) > r: continue
			var dz := xf.origin.z - p.z
			if dx * dx + dz * dz < rr: out.append(Vector3(xf.origin.x, xf.origin.z, BRUSH[id]))
	return out

## Every tree of trunk size, by 12 m square: [kind, transform] (for hanging a tree stand).
var _trees := {}
func _index_trees(lists: Dictionary) -> void:
	for id in TRUNK_FIT:
		for xf: Transform3D in lists.get(id, []):
			var k := Vector2i(floori(xf.origin.x / 12.0), floori(xf.origin.z / 12.0))
			if not _trees.has(k): _trees[k] = []
			_trees[k].append([id, xf])

func trees_near(p: Vector3) -> Array:
	var out := []; var c := Vector2i(floori(p.x / 12.0), floori(p.z / 12.0))
	for j in range(-1, 2): for i in range(-1, 2): out.append_array(_trees.get(c + Vector2i(i, j), []))
	return out

## The shooting range's line of fire: whatever grew or lay there goes (everything else stays where it always was).
func _clear_lane(lists: Dictionary) -> void:
	for id in lists:
		var wide := 2.5 if id in [0, 1, 2, 3, 4, 6, 7, 20, 21] else 0.0          # trees also keep their branches out of it
		var kept: Array[Transform3D] = []
		for xf: Transform3D in lists[id]:
			if not ShootingRange.in_lane(xf.origin.x, xf.origin.z, wide): kept.append(xf)
		lists[id] = kept
	_blowdown = _blowdown.filter(func(xf): return not ShootingRange.in_lane(xf.origin.x, xf.origin.z, 4.0))
	obs.remove(func(tag, x, z): return tag in ["trunk", "sapling", "rock", "stump"] and ShootingRange.in_lane(x, z, 2.5 if tag == "trunk" else 0.0))

## Named lookouts keep their view: no trees (or, closer in, boulders) within r.
func _open_view(x: float, z: float, r: float) -> bool:
	for p in Reserve.places():
		if "Lookout" in p[0] and Vector2(x - p[1], z - p[2]).length_squared() < r * r: return true
	return false

var _sage_n: FastNoiseLite
func _sage(x: float, z: float) -> float:
	if _sage_n == null: _sage_n = FastNoiseLite.new(); _sage_n.seed = 77; _sage_n.frequency = 0.011
	return _sage_n.get_noise_2d(x, z)

## Cattails in the shallows of lakes and ponds, in clumps with open water between; a few boulders along the edge.
func _scatter_shores(lists: Dictionary) -> void:
	var n := FastNoiseLite.new(); n.seed = 31; n.frequency = 0.028
	for l in Reserve.lakes():
		var c := Reserve.lake_center(l)
		var ext := Vector2(l.rx, l.rz) * 1.45
		var step := 1.5 if quality != "low" else 2.1
		var z := -ext.y
		while z < ext.y:
			var x := -ext.x
			while x < ext.x:
				var px: float = c.x + x + rng.randf_range(-0.7, 0.7); var pz: float = c.y + z + rng.randf_range(-0.7, 0.7)
				x += step
				if not in_bounds(px, pz): continue
				var h := height_at(px, pz)
				if h < -0.55 or h > 0.22 or trail_at(px, pz) > 0.2: continue
				if n.get_noise_2d(px, pz) < 0.08 or rng.randf() > 0.6: continue
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.2))
				lists[23].append(Transform3D(b, Vector3(px, h - 0.05, pz)))
			z += step
		# boulders at the waterline
		for k in int((l.rx + l.rz) * 0.12):
			var a := rng.randf() * TAU
			for rr in range(40, 150, 3):
				var q := Vector2(c.x + cos(a) * l.rx * rr * 0.01, c.y + sin(a) * l.rz * rr * 0.01)
				if not in_bounds(q.x, q.y): break
				var h := height_at(q.x, q.y)
				if h < 0.1 or h > 0.9: continue
				if trail_at(q.x, q.y) < 0.2 and not tree_near(q.x, q.y, 3.0):
					var rid: int = [11, 12, 13][rng.randi() % 3]
					var xf := _xf(q.x, q.y, rng.randf_range(0.35, 0.9), 0.2, 0.5, 0.5)
					lists[rid].append(xf); _add_rock(rid, xf, h)
				break

# ---------------------------------------------------------------- solid things (see obstacles.gd)
var obs := Obstacles.new()
var last_hit_kind := "tree"      # what segment_tree_hit() last hit: "tree", "rock" or "wood"
var _aabb_cache := {}
const STEP_UP := Obstacles.STEP_UP
const TRUNK := Obstacles.WALK | Obstacles.SHOT | Obstacles.COVER

## Each tree model's real trunk at scale 1, measured from its bark mesh by tools/measure_trunks.gd:
## [centre x, centre z, radius] around chest height. Several models' trunks are well off their origin.
const TRUNK_FIT := {0: [-0.06, -0.09, 1.08], 1: [-0.08, 0.08, 0.17], 2: [0.21, -0.26, 0.21], 3: [-0.15, -0.02, 0.09],
	4: [0.01, 0.5, 0.08], 6: [0.88, 0.11, 0.31], 7: [-0.41, 0.41, 0.31], 20: [0.02, -0.01, 0.5], 21: [0.02, 0.03, 0.41]}

## The trunk of a placed tree, where the drawn trunk actually is (the model is turned and scaled by xf).
func _add_tree_fit(id: int, xf: Transform3D) -> void:
	var f: Array = TRUNK_FIT.get(id, [0.0, 0.0, 0.3])
	var c := xf * Vector3(f[0], 1.2, f[1])
	var s := xf.basis.get_scale().x
	if id == 0:       # a big fir is two metres through at the foot and a third less from 2.5 m up (a tree stand hangs there)
		var h := height_at(c.x, c.z)
		obs.add_cylinder(c.x, c.z, f[2] * s, h - 2.0, h + 2.5, TRUNK, Obstacles.WOOD, "trunk")
		obs.add_cylinder(c.x, c.z, 0.76 * s, h + 2.5, h + 9.0, Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD, "trunk")
	else: _add_tree(c.x, c.z, f[2] * s)

## A standing tree trunk: blocks walking and bullets up to 9 m, and is partial cover.
func _add_tree(x: float, z: float, r: float) -> void:
	var h := height_at(x, z)
	obs.add_cylinder(x, z, r, h - 2.0, h + 9.0, TRUNK, Obstacles.WOOD, "trunk")

## Bounding box of a foliage scene's meshes, in the scene's own space.
func _scene_aabb(id: int) -> AABB:
	if _aabb_cache.has(id): return _aabb_cache[id]
	var n: Node3D = load("res://assets/foliage/%s.tscn" % mesh_defs[id][0]).instantiate()
	var box := ShapeFit.node_aabb(n)
	n.free()
	_aabb_cache[id] = box
	return box

## Bounding box of all meshes under `n`, in n's own space.
func node_aabb(n: Node) -> AABB: return ShapeFit.node_aabb(n)

## A rock is a set of spheres filling its model's whole volume (ShapeFit.rock_solid_spheres), so nothing can end up
## inside it. Spheres that sit wholly inside the slope are left out.
var rocks_placed := 0
func _add_rock(id: int, xf: Transform3D, ground: float) -> void:
	var s := xf.basis.get_scale().x
	var any := false
	var ny := normal_at(xf.origin.x, xf.origin.z).y          # the slope under the rock
	var rname: String = mesh_defs[id][0]
	for sph in ShapeFit.rock_solid_spheres("res://assets/foliage/%s.tscn" % rname, ShapeFit.SOLID_K[rname]):
		var c: Vector3 = xf * (sph[0] as Vector3); var r: float = sph[1] * s
		# how far the sphere reaches out of the slope, measured square to the ground
		if (c.y - height_at(c.x, c.z)) * ny + r < 0.12: continue
		obs.add_ellipsoid(c, r, r, Obstacles.SOLID, Obstacles.ROCK, "rock"); any = true
	if any: rocks_placed += 1

## A stump: a short wooden cylinder you can step over when it is low enough.
func _add_stump(xf: Transform3D) -> void:
	var s := xf.basis.get_scale().x
	obs.add_cylinder(xf.origin.x, xf.origin.z, 0.4 * s, xf.origin.y - 1.0, xf.origin.y + 0.55 * s, Obstacles.WALK | Obstacles.SHOT, Obstacles.WOOD, "stump")

## A lying log: a capsule along the model's long axis (local X), fitted to its vertices. fit = [x0, x1, cy, cz, r].
func _add_log(xf: Transform3D, fit: Array, tag: String) -> void:
	if fit.is_empty(): return
	var r: float = fit[4] * xf.basis.get_scale().x
	var a: Vector3 = xf * Vector3(fit[0], fit[2], fit[3]); var b: Vector3 = xf * Vector3(fit[1], fit[2], fit[3])
	obs.add_capsule(a, b, r, Obstacles.SOLID, Obstacles.WOOD, tag)

## Bodies that block the hunter: animals (alive or dead) and other hunters. Set by Main: (p, radius) -> [[x, z, r], ...]
var bodies_near: Callable

## Pushes a hunter's body out of animals and other hunters. XZ only.
func push_bodies(p: Vector3, radius: float) -> Vector3:
	if not bodies_near.is_valid(): return p
	for it in 3:
		var moved := false
		for c in bodies_near.call(p, radius + 2.5):
			var dx: float = p.x - c[0]; var dz: float = p.z - c[1]; var rr: float = c[2] + radius
			var d2 := dx * dx + dz * dz
			if d2 >= rr * rr: continue
			if d2 < 1e-8: dx = 1.0; dz = 0.0; d2 = 1.0
			var d := sqrt(d2)
			p.x = c[0] + dx / d * rr; p.z = c[1] + dz / d * rr; moved = true
		if not moved: break
	return p

var compat := false             # running on the OpenGL (compatibility) renderer
var thermal := false            # a thermal optic is in use: flat grey light, black sky, no fog (see Thermal)
var _saved_env := {}

func set_thermal(on: bool) -> void:
	if on == thermal: return
	thermal = on
	if on:
		_saved_env = {"bg": env.background_mode, "bgc": env.background_color, "amb": env.ambient_light_source, "ambc": env.ambient_light_color,
			"fog": env.fog_enabled, "vfog": env.volumetric_fog_enabled, "sun_shadow": sun.shadow_enabled}
		env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.02, 0.02, 0.02)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.55, 0.55, 0.55)
		env.fog_enabled = false; env.volumetric_fog_enabled = false
	else:
		env.background_mode = _saved_env.bg; env.background_color = _saved_env.bgc
		env.ambient_light_source = _saved_env.amb; env.ambient_light_color = _saved_env.ambc
		env.fog_enabled = _saved_env.fog; env.volumetric_fog_enabled = _saved_env.vfog; sun.shadow_enabled = _saved_env.sun_shadow
	update_sun(0.0)
const COMPAT_LOOK := {"brightness": 0.9, "saturation": 1.12, "fog": 0.0002}
var prof := {}                  # accumulated query times (us) for the test's performance report
func collide_trees(pos: Vector3, radius: float, top_feet := -INF) -> Vector3:
	var t0 := Time.get_ticks_usec()
	var p := obs.push(pos, radius, top_feet)
	prof.push = prof.get("push", 0) + Time.get_ticks_usec() - t0
	return p
func tree_near(x: float, z: float, radius: float) -> bool: return obs.near(x, z, radius)
## How hidden b is from a, for animal eyes: 99 behind something solid, else the number of trunks near the line.
func sight_blockers(a: Vector3, b: Vector3) -> int:
	var t0 := Time.get_ticks_usec()
	var n := obs.sight_cover(a, b)
	prof.sight = prof.get("sight", 0) + Time.get_ticks_usec() - t0
	return n
## Does segment a->b hit anything that stops a bullet? Returns t in [0,1] or -1; sets last_hit_kind.
func segment_tree_hit(a: Vector3, b: Vector3) -> float:
	var t := obs.ray(a, b, Obstacles.SHOT)
	if t >= 0.0:
		last_hit_kind = "rock" if obs.hit_mat == Obstacles.ROCK else ("tree" if obs.hit_flags & Obstacles.COVER else "wood")
	return t

## Finds a dry, walkable, open spot near (cx, cz).
## clear: how much room the body needs (nothing solid within that radius).
func find_spawn(cx: float, cz: float, radius: float, want_open := false, clear := 1.2) -> Vector3:
	for i in 400:
		var x := cx + rng.randf_range(-radius, radius); var z := cz + rng.randf_range(-radius, radius)
		if not in_bounds(x, z, 80) or height_at(x, z) < 1.5 or slope_at(x, z) > (0.12 if i < 300 else 0.3) or x < Reserve.coast_x(z) + 25.0: continue
		if want_open and density_at(x, z) > 0.35: continue
		if tree_near(x, z, clear): continue
		return Vector3(x, height_at(x, z), z)
	# nowhere ideal (steep, rocky ground): the nearest dry spot clear of anything solid, searching outward
	for ring in range(1, 40):
		for k in 12:
			var a := k * TAU / 12.0 + ring * 0.37
			var x := cx + cos(a) * ring * 2.0; var z := cz + sin(a) * ring * 2.0
			if in_bounds(x, z, 80) and height_at(x, z) > WATER_LEVEL and not tree_near(x, z, clear): return Vector3(x, height_at(x, z), z)
	return Vector3(cx, height_at(cx, cz), cz)

## Does the ground rise into the line a->b? Checked every 1.5 m near the ends (a hump in front of the
## eye matters most) and every 6 m in between.
func terrain_blocks_sight(a: Vector3, b: Vector3) -> bool:
	var dist := a.distance_to(b)
	if dist < 0.5: return false
	var d := 1.5
	while d < dist - 0.75:
		var q := a.lerp(b, d / dist)
		if height_at(q.x, q.z) > q.y + 0.2: return true
		d += 1.5 if (d < 15.0 or d > dist - 15.0) else 6.0
	return false
