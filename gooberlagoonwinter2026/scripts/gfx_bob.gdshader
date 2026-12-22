shader_type spatial;
// Floating props (buoys): vertex-colour toon that rides the ocean swell
// (ocean.gdshaderinc, fed by ocean.gd) with a little rock of its own.
render_mode diffuse_toon, specular_toon;

#include "res://scripts/ocean.gdshaderinc"

varying vec3 vc;

vec3 bob(vec3 v, vec3 o) {
	float ph = o.x * 0.13 + o.z * 0.17;
	float ax = sin(TIME * 1.3 + ph) * 0.06;
	float az = cos(TIME * 1.1 + ph * 1.7) * 0.05;
	// rock around the waterline, then heave
	v = vec3(v.x, v.y * cos(ax) - v.z * sin(ax), v.y * sin(ax) + v.z * cos(ax));
	v = vec3(v.x * cos(az) - v.y * sin(az), v.x * sin(az) + v.y * cos(az), v.z);
	v.y += sin(TIME * 1.6 + ph) * 0.06;
	return v;
}

void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 n;
	vec3 d = ocean_disp(o.xz, ocean_shore(o.xz), n);
	mat3 to_local = transpose(mat3(MODEL_MATRIX));   // instances are rotation-only
	vec3 v = bob(VERTEX, o);
	// lean with the wave slope, then ride the swell
	v += to_local * (vec3(n.x, 0.0, n.z) * v.y * 1.4 + d);
	VERTEX = v;
	vc = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, step(COLOR.rgb, vec3(0.04045)));
}

void fragment() {
	ALBEDO = vc;
	ROUGHNESS = 0.7;
	RIM = 0.3;
	RIM_TINT = 0.55;
}
