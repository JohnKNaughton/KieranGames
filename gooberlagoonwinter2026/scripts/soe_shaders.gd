extends RefCounted
## Shard of Eternity: native Forward Plus PBR shaders (dynamic twilight-to-dawn sky,
## shimmering moonlight water with shoreline foam, GPU wind-swaying foliage,
## swirling Sunstone portal vortex, Sun-Sight pulse, and glowing sword slash arcs).

static func make_twilight_sky_material() -> ShaderMaterial:
	var s := Shader.new()
	s.code = """
shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.03, 0.05, 0.13);
uniform vec3 mid_sky_color : source_color = vec3(0.11, 0.14, 0.27);
uniform vec3 horizon_color : source_color = vec3(0.24, 0.25, 0.37);
uniform vec3 ground_color : source_color = vec3(0.04, 0.05, 0.08);
uniform vec3 halo_gold : source_color = vec3(1.0, 0.78, 0.34);
uniform vec3 halo_violet : source_color = vec3(0.58, 0.32, 0.94);
uniform float dawn_progress : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise2d(p);
		p *= 2.04;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = dir.y;
	vec3 col;
	if (h >= 0.0) {
		float t1 = smoothstep(0.0, 0.28, h);
		float t2 = smoothstep(0.18, 0.86, h);
		vec3 warm_hor = mix(horizon_color, vec3(0.66, 0.42, 0.28), dawn_progress * 0.78);
		vec3 warm_mid = mix(mid_sky_color, vec3(0.24, 0.21, 0.38), dawn_progress * 0.60);
		col = mix(warm_hor, warm_mid, t1);
		col = mix(col, zenith_color, t2);
	} else {
		col = mix(horizon_color * 0.62, ground_color, smoothstep(0.0, -0.35, h));
	}

	// Volumetric layered twilight clouds + subtle aurora veil + twinkling starfield
	if (h > 0.015) {
		vec2 uv = dir.xz / (h + 0.26) * 1.40 + vec2(TIME * 0.007, TIME * 0.0035);
		float c = fbm(uv);
		float c2 = fbm(uv * 2.1 - vec2(TIME * 0.011, 0.0));
		float cloud_mask = smoothstep(0.40, 0.76, c) * smoothstep(0.015, 0.22, h);
		vec3 cloud_col = mix(vec3(0.17, 0.19, 0.31), vec3(0.44, 0.32, 0.42), c2 * 0.45 + dawn_progress * 0.55);
		col = mix(col, cloud_col, cloud_mask * 0.58);

		// Faint mystical aurora ribbon high in the northern sky
		float aurora_band = exp(-pow((h - 0.42 + sin(dir.x * 4.5 + TIME * 0.25) * 0.06) * 11.0, 2.0));
		float aurora_wave = fbm(vec2(dir.x * 5.0 + TIME * 0.06, dir.z * 3.0));
		col += mix(vec3(0.22, 0.68, 0.85), halo_violet, aurora_wave) * aurora_band * aurora_wave * 0.22;

		vec2 star_cell = floor(dir.xz / (h + 0.44) * 190.0);
		float star_r = hash21(star_cell);
		if (star_r > 0.990) {
			float tw = 0.52 + 0.48 * sin(TIME * 2.8 + star_r * 110.0);
			col += vec3(0.88, 0.92, 1.0) * tw * smoothstep(0.14, 0.52, h) * (1.0 - cloud_mask * 0.82) * 0.85;
		}
	}

	// Shattered Celestial Halo of the Sun Mask hovering above the distant High Castle!
	vec3 halo_dir = normalize(vec3(0.0, 0.34, -0.94));
	float cos_ang = dot(dir, halo_dir);
	float ang = acos(clamp(cos_ang, -1.0, 1.0));
	float glow = exp(-ang * 3.4);
	col += mix(halo_violet, halo_gold, 0.58) * glow * (0.52 + dawn_progress * 0.38);

	float ring_dist = abs(ang - 0.148);
	float ring = exp(-ring_dist * 64.0);
	float outer_ring = exp(-abs(ang - 0.215) * 48.0) * 0.38;
	float theta = atan(dir.y - halo_dir.y, dir.x - halo_dir.x);
	float fracture = smoothstep(-0.15, 0.25, sin(theta * 5.0 + 0.7) * cos(theta * 3.0 - 0.4));
	float pulse = 0.86 + 0.14 * sin(TIME * 1.4 + theta * 2.0);
	col += halo_gold * (ring * fracture + outer_ring) * pulse * (1.22 + dawn_progress * 0.80);

	float core = exp(-ang * 15.0);
	col += mix(halo_gold, vec3(1.0, 0.96, 0.84), 0.52) * core * (0.70 + dawn_progress * 0.60);

	// God-ray shafts radiating from the shattered Mask
	float ray = pow(max(0.0, sin(theta * 8.0 + TIME * 0.05)), 7.0) * exp(-ang * 4.8);
	col += mix(halo_violet, halo_gold, 0.45 + dawn_progress * 0.4) * ray * 0.44;
	COLOR = col;
}
"""
	var m := ShaderMaterial.new()
	m.shader = s
	return m


static func make_water_material(deep := Color(0.04, 0.12, 0.19), shallow := Color(0.11, 0.28, 0.34)) -> ShaderMaterial:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.04, 0.12, 0.19);
uniform vec3 shallow_color : source_color = vec3(0.11, 0.28, 0.34);
uniform vec3 foam_color : source_color = vec3(0.72, 0.86, 0.94);

void vertex() {
	float w1 = sin(VERTEX.x * 1.7 + TIME * 2.0) * 0.032;
	float w2 = cos(VERTEX.z * 2.3 - TIME * 1.7) * 0.028;
	VERTEX.y += w1 + w2;
}

void fragment() {
	vec2 uv = UV * vec2(3.5, 11.0);
	float flow = TIME * 1.9;
	float r1 = sin(uv.x * 8.5 + flow + sin(uv.y * 5.2 + TIME * 1.2));
	float r2 = cos(uv.y * 11.0 - flow * 1.3 + cos(uv.x * 6.4 - TIME * 0.8));
	float r3 = sin((uv.x + uv.y) * 14.0 - flow * 1.6);
	float ripple = (r1 + r2 + r3 * 0.5) * 0.22 + 0.5;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float edge_foam = smoothstep(0.37, 0.49, abs(UV.x - 0.5)) * (0.55 + 0.45 * ripple);
	float glint = smoothstep(0.86, 0.98, ripple) * 0.42;

	vec3 col = mix(deep_color, shallow_color, clamp(ripple * 0.72 + fres * 0.35, 0.0, 1.0));
	col = mix(col, vec3(0.54, 0.70, 0.92), fres * 0.38);
	col = mix(col, foam_color, clamp(edge_foam * 0.72 + glint, 0.0, 1.0));
	ALBEDO = col;
	ROUGHNESS = 0.09;
	METALLIC = 0.20;
	SPECULAR = 0.85;
	EMISSION = vec3(0.18, 0.34, 0.46) * glint * 0.9;
	ALPHA = 0.86;
}
"""
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("deep_color", deep)
	m.set_shader_parameter("shallow_color", shallow)
	return m


static func make_foliage_material(tint := Color(0.16, 0.34, 0.22), sway_amp := 0.12) -> ShaderMaterial:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.16, 0.34, 0.22);
uniform vec3 tip_color : source_color = vec3(0.28, 0.48, 0.30);
uniform float sway_amount = 0.12;

varying float v_height;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h_factor = clamp((VERTEX.y + 0.6) * 0.5, 0.0, 1.5);
	v_height = h_factor;
	float wind = sin(TIME * 1.85 + world_pos.x * 0.35 + world_pos.z * 0.28)
		+ 0.45 * cos(TIME * 3.1 + world_pos.z * 0.62);
	VERTEX.x += wind * sway_amount * h_factor;
	VERTEX.z += wind * sway_amount * 0.65 * h_factor;
}

void fragment() {
	vec3 c = mix(base_color, tip_color, clamp(v_height * 0.65, 0.0, 1.0));
	float leaf_grain = fract(sin(dot(floor(UV * 28.0), vec2(12.9898, 78.233))) * 43758.5453);
	ALBEDO = c * (0.86 + leaf_grain * 0.26);
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
}
"""
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("base_color", tint)
	m.set_shader_parameter("tip_color", tint.lightened(0.22))
	m.set_shader_parameter("sway_amount", sway_amp)
	return m


static func make_portal_material() -> ShaderMaterial:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode blend_mix, cull_disabled, unshaded;

uniform vec3 color_outer : source_color = vec3(0.36, 0.18, 0.82);
uniform vec3 color_inner : source_color = vec3(0.98, 0.82, 0.38);
uniform vec3 color_core : source_color = vec3(0.96, 0.99, 1.0);
uniform float intensity : hint_range(0.0, 2.5) = 1.45;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float swirl = sin(ang * 5.0 - r * 12.0 + TIME * 3.5) * 0.5 + 0.5;
	float rings = sin(r * 20.0 - TIME * 4.4) * 0.5 + 0.5;
	float mask = smoothstep(1.0, 0.58, r);
	vec3 col = mix(color_outer, color_inner, clamp(swirl * 0.72 + (1.0 - r) * 0.58, 0.0, 1.0));
	col = mix(col, color_core, smoothstep(0.40, 0.0, r) + rings * 0.22 * (1.0 - r));
	float spark = pow(max(0.0, sin(ang * 13.0 + TIME * 2.4) * cos(r * 24.0 - TIME * 3.4)), 5.0);
	col += color_core * spark * 0.95;
	ALBEDO = col * intensity;
	ALPHA = mask * (0.76 + 0.24 * swirl);
}
"""
	var m := ShaderMaterial.new()
	m.shader = s
	return m


static func make_sun_sight_material() -> ShaderMaterial:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never;

uniform vec3 wave_color : source_color = vec3(0.98, 0.82, 0.36);
uniform vec3 edge_color : source_color = vec3(0.42, 0.90, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.75;

void fragment() {
	float fres = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	float bands = sin(UV.y * 36.0 - TIME * 8.0) * 0.5 + 0.5;
	vec3 col = mix(wave_color, edge_color, fres);
	ALBEDO = col * (1.15 + bands * 0.50);
	ALPHA = clamp((fres * 0.86 + 0.14) * opacity, 0.0, 1.0);
}
"""
	var m := ShaderMaterial.new()
	m.shader = s
	return m


static func make_slash_arc_material(col_inner := Color(1.0, 0.94, 0.72), col_outer := Color(0.55, 0.88, 1.0)) -> ShaderMaterial:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never;

uniform vec3 inner_col : source_color = vec3(1.0, 0.94, 0.72);
uniform vec3 outer_col : source_color = vec3(0.55, 0.88, 1.0);
uniform float alpha_mult : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float band = smoothstep(0.42, 0.76, r) * smoothstep(1.0, 0.78, r);
	float crescent = smoothstep(-0.35, 0.65, sin(ang + 1.1));
	vec3 c = mix(outer_col, inner_col, smoothstep(0.65, 0.92, r));
	ALBEDO = c * 2.4;
	ALPHA = clamp(band * crescent * alpha_mult, 0.0, 1.0);
}
"""
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("inner_col", col_inner)
	m.set_shader_parameter("outer_col", col_outer)
	return m


static func make_fire_material(col_core := Color(1.0, 0.96, 0.72), col_mid := Color(1.0, 0.46, 0.08), col_tip := Color(0.86, 0.14, 0.03), phase_off := 0.0) -> ShaderMaterial:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode blend_add, cull_disabled, unshaded, depth_draw_never;

uniform vec3 col_core : source_color = vec3(1.0, 0.96, 0.72);
uniform vec3 col_mid : source_color = vec3(1.0, 0.46, 0.08);
uniform vec3 col_tip : source_color = vec3(0.86, 0.14, 0.03);
uniform float phase_off = 0.0;

float fnoise(vec2 p) {
	float a = sin(p.x * 3.1 + p.y * 2.4) * 0.5 + 0.5;
	float b = cos(p.x * 6.7 - p.y * 5.2 + 1.4) * 0.5 + 0.5;
	float c = sin(p.x * 13.0 + p.y * 9.3 - 0.8) * 0.5 + 0.5;
	return a * 0.50 + b * 0.32 + c * 0.18;
}

void vertex() {
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	float t = TIME * 4.8 + phase_off;
	float sway = sin(t + h * 5.5) * 0.14 + cos(t * 1.65 - h * 8.2) * 0.07;
	VERTEX.x += sway * h * h;
	VERTEX.z += cos(t * 1.2 + h * 4.8) * 0.09 * h * h;
}

void fragment() {
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	float t = TIME * 3.6 + phase_off;
	vec2 nuv = vec2(UV.x * 3.2, UV.y * 2.8 + t);
	float turb = fnoise(nuv) * 0.65 + fnoise(nuv * 2.1 + vec2(2.3, t * 0.7)) * 0.35;
	float cx = abs(UV.x - 0.5) * 2.0;
	// Taper flame smoothly into organic flickering licks toward the tip
	float width = mix(0.92, 0.06, pow(h, 0.82)) + (turb - 0.5) * (0.34 + h * 0.42);
	float shape = smoothstep(width, width - 0.36, cx);
	float base_fade = smoothstep(0.0, 0.14, h);
	float tip_fade = smoothstep(1.0, 0.52, h + (0.5 - turb) * 0.38);
	float mask = clamp(shape * base_fade * tip_fade, 0.0, 1.0);

	float core = smoothstep(0.55, 0.05, cx) * smoothstep(0.58, 0.06, h) * (0.72 + turb * 0.45);
	vec3 col = mix(col_mid, col_tip, clamp(h * 1.15 - turb * 0.25, 0.0, 1.0));
	col = mix(col, col_core, clamp(core, 0.0, 1.0));
	ALBEDO = col * (1.8 + core * 1.5);
	ALPHA = clamp(mask * 1.18, 0.0, 1.0);
}
"""
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("col_core", col_core)
	m.set_shader_parameter("col_mid", col_mid)
	m.set_shader_parameter("col_tip", col_tip)
	m.set_shader_parameter("phase_off", phase_off)
	return m
