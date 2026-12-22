shader_type spatial;
// Toon waterfall ribbon (UV.y 0..1 down the fall) + foam puffs (UV.y = 2).
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec3 water_a : source_color = vec3(0.55, 0.85, 0.98);
uniform vec3 water_b : source_color = vec3(0.30, 0.62, 0.92);
uniform vec3 foam : source_color = vec3(0.97, 0.99, 1.0);

varying float is_foam;

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	is_foam = step(1.5, UV.y);
	if (UV.y > 2.5) {
		// mist puff: rise, swell and shrink away on a loop
		float t = fract(TIME * 0.35 + UV.x);
		vec3 c = VERTEX - NORMAL * UV2.x;
		float sc = sin(t * 3.14159) * (0.7 + t);
		VERTEX = c + NORMAL * UV2.x * sc + vec3(0.0, t * 3.0, 0.0);
	} else if (is_foam > 0.5) {
		float ph = UV.x * 6.2831;
		VERTEX += NORMAL * (0.18 * sin(TIME * 5.0 + ph) + 0.1);
	}
}

void fragment() {
	if (is_foam > 0.5) {
		ALBEDO = foam * (0.9 + 0.1 * step(0.5, NORMAL.y));
	} else {
		vec2 uv = UV;
		// vertical streaks racing down, accelerating with the drop
		float speed = TIME * 1.4;
		float n = vnoise(vec2(uv.x * 11.0, uv.y * 2.2 - speed * 2.2));
		float n2 = vnoise(vec2(uv.x * 24.0 + 3.0, uv.y * 3.5 - speed * 3.4));
		vec3 c = mix(water_b, water_a, step(0.45, n));
		c = mix(c, foam, step(0.72, n2));
		// white lip at the top, churning white at the bottom, ragged edges
		c = mix(c, foam, step(uv.y, 0.12 + 0.05 * n));
		c = mix(c, foam, step(0.86 - 0.08 * n2, uv.y));
		c = mix(c, foam, step(abs(uv.x - 0.5), 0.5) * step(0.44 - n * 0.04, abs(uv.x - 0.5)));
		ALBEDO = c;
	}
}
