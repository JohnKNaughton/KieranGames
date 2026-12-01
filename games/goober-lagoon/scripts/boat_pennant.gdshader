shader_type spatial;
// Old Rudder's masthead pennant: a black swallow-tailed streamer with a gold
// edge and a tiny gold rook. Same streaming/rippling as gfx_flag.gdshader
// (mesh from Toon.wind_flag: cloth along +X, UV.x 0..1, verts y 0..-h(u)).
// boat.gd feeds `wind` every frame.
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform vec3 wind = vec3(1.0, 0.0, 0.5);   // xy = direction (XZ), z = strength
uniform float length_m = 1.3;
uniform vec4 field : source_color = vec4(0.07, 0.07, 0.13, 1.0);
uniform vec4 gold : source_color = vec4(0.91, 0.71, 0.29, 1.0);

varying float v_across;

void vertex() {
	float hh = length_m * 0.45 * (1.0 - UV.x * 0.55);
	v_across = clamp(-VERTEX.y / hh, 0.0, 1.0);
	vec3 wl = (inverse(MODEL_MATRIX) * vec4(wind.x, 0.0, wind.y, 0.0)).xyz;
	vec2 d = normalize(wl.xz + vec2(0.0001));
	float k = UV.x;
	float droop = (1.0 - clamp(wind.z * 1.6, 0.0, 1.0)) * k * k * 0.5 * length_m;
	float wave = sin(k * 7.0 - TIME * (5.0 + 6.0 * wind.z)) * 0.12 * k * length_m * (0.4 + wind.z);
	vec2 fl = vec2(VERTEX.x, VERTEX.z);
	vec2 side = vec2(-d.y, d.x);
	vec2 xz = d * fl.x + side * (fl.y + wave);
	VERTEX = vec3(xz.x, VERTEX.y - droop, xz.y);
}

void fragment() {
	float u = UV.x;
	float v = v_across;
	// swallow tail
	if (u > 0.78 && abs(v - 0.5) < (u - 0.78) * 1.9) discard;
	vec3 col = field.rgb;
	float edge = min(min(v, 1.0 - v) * 0.45 * (1.0 - u * 0.55), u * 1.0) * length_m;
	if (edge < 0.05) col = gold.rgb;
	// tiny rook near the hoist: body, head, beak, a raised wing
	vec2 q = vec2(u * length_m, v * length_m * 0.45 * (1.0 - u * 0.55));
	vec2 c = vec2(0.36, 0.26);
	vec2 r = q - c;
	float b = length(r / vec2(0.085, 0.05)) - 1.0;
	float h = length(r - vec2(-0.085, -0.035)) / 0.035 - 1.0;
	float w = length((r - vec2(0.02, -0.05)) / vec2(0.06, 0.03)) - 1.0;
	vec2 bk = r - vec2(-0.125, -0.03);
	float beak = (bk.x > -0.03 && bk.x < 0.0 && abs(bk.y) < (bk.x + 0.03) * 0.35) ? -1.0 : 1.0;
	if (min(min(b, h), min(w, beak)) < 0.0) col = gold.rgb;
	ALBEDO = col * (FRONT_FACING ? 1.0 : 0.85);
	ROUGHNESS = 0.9;
}
