extends RefCounted
class_name Thermal
## Thermal optics (v0.10): while the hunter looks through a thermal scope or monocular, the world is shown as a
## "white-hot" heat picture. Works on both renderers (no depth or post-process passes):
##  - the world is lit flat and grey with a black sky, no fog and no sun (World.set_thermal),
##  - every animal (and other hunter) gets an overlay material that renders it far brighter than anything else,
##    cooling to grey over half an hour of game time once dead,
##  - a screen shader (on the HUD, under the scope ring) turns the picture to grainy grey and lifts the hot shapes to white.

const SCREEN_SHADER := """
shader_type canvas_item;
uniform sampler2D screen: hint_screen_texture, filter_linear_mipmap;
uniform float t = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec3 c = textureLod(screen, SCREEN_UV, 0.8).rgb;
	float l = dot(c, vec3(0.3, 0.55, 0.15));
	float hot = smoothstep(0.86, 0.98, min(min(c.r, c.g), c.b));
	float g = 0.07 + 0.36 * pow(clamp(l * 1.5, 0.0, 1.0), 0.85);
	g = mix(g, 0.97, hot);
	g += (hash(floor(SCREEN_UV * vec2(640.0, 360.0)) + t) - 0.5) * 0.045;
	COLOR = vec4(vec3(g), 1.0);
}
"""

const HOT_SHADER := """
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;
uniform float heat = 1.0;
// drawn a few millimetres proud of the body so it never z-fights with it (the OpenGL renderer speckles otherwise)
void vertex() { VERTEX += NORMAL * 0.004 / max(length(MODEL_MATRIX[0].xyz), 1e-4); }
void fragment() { ALBEDO = vec3(mix(0.6, 9.0, heat)); }
"""

static var _hot: ShaderMaterial
static var _hot_shader: Shader

## The overlay for a body at this heat (1 = alive, cooling toward 0 after death).
static func hot_material(heat := 1.0) -> ShaderMaterial:
	if _hot_shader == null:
		_hot_shader = Shader.new(); _hot_shader.code = HOT_SHADER
	if heat >= 0.999:
		if _hot == null:
			_hot = ShaderMaterial.new(); _hot.shader = _hot_shader
		return _hot
	var m := ShaderMaterial.new(); m.shader = _hot_shader; m.set_shader_parameter("heat", heat)
	return m

static func screen_material() -> ShaderMaterial:
	var sh := Shader.new(); sh.code = SCREEN_SHADER
	var m := ShaderMaterial.new(); m.shader = sh
	return m

## Puts (or takes off) the heat overlay on every mesh under `root`.
static func mark(root: Node, mat: Material) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = mat
