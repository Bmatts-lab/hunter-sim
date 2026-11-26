extends Node3D
## Renders each tree into a transparent picture and builds a two-LOD scene:
## LOD0 = full mesh (near), LOD1 = three crossed quads textured with the picture (far).
## Must run windowed (needs the GPU):  Godot.exe --path . res://tools/bake_impostors.tscn

const TREES := ["douglas_fir", "pack_00", "pack_01", "pack_02", "pack_03", "pack_06", "pack_07"]
const RES := Vector2i(512, 1024)

func _ready() -> void:
	for t in TREES:
		await _bake(t)
	print("impostors done")
	get_tree().quit()

func _bake(name: String) -> void:
	var src: PackedScene = load("res://assets/foliage/%s.tscn" % name)
	var mi: MeshInstance3D = src.instantiate()
	var aabb: AABB = mi.mesh.get_aabb()
	var vp := SubViewport.new()
	vp.size = RES; vp.transparent_bg = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	add_child(vp)
	var env := Environment.new(); env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.8, 0.82, 0.8); env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new(); we.environment = env; vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.9, 0.5, 0); sun.light_energy = 0.7; vp.add_child(sun)
	vp.add_child(mi)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var w := maxf(aabb.size.x, aabb.size.z); var h := aabb.size.y
	cam.size = maxf(h, w * 2.0)          # ortho size = vertical extent
	cam.position = Vector3(aabb.get_center().x, aabb.position.y + cam.size / 2.0, aabb.get_center().z + 100)
	cam.near = 1; cam.far = 300
	vp.add_child(cam); cam.current = true
	for f in 6: await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	# bleed colour into transparent pixels so mipmaps don't produce dark halos
	img.fix_alpha_edges()
	var path := "res://assets/foliage/%s_impostor.png" % name
	img.save_png(ProjectSettings.globalize_path(path))
	vp.queue_free()

	# build the LOD scene
	var tex := ImageTexture.create_from_image(_with_mips(img))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.45
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.95
	mat.albedo_color = Color(0.62, 0.64, 0.6)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var qw := cam.size * float(RES.x) / RES.y   # world width covered by the picture
	var qh := cam.size
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := k * PI / 3.0
		var dx := Vector3(cos(a), 0, sin(a)) * qw * 0.5
		var cx := Vector3(aabb.get_center().x, 0, aabb.get_center().z)
		var y0 := aabb.position.y
		var p := [cx - dx + Vector3(0, y0, 0), cx + dx + Vector3(0, y0, 0), cx + dx + Vector3(0, y0 + qh, 0), cx - dx + Vector3(0, y0 + qh, 0)]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3(0, 0.7, 0) + Vector3(-sin(a), 0, cos(a)) * 0.3)
			st.set_uv(uv[idx]); st.add_vertex(p[idx])
	var quad := st.commit(); quad.surface_set_material(0, mat)
	ResourceSaver.save(tex, "res://assets/foliage/%s_impostor.res" % name)

	var root := Node3D.new(); root.name = name
	var lod0: MeshInstance3D = src.instantiate(); lod0.name = "LOD0"
	root.add_child(lod0); lod0.owner = root
	var lod1 := MeshInstance3D.new(); lod1.name = "LOD1"; lod1.mesh = quad
	root.add_child(lod1); lod1.owner = root
	var ps := PackedScene.new(); ps.pack(root)
	ResourceSaver.save(ps, "res://assets/foliage/%s_lod.tscn" % name)
	print("baked ", name, " quad ", qw, "x", qh)

func _with_mips(img: Image) -> Image:
	var c := img.duplicate(); c.generate_mipmaps(); return c
