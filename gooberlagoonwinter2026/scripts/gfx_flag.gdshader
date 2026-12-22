shader_type spatial;
// Wind-driven pennant. Mesh: flag cloth along local +X from the pole (x = 0)
// with UV.x = 0..1 along it. The cloth turns to stream downwind and ripples.
render_mode diffuse_toon, specular_disabled, cull_disabled;

uniform vec3 wind = vec3(1.0, 0.0, 0.5);   // xy = direction (XZ), z = strength
uniform vec4 color : source_color = vec4(0.88, 0.27, 0.23, 1.0);
uniform float length_m = 1.6;

void vertex() {
	vec3 wl = (inverse(MODEL_MATRIX) * vec4(wind.x, 0.0, wind.y, 0.0)).xyz;
	vec2 d = normalize(wl.xz + vec2(0.0001));
	float k = UV.x;
	// droop when calm, stream out when windy
	float droop = (1.0 - clamp(wind.z * 1.6, 0.0, 1.0)) * k * k * 0.5 * length_m;
	float wave = sin(k * 7.0 - TIME * (5.0 + 6.0 * wind.z)) * 0.12 * k * length_m * (0.4 + wind.z);
	vec2 fl = vec2(VERTEX.x, VERTEX.z);
	vec2 side = vec2(-d.y, d.x);
	vec2 xz = d * fl.x + side * (fl.y + wave);
	VERTEX = vec3(xz.x, VERTEX.y - droop, xz.y);
}

void fragment() {
	ALBEDO = color.rgb * (FRONT_FACING ? 1.0 : 0.85);
	ROUGHNESS = 0.9;
}
