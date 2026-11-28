shader_type sky;
// Stylized toon sky: banded gradient, crisp sun disc with a halo ring,
// stars + crescent moon at night, grey-out for storms, lightning flash.
// main.gd animates the colors through the day.

uniform vec3 top_color : source_color = vec3(0.20, 0.48, 0.92);
uniform vec3 mid_color : source_color = vec3(0.42, 0.68, 0.98);
uniform vec3 horizon_color : source_color = vec3(0.80, 0.92, 1.0);
uniform vec3 below_color : source_color = vec3(0.10, 0.34, 0.66);
uniform vec3 sun_color : source_color = vec3(1.0, 0.97, 0.82);
uniform float night = 0.0;   // 0 day .. 1 night (light0 is the moon then)
uniform float storm = 0.0;   // 0 clear .. 1 storm
uniform float flash = 0.0;   // lightning
uniform float meteor_rate = 0.55;   // weather_moments.gd: chance a slot has a shooting star
uniform float meteor_slot = 7.0;    // seconds per slot (shorter = a meteor shower)
uniform float aurora = 0.0;         // weather_moments.gd: northern lights 0..1

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// periodic in x (period px cells) so the cloud ring has no seam at azimuth +-PI
float vnp(vec2 p, float px) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec2 i1 = vec2(mod(i.x + 1.0, px), i.y);
	vec2 i0 = vec2(mod(i.x, px), i.y);
	return mix(mix(hash(i0), hash(i1), f.x), mix(hash(i0 + vec2(0.0, 1.0)), hash(i1 + vec2(0.0, 1.0)), f.x), f.y);
}

// Painterly cumulus banks on the horizon (Ghibli towers) built from stacked
// circular billows. Returns x = coverage (0/1), y = lit (0 shade .. 1 sunlit).
const float CN = 22.0;   // big billows around the horizon

float h1(float i, float salt) {
	return hash(vec2(mod(i, CN), salt));
}

// top of the big-billow envelope at azimuth coordinate X (radians)
float env1(float X) {
	float cw = 6.28318 / CN;
	float ci = floor(X / cw);
	float top = -1.0;
	for (int k = -1; k <= 1; k++) {
		float i = ci + float(k);
		float pres = step(0.42, h1(i, 1.0));
		float r = cw * mix(0.35, 0.85, h1(i, 2.0)) * pres * (1.0 - 0.4 * night);
		float cx = (i + 0.3 + 0.4 * h1(i, 3.0)) * cw;
		float dx = X - cx;
		top = max(top, -0.03 + sqrt(max(r * r - dx * dx, 0.0)) * 0.8 - (1.0 - pres));
	}
	return top;
}

vec2 cumulus(vec3 d, vec3 sun) {
	float X = (atan(d.x, d.z) + 3.14159);
	float Y = d.y;
	float sunX = atan(sun.x, sun.z) + 3.14159;
	float cw = 6.28318 / CN;
	float cov = 0.0;
	float lit = 0.0;
	float best = -1.0;
	// layer 1: big billows sitting on the horizon (squashed circles)
	float ci = floor(X / cw);
	for (int k = -1; k <= 1; k++) {
		float i = ci + float(k);
		float pres = step(0.42, h1(i, 1.0));
		float r = cw * mix(0.35, 0.85, h1(i, 2.0)) * (1.0 - 0.4 * night);
		float cx = (i + 0.3 + 0.4 * h1(i, 3.0)) * cw;
		vec2 o = vec2(X - cx, (Y + 0.03) / 0.8);
		float q = length(o) / r;
		if (pres > 0.5 && q < 1.0) {
			cov = 1.0;
			float side = sign(sin(sunX - cx));
			vec2 L = normalize(vec2(-side * 0.8, 1.0));
			float l = step(length(o / r - L * 0.5), 0.92);
			if (q > best) { best = q; }
			lit = max(lit, l);
		}
	}
	// layer 2: smaller cauliflower billows riding the envelope
	float cw2 = cw / 2.5;
	float cj = floor(X / cw2);
	for (int k = -1; k <= 1; k++) {
		float j = cj + float(k);
		float hh = hash(vec2(mod(j, CN * 2.5), 7.0));
		float cx = (j + 0.2 + 0.6 * hh) * cw2;
		float e = env1(cx);
		if (e > 0.0) {
			float r = cw2 * mix(0.55, 0.95, hash(vec2(mod(j, CN * 2.5), 8.0)));
			vec2 o = vec2(X - cx, (Y - (e - r * 0.35)) / 0.8);
			float q = length(o) / r;
			if (q < 1.0) {
				cov = 1.0;
				float side = sign(sin(sunX - cx));
				vec2 L = normalize(vec2(-side * 0.8, 1.0));
				lit = step(length(o / r - L * 0.45), 0.9);
			}
		}
	}
	return vec2(cov, lit);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	vec3 col = mix(horizon_color, mid_color, smoothstep(0.0, 0.16, h));
	col = mix(col, top_color, smoothstep(0.18, 0.65, h));
	col = mix(col, vec3(1.0), (1.0 - smoothstep(0.0, 0.05, abs(h - 0.01))) * 0.22 * (1.0 - night * 0.7));
	// stars
	if (night > 0.01 && h > 0.0) {
		vec2 uv = d.xz / (h + 0.35) * 55.0;
		vec2 cell = floor(uv);
		float r = hash(cell);
		vec2 f = fract(uv) - 0.5 - (vec2(hash(cell + 3.1), hash(cell + 7.7)) - 0.5) * 0.6;
		float tw = 0.65 + 0.35 * sin(TIME * (1.5 + r * 3.0) + r * 40.0);
		// a soft Milky Way ribbon arcing over the sky: denser stars + faint glow
		vec3 mwn = normalize(vec3(0.35, 0.25, 0.9));
		float mw = 1.0 - smoothstep(0.0, 0.28, abs(dot(d, mwn)));
		float mwn2 = vn(uv * 0.12);
		float thresh = mix(0.975, 0.93, mw * (0.6 + 0.4 * mwn2));
		float star = step(thresh, r) * (1.0 - smoothstep(0.03, 0.09, length(f))) * tw;
		float vis = night * (1.0 - storm) * smoothstep(0.0, 0.15, h);
		col += vec3(0.12, 0.12, 0.30) * mw * mw * vis * (0.35 + 0.65 * vn(uv * 0.06 + 3.0));
		col = mix(col, vec3(1.0, 0.97, 0.88), star * vis);
		// a shooting star every so often: a short bright streak across the sky
		if (!AT_CUBEMAP_PASS) {
			float slot = floor(TIME / meteor_slot);
			float sh = hash(vec2(slot, 3.7));
			float st = fract(TIME / meteor_slot) * meteor_slot;   // seconds into this slot
			if (sh > 1.0 - meteor_rate && st < 0.7) {
				float az = hash(vec2(slot, 9.1)) * 6.2831;
				vec3 a0 = normalize(vec3(cos(az), 0.55 + 0.3 * hash(vec2(slot, 1.3)), sin(az)));
				vec3 dir = normalize(cross(a0, vec3(0.0, 1.0, 0.0)) * (hash(vec2(slot, 5.5)) > 0.5 ? 1.0 : -1.0) - vec3(0.0, 0.35, 0.0));
				float k = st / 0.7;
				vec3 head = normalize(a0 + dir * k * 0.35);
				vec3 tail = normalize(a0 + dir * max(k - 0.25, 0.0) * 0.35);
				// distance from d to the head-tail arc segment (small angles)
				vec3 ab = head - tail;
				float tt = clamp(dot(d - tail, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
				float dd = length(d - (tail + ab * tt));
				float streak = (1.0 - smoothstep(0.0015, 0.004, dd)) * tt * sin(k * 3.14159);
				col = mix(col, vec3(1.0, 0.98, 0.9), streak * vis);
			}
		}
		// aurora: soft folded curtains low over the northern (-z) sky
		if (aurora > 0.001 && !AT_CUBEMAP_PASS) {
			float X = atan(d.x, -d.z);
			float north = smoothstep(-0.1, 0.55, -d.z);
			float y0 = 0.07 + 0.035 * sin(X * 3.0 + TIME * 0.11) + 0.02 * sin(X * 7.0 - TIME * 0.17);
			float above = h - y0;
			float m = smoothstep(-0.012, 0.015, above) * (1.0 - smoothstep(0.0, 0.3, above));
			float fold = vn(vec2(X * 5.0 + sin(X * 2.0 + TIME * 0.2) * 1.4, TIME * 0.12));
			float rays = 0.55 + 0.45 * vn(vec2(X * 46.0 + TIME * 0.35, 0.5));
			float edge = exp(-max(above, 0.0) * 14.0);
			vec3 ac = mix(vec3(0.25, 1.0, 0.62), vec3(0.62, 0.36, 1.0), smoothstep(0.04, 0.26, above));
			ac = mix(ac, vec3(0.4, 1.0, 0.9), 0.5 * edge);
			col += ac * m * (0.35 + 0.65 * edge) * smoothstep(0.25, 0.75, fold) * rays * aurora * north * vis * 0.75;
		}
	}
	// golden-hour glow: a warm wash on the horizon around a low sun
	float lowsun = 0.0;
	if (LIGHT0_ENABLED) {
		lowsun = (1.0 - smoothstep(0.05, 0.4, LIGHT0_DIRECTION.y)) * (1.0 - night) * (1.0 - storm);
		vec2 sf = normalize(LIGHT0_DIRECTION.xz + vec2(0.0001));
		float toward = max(dot(normalize(d.xz + vec2(0.0001)), sf), 0.0);
		float band = (1.0 - smoothstep(0.0, 0.3, abs(h))) * pow(toward, 3.0);
		col = mix(col, sun_color * 1.05, band * lowsun * 0.55);
	}
	if (LIGHT0_ENABLED) {
		float s = dot(d, LIGHT0_DIRECTION);
		// day: sun disc, ring and halo
		float disc = step(0.9988, s);
		float ring = step(0.9965, s) * (1.0 - step(0.9975, s));
		float halo = smoothstep(0.96, 0.999, s);
		vec3 sc = mix(sun_color, vec3(0.92, 0.95, 1.0), night);
		col = mix(col, mix(col, sc, 0.6), halo * 0.35 * (1.0 - storm));
		col = mix(col, sc, ring * 0.45 * (1.0 - night) * (1.0 - storm));
		// night: crescent moon (disc minus an offset disc)
		vec3 side = normalize(cross(LIGHT0_DIRECTION, vec3(0.0, 1.0, 0.0)) + vec3(0.0001));
		float s2 = dot(d, normalize(LIGHT0_DIRECTION + side * 0.022));
		float moon = step(0.9992, s) * (1.0 - step(0.9993, s2));
		float body = mix(disc, moon, night);
		col = mix(col, sc * (1.6 - night * 0.5), body * (1.0 - storm * 0.85));
	}
	// horizon cumulus banks (behind the island silhouettes)
	// (skipped in the radiance cubemap pass: reflections don't need the detail)
	if (!AT_CUBEMAP_PASS && h > -0.03 && h < 0.3) {
		vec3 sdir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
		vec2 cu = cumulus(d, sdir);
		vec3 lit_c = mix(mix(vec3(1.0, 0.99, 0.96), sun_color, 0.35), mid_color * 1.6 + vec3(0.04, 0.05, 0.1), night);
		vec3 shade_c = mix(horizon_color, mid_color, 0.35) * mix(0.93, 0.85, night);
		shade_c = mix(shade_c, vec3(0.86, 0.88, 0.96), 0.4 * (1.0 - night));
		shade_c = mix(shade_c, mid_color * 1.15, night);
		// banks near a low sun catch warm light on their lit side
		if (LIGHT0_ENABLED) {
			float tw = max(dot(normalize(d.xz + vec2(0.0001)), normalize(LIGHT0_DIRECTION.xz + vec2(0.0001))), 0.0);
			lit_c = mix(lit_c, sun_color * 1.1, lowsun * tw * 0.6);
			shade_c = mix(shade_c, shade_c * vec3(1.05, 0.9, 1.0), lowsun * 0.5);
		}
		vec3 cc = mix(shade_c, lit_c, cu.y);
		// haze the banks into the horizon so they sit far away
		cc = mix(cc, horizon_color, 0.35 * (1.0 - smoothstep(0.0, 0.12, h)));
		cc = mix(cc, vec3(0.95, 0.97, 1.0), clamp(flash * 1.4, 0.0, 0.85) * (0.4 + 0.6 * cu.y));   // lightning lights the banks
		col = mix(col, cc, cu.x * (1.0 - storm * 0.6));
	}
	// storm greys and darkens the sky
	vec3 grey = vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(0.72, 0.76, 0.84);
	col = mix(col, grey, storm * 0.75);
	col = mix(col, below_color, smoothstep(0.0, -0.08, h));
	col += vec3(0.85, 0.9, 1.0) * flash;
	COLOR = col;
}
