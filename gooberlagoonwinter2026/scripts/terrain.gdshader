shader_type spatial;
// Toon terrain: world-space color patches so big ground pieces aren't flat.
// kind 0 = grass (two-tone patches, sandy fringe at its foot, dirt on steep sides)
// kind 1 = sand (speckles, darker wet band at the waterline)
// kind 2 = rock/cliff (horizontal strata, lighter tops)
render_mode diffuse_toon, specular_toon;

uniform vec4 base_color : source_color = vec4(0.33, 0.66, 0.24, 1.0);
uniform int kind = 0;
uniform vec4 sand_color : source_color = vec4(0.95, 0.86, 0.61, 1.0);
instance uniform float y0 = -1000.0;

varying vec3 wpos;
varying vec3 wnrm;

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash2(i).x;
	float b = hash2(i + vec2(1.0, 0.0)).x;
	float c = hash2(i + vec2(0.0, 1.0)).x;
	float d = hash2(i + vec2(1.0, 1.0)).x;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	return vnoise(p) * 0.6 + vnoise(p * 2.07 + 11.0) * 0.28 + vnoise(p * 4.3 + 5.0) * 0.12;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 c = base_color.rgb;
	vec2 p = wpos.xz;
	float up = wnrm.y;
	if (kind == 0) {
		// tame the green: a touch less saturated and bright than the raw color
		c = mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.82) * 0.9;
		float n = fbm(p * 0.05);
		float pa = step(0.56, n);
		float patch2 = step(0.62, fbm(p * 0.11 + 30.0));
		vec3 light = c * vec3(1.10, 1.08, 0.86) + vec3(0.03, 0.03, 0.0);
		vec3 dark = c * vec3(0.86, 0.90, 0.95);
		vec3 g = mix(c, light, pa);
		g = mix(g, dark, patch2 * (1.0 - pa));
		// small clover speckles
		vec2 cell = floor(p * 1.3);
		vec2 h = hash2(cell);
		vec2 fp = fract(p * 1.3) - h * 0.6 - 0.2;
		g = mix(g, light * 1.04, step(length(fp), 0.09) * step(0.8, h.x));
		// steep faces show earthy soil
		vec3 dirt = vec3(0.56, 0.42, 0.29);
		g = mix(dirt, g, smoothstep(0.45, 0.62, up));
		// sandy, ragged fringe where the grass meets the beach
		float fringe = step(wpos.y - y0, 0.12 + vnoise(p * 0.8) * 0.4);
		g = mix(g, mix(sand_color.rgb, c, 0.25), fringe);
		c = g;
	} else if (kind == 1) {
		vec2 cell = floor(p * 2.2);
		vec2 h = hash2(cell);
		vec2 fp = fract(p * 2.2) - 0.5;
		float speck = step(length(fp), 0.12) * step(0.86, h.x);
		c = mix(c, c * 0.84, speck);
		c = mix(c, c * 1.05, step(0.6, fbm(p * 0.07)));
		float wet = 1.0 - smoothstep(0.05, 0.45 + vnoise(p * 0.5) * 0.15, wpos.y);
		c = mix(c, c * vec3(0.82, 0.80, 0.82), step(0.5, wet));
	} else {
		float n = vnoise(vec2(p.x + p.y, wpos.y) * 0.25);
		float s = fract(wpos.y * 0.42 + n * 0.5 + vnoise(p * 0.08) * 0.6);
		float band = step(0.5, s);
		float crack = step(0.94, s);
		vec3 side = mix(c, c * 0.88, band);
		side = mix(side, c * 0.7, crack);
		vec3 top = c * 1.07;
		c = mix(side, top, smoothstep(0.6, 0.75, up));
	}
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	RIM = 0.2;
	RIM_TINT = 0.6;
}
