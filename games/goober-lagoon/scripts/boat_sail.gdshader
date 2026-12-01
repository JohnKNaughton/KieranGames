shader_type spatial;
// Old Rudder's sail: a subdivided canvas hanging from the yard (UV.x 0..1 across,
// UV.y 0 at the yard .. 1 at the foot; local +Z = the belly side). boat.gd
// feeds the wind state: belly (full and drawing), luff (head to wind: slack and
// flogging), side (crosswind: the draft slides to windward) and furl (sail down).
// Toon-lit, double sided; the "ink outline" is painted on as an edge band.
render_mode diffuse_toon, specular_toon, cull_disabled;

uniform float belly = 0.6;
uniform float luff = 0.0;
uniform float side = 0.0;
uniform float strength = 0.5;
uniform float furl = 0.0;
uniform float width = 4.0;
uniform float height = 3.9;
uniform vec4 canvas : source_color = vec4(0.965, 0.93, 0.84, 1.0);
uniform vec4 trim : source_color = vec4(0.77, 0.27, 0.23, 1.0);
uniform vec4 gold : source_color = vec4(0.93, 0.71, 0.29, 1.0);
uniform vec4 sea : source_color = vec4(0.17, 0.50, 0.55, 1.0);
uniform vec4 ink : source_color = vec4(0.10, 0.07, 0.13, 1.0);

float disp(vec2 uv, float t) {
	float u = uv.x;
	float v = uv.y;
	// draft slides toward the windward edge on a reach
	float uu = clamp(u + side * 0.16 * sin(3.14159 * u), 0.0, 1.0);
	// pinned along the yard, free-ish at the foot (sheeted at the corners)
	float shape = sin(3.14159 * uu) * sin(3.14159 * min(v * 0.78, 1.0));
	float gust = 0.86 + 0.1 * sin(t * 1.3 + v * 1.7) + 0.04 * sin(t * 3.1);
	float d = shape * belly * 1.45 * gust;
	// ripples run aft along the free edges, stronger in a breeze
	float edge = smoothstep(0.55, 1.0, abs(u - 0.5) * 2.0) * 0.7 + smoothstep(0.55, 1.0, v) * 0.6;
	d += sin(t * (6.0 + 7.0 * strength) - u * 9.0 - v * 4.0) * (0.03 + 0.05 * strength) * edge * (0.3 + v * 0.7);
	// head to wind: the canvas goes slack and flogs in big travelling folds
	float flog = sin(t * 8.0 - u * 6.5 + v * 2.5) * 0.6 + sin(t * 12.5 - u * 11.0 - v * 6.0) * 0.4;
	float slack = -0.12 * shape + flog * (0.12 + 0.2 * v) * (0.3 + 0.7 * shape + 0.3 * v) * (0.6 + strength);
	d = mix(d, slack, luff);
	// furled: bunched folds
	d = mix(d, sin(u * 38.0) * 0.07 + 0.08, furl);
	return d;
}

void vertex() {
	vec2 uv = UV;
	float t = TIME;
	float d = disp(uv, t);
	float e = 0.02;
	float a = (disp(uv + vec2(e, 0.0), t) - d) / (e * width);
	float b = (disp(uv + vec2(0.0, e), t) - d) / (e * height * max(1.0 - furl * 0.8, 0.2));
	VERTEX.z += d;
	NORMAL = normalize(vec3(-a, b, 1.0));
}

float ring(float r, float r0, float w) {
	return 1.0 - smoothstep(w * 0.5, w * 0.5 + 0.006, abs(r - r0));
}

float sdcap(vec2 p, vec2 a, vec2 b, float ra, float rb) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h) - mix(ra, rb, h);
}

float sdell(vec2 p, vec2 r) {
	return (length(p / r) - 1.0) * min(r.x, r.y);
}

// Rook: Wren's brother's namesake. p in sail-height units, y down, facing left.
vec3 rook(vec2 p, vec3 col) {
	float body = sdell(p - vec2(0.0, 0.03), vec2(0.078, 0.135));
	body = min(body, sdcap(p, vec2(0.0, -0.06), vec2(-0.015, -0.15), 0.055, 0.056));
	body = min(body, length(p - vec2(-0.025, -0.175)) - 0.07);
	float cov = 1.0;     // wing coverts (blue sheen)
	for (int i = 0; i < 2; i++) {
		float s = i == 0 ? -1.0 : 1.0;
		vec2 a = vec2(s * 0.05, -0.05);
		float arm = sdcap(p, a, vec2(s * 0.2, -0.205), 0.05, 0.034);
		float fill = sdcap(p, a + vec2(s * 0.02, 0.03), vec2(s * 0.235, -0.1), 0.075, 0.07);
		body = min(body, min(arm, fill));
		cov = min(cov, arm + 0.02);
		body = min(body, sdcap(p, vec2(s * 0.19, -0.195), vec2(s * 0.335, -0.255), 0.04, 0.016));
		body = min(body, sdcap(p, vec2(s * 0.18, -0.15), vec2(s * 0.355, -0.155), 0.04, 0.016));
		body = min(body, sdcap(p, vec2(s * 0.16, -0.10), vec2(s * 0.335, -0.055), 0.04, 0.016));
		body = min(body, sdcap(p, vec2(s * 0.13, -0.06), vec2(s * 0.29, 0.035), 0.04, 0.016));
		body = min(body, sdcap(p, vec2(s * 0.09, -0.03), vec2(s * 0.215, 0.10), 0.036, 0.016));
	}
	body = min(body, sdcap(p, vec2(0.0, 0.12), vec2(-0.065, 0.29), 0.035, 0.022));
	body = min(body, sdcap(p, vec2(0.0, 0.12), vec2(0.0, 0.315), 0.035, 0.024));
	body = min(body, sdcap(p, vec2(0.0, 0.12), vec2(0.065, 0.29), 0.035, 0.022));
	float legs = min(sdcap(p, vec2(-0.03, 0.12), vec2(-0.05, 0.215), 0.013, 0.01), sdcap(p, vec2(0.03, 0.12), vec2(0.05, 0.215), 0.013, 0.01));
	legs = min(legs, min(sdcap(p, vec2(-0.05, 0.215), vec2(-0.085, 0.235), 0.01, 0.006), sdcap(p, vec2(0.05, 0.215), vec2(0.085, 0.235), 0.01, 0.006)));
	if (legs < 0.008) col = ink.rgb;
	if (legs < 0.0) col = gold.rgb;
	if (body < 0.022) col = ink.rgb;
	if (body < 0.015) col = gold.rgb;
	if (body < 0.0) {
		col = mix(vec3(0.09, 0.11, 0.22), vec3(0.03, 0.03, 0.06), smoothstep(-0.25, 0.12, p.y));
		if (cov < 0.0) col = vec3(0.13, 0.18, 0.34);
	}
	float beak = sdcap(p, vec2(-0.07, -0.172), vec2(-0.19, -0.15), 0.034, 0.005);
	if (beak < 0.007) col = ink.rgb;
	if (beak < 0.0) col = gold.rgb;
	float eye = length(p - vec2(-0.045, -0.19));
	if (eye < 0.021) col = ink.rgb;
	if (eye < 0.016) col = gold.rgb;
	if (eye < 0.007) col = ink.rgb;
	return col;
}

void fragment() {
	vec2 uv = UV;
	vec3 col = canvas.rgb;
	// cloth panels: soft vertical seams
	float seam = abs(fract(uv.x * 6.0) - 0.5);
	col *= 1.0 - 0.07 * step(0.475, seam);
	// two stripes along the foot
	float sv = uv.y;
	if (sv > 0.80 && sv < 0.855) col = trim.rgb;
	if (sv > 0.87 && sv < 0.89) col = gold.rgb;
	// emblem: a heraldic rook, wings displayed, head in profile, gold-edged
	vec2 p = (uv - vec2(0.5, 0.41)) * vec2(width, height) / height;
	col = rook(p, col);
	// bolt-rope edging + painted ink outline
	float ex = min(uv.x, 1.0 - uv.x) * width;
	float ey = min(uv.y, 1.0 - uv.y) * height;
	float ed = min(ex, ey);
	if (ed < 0.11) col = trim.rgb;
	if (ed < 0.04) col = ink.rgb;
	// furled: just bunched canvas
	col = mix(col, canvas.rgb * (0.86 + 0.14 * sin(uv.x * 38.0)), smoothstep(0.3, 0.9, furl));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		col *= 0.9;
	}
	ALBEDO = col;
	ROUGHNESS = 0.9;
	RIM = 0.25;
	RIM_TINT = 0.5;
}
