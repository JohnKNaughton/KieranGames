shader_type spatial;
// Baked landmark rock (land_isles.gd): vertex colour base, painterly strata on
// steep faces, lighter sun-caught ledge tops, a mossy drip under grass caps.
// COLOR.a: 1 = rock, 0 = cap (grass/snow/sand: kept flat with soft patches).
render_mode diffuse_toon, specular_toon;

uniform float glow = 0.0;   // night (gfx_ticker.gd); COLOR.a ~0.3 parts glow

varying vec3 wpos;
varying vec3 wnrm;
varying vec4 vcol;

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
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vcol = COLOR;
}

void fragment() {
	// vertex colours are authored in sRGB
	vec3 c = mix(pow((vcol.rgb + 0.055) / 1.055, vec3(2.4)), vcol.rgb / 12.92, step(vcol.rgb, vec3(0.04045)));
	float up = wnrm.y;
	if (vcol.a > 0.5) {
		// rock: wavy horizontal strata + crack lines, lit tops
		float n = vnoise(vec2(wpos.x + wpos.z, wpos.y) * 0.22);
		float s = fract(wpos.y * 0.38 + n * 0.55 + vnoise(wpos.xz * 0.07) * 0.5);
		vec3 side = mix(c, c * 0.86, step(0.55, s));
		side = mix(side, c * 0.68, step(0.95, s));
		// vertical weathering streaks
		float streak = step(0.8, vnoise(vec2((wpos.x - wpos.z) * 0.9, wpos.y * 0.05)));
		side = mix(side, side * 0.9, streak);
		// wet dark band at the waterline
		side = mix(side * vec3(0.72, 0.76, 0.8), side, smoothstep(0.4, 1.4, wpos.y + n * 0.6));
		c = mix(side, c * 1.1, smoothstep(0.55, 0.8, up));
	} else if (vcol.a > 0.15) {
		// night-glow parts (toadstool caps and spots)
		EMISSION = c * glow * 1.4;
	} else {
		// caps: two-tone patches; greens tamed like the terrain shader's grass
		float greenish = step(c.r + 0.02, c.g) * step(c.b + 0.02, c.g);
		c = mix(c, mix(vec3(dot(c, vec3(0.3, 0.55, 0.15))), c, 0.82) * 0.9, greenish);
		float pa = step(0.58, vnoise(wpos.xz * 0.12));
		c = mix(c, c * vec3(1.08, 1.07, 0.92), pa);
	}
	ALBEDO = c;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	RIM = 0.25;
	RIM_TINT = 0.6;
}
