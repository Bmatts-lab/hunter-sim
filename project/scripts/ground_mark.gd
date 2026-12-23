extends RefCounted
class_name GroundMark
## Marks on the ground and on bark for the OpenGL renderer, which does not draw decals (blood, rubs and scrapes were
## simply not there). Plain meshes laid over the surface and drawn a hair nearer to the eye, so it doesn't swallow them.

const SHADER := """
shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float pull = 0.05;
uniform float far = 90.0;
void vertex() {
	vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	v.xyz *= 1.0 - 0.006 - min(pull / max(length(v.xyz), 0.1), 0.08);
	POSITION = PROJECTION_MATRIX * v;
}
void fragment() {
	vec4 c = texture(tex, UV);
	ALBEDO = c.rgb * tint.rgb; ROUGHNESS = 1.0;
	ALPHA = c.a * tint.a * (1.0 - smoothstep(far * 0.75, far, length(VERTEX)));
}
"""
static var _shader: Shader

static func material(tex: Texture2D, pull := 0.05, far := 90.0) -> ShaderMaterial:
	if _shader == null: _shader = Shader.new(); _shader.code = SHADER
	var m := ShaderMaterial.new(); m.shader = _shader
	m.set_shader_parameter("tex", tex); m.set_shader_parameter("pull", pull); m.set_shader_parameter("far", far); return m

## A patch that follows the ground: size.x across, size.y along yaw.
static func patch(world, p: Vector3, size: Vector2, yaw: float, tex: Texture2D) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 6
	var f := Vector3(sin(yaw), 0, cos(yaw)); var r := Vector3(f.z, 0, -f.x)
	for j in n + 1:
		for i in n + 1:
			var u := float(i) / n; var v := float(j) / n; var q := p + r * (u - 0.5) * size.x + f * (v - 0.5) * size.y
			st.set_uv(Vector2(u, v)); st.set_normal(world.normal_at(q.x, q.z)); st.add_vertex(Vector3(q.x, world.height_at(q.x, q.z) + 0.02, q.z) - p)
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			for k in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]: st.add_index(k)
	return _node(st, p, material(tex))

## A strip of torn bark: `tall` high round the side of a trunk of radius r that faces `out`.
static func bark(p: Vector3, out: Vector3, r: float, tall: float, mid: float, tex: Texture2D) -> MeshInstance3D:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 10; var yaw := atan2(out.x, out.z)
	for j in 2:
		for i in n + 1:
			var a := yaw + lerpf(-1.05, 1.05, float(i) / n); var d := Vector3(sin(a), 0, cos(a))
			st.set_uv(Vector2(float(i) / n, j)); st.set_normal(d); st.add_vertex(d * r * 1.03 + Vector3.UP * (mid + tall * (0.5 - j)))
	for i in n: for k in [i, i + 1, i + n + 1, i + 1, i + n + 2, i + n + 1]: st.add_index(k)
	return _node(st, p, material(tex, 0.1))

static func _node(st: SurfaceTool, p: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = m; mi.position = p; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 100.0
	return mi

## Many small stains with the same picture, for blood trails: put() places number i.
class Stains extends MultiMeshInstance3D:
	func setup(tex: Texture2D, most: int) -> void:
		var q := QuadMesh.new(); q.size = Vector2.ONE; q.orientation = PlaneMesh.FACE_Y
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = q; mm.instance_count = most; mm.visible_instance_count = 0
		multimesh = mm; material_override = GroundMark.material(tex); cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		custom_aabb = AABB(Vector3(-1100, -100, -1100), Vector3(2200, 800, 2200))
	func put(i: int, p: Vector3, n: Vector3, yaw: float, size: Vector2) -> void:
		var f := Vector3(sin(yaw), 0, cos(yaw)); f = (f - n * f.dot(n)).normalized()
		multimesh.set_instance_transform(i, Transform3D(Basis(n.cross(f) * size.x, n, f * size.y), p + n * 0.02))
		multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, i + 1)
