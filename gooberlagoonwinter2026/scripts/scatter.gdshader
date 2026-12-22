shader_type spatial;
// MultiMesh ground scatter (grass tufts, flowers). Vertices with UV.x > 0.5
// take the per-instance tint (INSTANCE_CUSTOM), others keep vertex color.
// UV.y is a 0..1 height factor used for a little gradient and wind sway.
render_mode diffuse_toon, specular_disabled, cull_disabled;

varying vec3 tint;
varying float bloom;
uniform vec3 wind = vec3(1.0, 0.0, 0.5);   // xy = direction (XZ), z = strength (gfx_ticker.gd)
uniform float glow = 0.0;   // night: lilac/pink flowers glow softly (gfx_ticker.gd)

void vertex() {
	vec3 base = COLOR.rgb;
	if (UV.x > 0.5) {
		base = INSTANCE_CUSTOM.rgb;
	}
	tint = base * mix(0.78, 1.12, UV.y);
	bloom = step(0.5, UV.x) * step(0.9, UV.y) * step(base.g + 0.05, base.b);
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec2 wd = normalize(wind.xy + vec2(0.0001));
	float gust = 0.5 + 0.5 * sin(TIME * 1.1 - dot(o.xz, wind.xy) * 0.12);
	float sway = (sin(TIME * 1.8 + o.x * 0.35 + o.z * 0.27) * 0.05 + wind.z * (0.03 + 0.07 * gust)) * UV.y;
	VERTEX.x += sway * wd.x;
	VERTEX.z += sway * wd.y;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = tint;
	EMISSION = tint * bloom * glow * 0.9;
	ROUGHNESS = 1.0;
}
