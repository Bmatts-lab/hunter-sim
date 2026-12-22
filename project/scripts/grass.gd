extends MultiMeshInstance3D
class_name GrassField
## Dense grass that follows the camera. The grid is snapped to the clump spacing so blades
## stay put in the world; the shader places each clump on the terrain and hides it in forest/water.

@export var radius := 48.0
@export var spacing := 0.36
var target: Node3D

func setup(world_size: float, height_tex: Texture2D, grass_tex: Texture2D, quality: String) -> void:
	match quality:
		"low": radius = 30.0; spacing = 0.5
		"high": radius = 60.0; spacing = 0.3
	var n := int(ceil(radius * 2.0 / spacing))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _clump_mesh()
	mm.instance_count = n * n
	var i := 0
	for z in n:
		for x in n:
			mm.set_instance_transform(i, Transform3D(Basis(), Vector3((x - n / 2.0) * spacing, 0, (z - n / 2.0) * spacing)))
			i += 1
	multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/grass.gdshader")
	mat.set_shader_parameter("heightmap", height_tex)
	mat.set_shader_parameter("grass_map", grass_tex)
	var gc: Dictionary = Reserve.cfg.grass
	mat.set_shader_parameter("base_color", gc.base); mat.set_shader_parameter("tip_color", gc.tip)
	mat.set_shader_parameter("dry_color", gc.dry); mat.set_shader_parameter("dry_amount", gc.dry_amount)
	mat.set_shader_parameter("world_size", world_size)
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("blade_tex", _blade_texture())
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# huge custom AABB: the shader moves vertices, so frustum culling must not hide the field
	custom_aabb = AABB(Vector3(-radius, -500, -radius), Vector3(radius * 2, 1000, radius * 2))

func set_wind(dir: Vector2, strength: float) -> void:
	(material_override as ShaderMaterial).set_shader_parameter("wind_dir", dir.normalized())
	(material_override as ShaderMaterial).set_shader_parameter("wind_strength", strength)

## A carcass lies in a bed of flattened grass (the nearest one; null for none).
## Floors where nothing grows: [x, z, radius] each, up to eight.
func clear_at(spots: PackedVector4Array) -> void:
	var n := spots.size(); spots.resize(8)
	(material_override as ShaderMaterial).set_shader_parameter("bare", spots); (material_override as ShaderMaterial).set_shader_parameter("bare_n", n)

var posing := false              # the photographer has pressed it down in front of the lens: leave it so for a moment
func press(at, r := 1.2, photo := false) -> void:
	if posing and not photo: return
	(material_override as ShaderMaterial).set_shader_parameter("pressed", Vector4(at.x, at.z, r, 1.0) if at != null else Vector4.ZERO)

var prof_us := 0
func _process(_dt: float) -> void:
	var _t0 := Time.get_ticks_usec()
	_process_inner(_dt)
	prof_us += Time.get_ticks_usec() - _t0

func _process_inner(_dt: float) -> void:
	if target:
		var p := target.global_position
		global_position = Vector3(snappedf(p.x, spacing), 0, snappedf(p.z, spacing))

# Three crossed vertical cards; the blades themselves are painted into an alpha texture,
# so a clump costs 6 triangles instead of ~100.
func _clump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.32; var h := 0.55
	for k in 3:
		var a := k * PI / 3.0
		var side := Vector3(cos(a), 0, sin(a)) * w
		var nrm := Vector3(-side.z, 0.0, side.x).normalized()
		var v := [-side, side, side + Vector3(0, h, 0), -side + Vector3(0, h, 0)]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(nrm); st.set_uv(uv[idx]); st.add_vertex(v[idx])
	return st.commit()

# Alpha texture of ~45 tapered, leaning blades; red channel = per-blade brightness.
func _blade_texture() -> ImageTexture:
	var S := 256
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	for b in 46:
		var x0 := rng.randf_range(12.0, S - 12.0)
		var top := rng.randf_range(0.35, 1.0) * (S - 4)
		var lean := rng.randf_range(-34.0, 34.0)
		var w0 := rng.randf_range(2.2, 4.6)
		var shade := rng.randf_range(0.7, 1.0)
		for yy in int(top):
			var t := float(yy) / top
			var cx := x0 + lean * t * t
			var half := w0 * (1.0 - t * 0.92) * 0.5 + 0.35
			for xx in range(int(cx - half - 1), int(cx + half + 2)):
				if xx < 0 or xx >= S: continue
				var cov := clampf(half + 0.5 - absf(xx + 0.5 - cx), 0.0, 1.0)
				if cov <= 0.0: continue
				var py := S - 1 - yy
				var old := img.get_pixel(xx, py)
				img.set_pixel(xx, py, Color(maxf(old.r, shade * (0.8 + 0.2 * t)), old.g, 0, maxf(old.a, cov)))
		# every fifth blade ends in a small flower head (green channel), shown only on flowering clumps
		if b % 5 == 0 and top > S * 0.6:
			var fx := x0 + lean; var fy := S - 1 - int(top)
			for yy in range(-6, 7):
				for xx in range(-6, 7):
					var qx := int(fx) + xx; var qy := fy + yy
					if qx < 0 or qx >= S or qy < 0 or qy >= S: continue
					var dd := sqrt(float(xx * xx + yy * yy))
					if dd < 5.5:
						var o2 := img.get_pixel(qx, qy)
						img.set_pixel(qx, qy, Color(o2.r, maxf(o2.g, clampf(5.5 - dd, 0.0, 1.0)), 0, o2.a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
