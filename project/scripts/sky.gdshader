shader_type sky;
// Dynamic sky: the gradient, horizon glow, sun, moon, stars and two drifting cloud layers all follow
// the real sun position, so dawn, noon, dusk and night each look right from any direction.

uniform vec3 sun_dir = vec3(0.3, 0.6, 0.3);        // toward the sun
uniform vec3 moon_dir = vec3(-0.3, 0.6, -0.3);
uniform float cover = 0.4;                           // cloud cover 0..1
uniform vec2 cloud_off = vec2(0.0);                  // drift (set from wind)
uniform vec3 haze : source_color = vec3(0.62, 0.7, 0.78);
uniform sampler2D cloud_tex : filter_linear_mipmap, repeat_enable;
uniform float energy = 1.0;
uniform float storm_lum = 0.46;
uniform float storm = 0.0;                           // rain or snow falling 0..1: low grey cloud

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1); p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float sh = sun_dir.y;
	float day = smoothstep(-0.12, 0.18, sh);
	float glow = smoothstep(-0.2, 0.02, sh) * (1.0 - smoothstep(0.02, 0.42, sh));     // sunrise / sunset
	float mu = max(dot(dir, sun_dir), 0.0);
	float up = clamp(dir.y, 0.0, 1.0);

	// gradient: deep blue overhead, hazy toward the horizon
	vec3 zen = mix(vec3(0.004, 0.006, 0.016), vec3(0.11, 0.27, 0.62), day);
	vec3 hor = mix(vec3(0.012, 0.016, 0.03), haze * 1.05, day);
	zen = mix(zen, vec3(0.16, 0.2, 0.42), glow * 0.5);
	vec3 warm = mix(vec3(1.0, 0.36, 0.1), vec3(1.0, 0.62, 0.3), smoothstep(-0.05, 0.25, sh));
	float toward = pow(mu, 2.0) * 0.8 + 0.2;
	hor = mix(hor, warm * 0.95, glow * toward * 0.85);
	vec3 col = mix(hor, zen, pow(up, 0.42));
	// forward scattering around the sun
	vec3 sun_col = mix(vec3(1.0, 0.45, 0.2), vec3(1.0, 0.95, 0.86), smoothstep(0.0, 0.3, sh));
	float sun_vis = smoothstep(-0.08, 0.02, sh);
	col += sun_col * (pow(mu, 9.0) * 0.3 + pow(mu, 90.0) * 0.6) * sun_vis * (0.4 + 0.6 * max(day, glow));

	// stars and moon
	float night = 1.0 - smoothstep(-0.16, 0.02, sh);
	if (night > 0.01 && dir.y > -0.05) {
		vec3 g = floor(dir * 190.0);
		float s = hash(g);
		float tw = 0.75 + 0.25 * sin(TIME * (1.5 + s * 3.0) + s * 40.0);
		float star = smoothstep(0.9965, 1.0, s) * tw;
		vec3 f = fract(dir * 190.0) - 0.5;
		star *= smoothstep(0.5, 0.1, length(f));
		col += vec3(0.9, 0.95, 1.0) * star * night * 1.6 * smoothstep(-0.02, 0.12, dir.y);
		float mm = dot(dir, moon_dir);
		float disc = smoothstep(0.99955, 0.9997, mm);
		col += vec3(0.9, 0.93, 1.0) * (disc * 1.4 + pow(max(mm, 0.0), 300.0) * 0.12 + pow(max(mm, 0.0), 30.0) * 0.02) * night;
	}

	// clouds on a flat layer overhead
	if (dir.y > 0.0) {
		vec2 uv = dir.xz / (dir.y + 0.16);
		float n = texture(cloud_tex, uv * 0.045 + cloud_off).r * 0.62 + texture(cloud_tex, uv * 0.13 + cloud_off * 2.3 + 0.37).r * 0.38;
		float thr = 1.0 - cover;
		float c = smoothstep(thr - 0.08, thr + 0.22, n);
		float thick = smoothstep(thr + 0.05, thr + 0.5, n);
		float fade = smoothstep(0.0, 0.14, dir.y);
		vec3 lit = mix(vec3(0.03, 0.035, 0.05), vec3(1.0, 0.99, 0.97), day);
		vec3 shade = mix(vec3(0.012, 0.014, 0.022), vec3(0.5, 0.54, 0.6), day);
		lit = mix(lit, warm * 1.1, glow * (0.35 + 0.65 * toward));
		shade = mix(shade, vec3(0.3, 0.24, 0.3), glow * 0.7);
		vec3 cc = mix(lit, shade, thick * 0.8);
		cc += sun_col * pow(mu, 6.0) * 0.35 * (1.0 - thick) * sun_vis;        // silver lining toward the sun
		cc = mix(cc, hor, 1.0 - smoothstep(0.0, 0.3, dir.y));                 // distant cloud melts into haze
		col = mix(col, cc, c * fade);
	}
	if (storm > 0.0) {
		float lum = mix(0.012, storm_lum, day) * (1.0 - 0.25 * storm);
		float tex = dir.y > 0.0 ? texture(cloud_tex, dir.xz / (dir.y + 0.3) * 0.05 + cloud_off).r : 0.5;
		vec3 grey = vec3(0.96, 1.0, 1.02) * lum * (0.82 + 0.36 * mix(0.5, tex, smoothstep(0.02, 0.3, dir.y)));
		col = mix(col, grey, smoothstep(0.0, 0.5, storm) * 0.9);
	}
	// the sun disc shines through thin cloud only
	float disc_s = smoothstep(0.99985, 0.99995, dot(dir, sun_dir));
	col += sun_col * disc_s * 12.0 * sun_vis * (1.0 - cover * 0.6) * (1.0 - smoothstep(0.0, 0.3, storm));
	// below the horizon: dim ground haze so reflections and ambient light stay natural
	col = mix(col, hor * 0.55, smoothstep(0.0, -0.12, dir.y));
	COLOR = col * energy;
}
