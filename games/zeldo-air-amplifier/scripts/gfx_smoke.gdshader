shader_type spatial;
// Chimney smoke: a few opaque toon puffs per chimney (one MultiMesh) that rise,
// swell, drift downwind and shrink away. All motion is in the vertex shader.
render_mode diffuse_toon, specular_disabled, shadows_disabled;

uniform vec3 wind = vec3(1.0, 0.0, 0.5);   // xy = direction (XZ), z = strength
uniform vec3 tint : source_color = vec3(0.88, 0.87, 0.86);

varying float age;

void vertex() {
	float id = float(INSTANCE_ID);
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float t = fract(TIME * 0.22 + id * 0.2 + fract(o.x * 0.137 + o.z * 0.071));
	age = t;
	vec3 wl = (inverse(MODEL_MATRIX) * vec4(wind.x, 0.0, wind.y, 0.0)).xyz;
	float s = mix(0.32, 1.05, sqrt(t)) * (1.0 - smoothstep(0.7, 1.0, t));
	vec3 off = vec3(0.0, t * 3.6, 0.0) + wl * (t * t * (1.5 + 4.0 * wind.z));
	off.x += sin(TIME * 1.3 + id * 2.0) * 0.12 * t;
	VERTEX = VERTEX * s + off;
}

void fragment() {
	ALBEDO = tint * mix(1.0, 0.85, age);
	// soft self-light so puffs read as pale smoke even on their shaded side
	EMISSION = ALBEDO * 0.1;
	RIM = 0.6;
	RIM_TINT = 0.3;
	ROUGHNESS = 1.0;
}
