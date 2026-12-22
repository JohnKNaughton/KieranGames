shader_type spatial;
// Toon ocean: banded blues, curly drifting foam swirls, sun sparkles,
// layered shore foam, a boat wake ribbon and splash rings (fed by main.gd).
// The surface rolls on a few long Gerstner swells (ocean.gdshaderinc), the same
// sum ocean.gd evaluates on the CPU so Old Rudder rides exactly what you see.
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_toon, specular_toon;

uniform vec4 deep_color : source_color = vec4(0.05, 0.30, 0.68, 1.0);
uniform vec4 mid_color : source_color = vec4(0.10, 0.44, 0.82, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.30, 0.78, 0.86, 1.0);
uniform vec4 foam_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float chop = 0.0;        // 0 calm .. 1 storm (weather)
uniform vec3 sparkle_tint : source_color = vec3(1.0);
uniform float sparkle_amt = 1.0;
uniform vec2 wind_off = vec2(0.0);   // integrated wind drift (gfx_ticker.gd)
uniform float glow = 0.0;      // night: bioluminescent wake + plankton (gfx_ticker.gd)
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D noise_tex : hint_default_black, filter_linear_mipmap, repeat_enable;

// wake: xy = world xz of a trail point, z = age (s), w = strength (0..1)
uniform vec4 wake[24];
uniform int wake_n = 0;
uniform vec3 wake_bound = vec3(0.0, 0.0, -1.0); // center xz, radius
// rings: xy = world xz, z = age (s), w = size
uniform vec4 rings[12];
uniform int ring_n = 0;
// Old Rudder's hull for the bow wave: xy = world xz, z = heading (rotation.y), w = speed 0..1
uniform vec4 boat_info = vec4(0.0, 0.0, 0.0, 0.0);

#include "res://scripts/ocean.gdshaderinc"

varying vec3 wpos;
varying float crest;   // swell height, -1 trough .. +1 crest

vec2 hash2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}

// All smooth noise comes from ONE baked seamless fbm texture (gfx_ticker.gd
// builds it): one texture fetch replaces ~3 procedural gradient-noise calls.
// 1 unit of p = 1 base noise cell (8 cells per texture tile).
float tn(vec2 p) {
	return texture(noise_tex, p * 0.125).r;
}

// kept names: vnoise/gnoise/fbm all read the baked texture now
float vnoise(vec2 p) {
	return tn(p);
}

float fbm(vec2 p) {
	return 0.5 + (tn(p) - 0.5) * 0.85;
}

// thin curly contour lines of a domain-warped noise field
float swirl_lines(vec2 p, float t, float density, float width_world, vec2 wp) {
	vec2 w = vec2(fbm(p * 0.7 + vec2(t * 0.05, 0.0)), fbm(p * 0.7 + vec2(5.2, 1.3) - vec2(0.0, t * 0.04)));
	float n = fbm(p + w * 2.2);
	float v = n * density;
	float f = abs(fract(v) - 0.5);
	float fw = length(fwidth(wp)) + 0.0001;
	// screen-space derivatives spike along the mesh's triangle edges when the
	// waves displace it; clamp the slope so those spikes can't draw straight
	// dashed lines along the grid (real slopes here stay well under 0.6)
	float grad = clamp(fwidth(v) / fw, 0.02, 0.6);
	float d = f / grad;
	// fade lines out as they get thinner than a pixel, so they don't break into dashes
	float coverage = clamp(width_world * 2.5 / fw, 0.0, 1.0);
	return (1.0 - smoothstep(width_world, width_world + fw * 0.7, d)) * coverage * coverage;
}

float seg_dist(vec2 p, vec2 a, vec2 b, out float h) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	h = clamp(dot(pa, ba) / max(dot(ba, ba), 0.0001), 0.0, 1.0);
	return length(pa - ba * h);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;   // rest position: patterns stay put on the swell
	vec3 n;
	vec3 d = ocean_disp(wpos.xz, ocean_shore(wpos.xz), n);
	VERTEX += d;   // the water node is translation-only (camera-following grid)
	// NORMAL stays flat on purpose: tilted normals made the toon specular paint
	// whole wave faces white. The swell reads through the colour bands below.
	crest = d.y / (ocean_amp * 0.6);   // the 4 waves rarely all peak together
}

void fragment() {
	vec2 p = wpos.xz;
	float dist = -VERTEX.z;
	vec2 drift = wind_off;

	// --- swirly foam, broken up into sparse curly clusters
	float foam = 0.0;
	if (dist < 200.0) {
		// masks first: the swirl contours are only evaluated inside a cluster
		float mask = smoothstep(0.6 - chop * 0.25, 0.72 - chop * 0.2, vnoise((p - drift * 0.6) * 0.03));
		float mask2 = smoothstep(0.64, 0.76, vnoise(p * 0.045 + vec2(40.0, 9.0) - drift * 0.03));
		float sw1 = swirl_lines((p + drift) * 0.045, TIME, 3.0, 0.22, p) * mask;
		float sw2 = swirl_lines((p - drift * 1.3) * 0.09 + vec2(13.0, 7.0), TIME * 1.4, 2.0, 0.14, p) * mask2 * 0.8;
		foam = max(sw1, sw2) * (1.0 - smoothstep(70.0, 200.0, dist));
	}

	// --- depth-based shore foam: solid lip + a pulsing outer line
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	float diff = (-view.z) - dist;
	float shallow = 1.0 - smoothstep(0.0, 6.0, diff);
	float bn = vnoise(p * 0.6 + TIME * 0.3);
	float lip = step(diff, 0.45 + bn * 0.35);
	float pulse = 1.4 + sin(TIME * 1.6 + bn * 2.0) * 0.45;
	float outer = (1.0 - smoothstep(0.08, 0.16, abs(diff - pulse))) * step(0.35, vnoise(p * 0.35 - TIME * 0.2));
	foam = max(foam, max(lip, outer * 0.9));

	// night: breaking surf along the shore glows softly
	float bio = max(lip, outer) * 0.55;
	// --- boat wake: a widening, breaking ribbon behind the boat
	if (wake_n > 1 && distance(p, wake_bound.xy) < wake_bound.z) {
		float wk = 0.0;
		for (int i = 0; i < wake_n - 1; i++) {
			vec4 a = wake[i];
			vec4 b = wake[i + 1];
			float h;
			float d = seg_dist(p, a.xy, b.xy, h);
			float age = mix(a.z, b.z, h);
			float str = mix(a.w, b.w, h);
			float fade = clamp(1.0 - age / 3.2, 0.0, 1.0) * str;
			// churning core right behind the stern: breaks into bubbles as it ages
			float cw = 0.6 + age * 0.35;   // sized for Old Rudder's ~3.3 m beam
			float bub = tn(p * 2.6 + vec2(0.0, age * 2.0));
			float core = (1.0 - smoothstep(cw, cw + 0.1, d)) * step(0.42 + age * 0.55, bub) * step(age, 1.2);
			// two thin spreading edge lines (the V), dashing out with age
			// spread scales with speed (str) so the V keeps its angle: a fixed rate on a
			// slow boat's tightly spaced trail points made a sideways zigzag
			float w = 1.25 + age * (0.6 + 3.0 * str);
			float lw = 0.17 * (1.0 - age * 0.2);
			float dash = tn(vec2(h * 9.0 + float(i) * 3.1, age * 0.3) + p * 0.35);
			float edge = (1.0 - smoothstep(lw, lw + 0.08, abs(d - w))) * step(age * 0.3, dash) * step(0.002, h) * step(h, 0.998);
			wk = max(wk, max(core, edge) * step(0.05, fade));
		}
		foam = max(foam, wk);
		bio = max(bio, wk);
	}

	// --- bow wave: foam peeling off both sides of the hull as it cuts through
	if (boat_info.w > 0.02) {
		vec2 bp = p - boat_info.xy;
		if (dot(bp, bp) < 64.0) {
			vec2 bf = vec2(sin(boat_info.z), cos(boat_info.z));
			float lz = dot(bp, bf);
			float lx = dot(bp, vec2(bf.y, -bf.x));
			float hw = 1.62 * sqrt(clamp(1.0 - pow((lz + 0.3) / 4.5, 2.0), 0.0, 1.0));
			float e = abs(lx) - hw;
			float sp = boat_info.w;
			float bw = (0.2 + 0.6 * sp) * smoothstep(-3.2, 3.0, lz) * step(lz, 4.6);
			float brk = tn(vec2(lz * 1.1 - TIME * (1.5 + 3.0 * sp), abs(lx) * 1.3) + p * 0.15);
			float bow = (1.0 - smoothstep(bw, bw + 0.08, e)) * step(-0.15, e) * step(0.28 + 0.25 * (1.0 - smoothstep(1.0, 4.0, lz)) * (1.0 - sp), brk);
			// the cusp right under the stem
			float cusp = (1.0 - smoothstep(0.25 + 0.35 * sp, 0.33 + 0.35 * sp, length(vec2(lx * 1.4, lz - 4.35))));
			foam = max(foam, max(bow, cusp * step(0.15, sp)));
			bio = max(bio, bow);
		}
	}

	// --- splash rings
	for (int i = 0; i < ring_n; i++) {
		vec4 r = rings[i];
		float d = distance(p, r.xy);
		float rad = r.w * (0.4 + r.z * 2.6);
		float th = 0.16 * r.w * (1.0 - r.z * 0.6);
		float live = step(r.z, 1.0);
		float ring = 1.0 - smoothstep(th, th + 0.06, abs(d - rad));
		float ring2 = 1.0 - smoothstep(th * 0.7, th * 0.7 + 0.06, abs(d - rad * 0.55));
		float rf = max(ring, ring2 * step(r.z, 0.6)) * live * step(0.3, vnoise(p * 3.0) + 1.0 - r.z);
		foam = max(foam, rf);
		bio = max(bio, rf);
	}

	// --- raindrop ripples (weather): tiny rings popping near the camera
	if (chop > 0.15 && dist < 32.0) {
		vec2 rc = floor(p * 0.8);
		vec2 rh = hash2(rc);
		float ph = fract(TIME * 1.3 + rh.x * 7.0);
		vec2 ctr = (rc + 0.25 + rh * 0.5) / 0.8;
		float rd = distance(p, ctr);
		float rad = ph * 0.4;
		float rr = (1.0 - smoothstep(0.018, 0.045, abs(rd - rad))) * (1.0 - ph) * step(rh.y, 0.12 + chop * 0.3);
		foam = max(foam, step(0.35, rr) * (1.0 - smoothstep(18.0, 32.0, dist)));
	}

	// --- base color bands
	float band = step(0.0, sin(p.x * 0.012 + p.y * 0.015 + sin(p.y * 0.02) * 2.0));
	vec3 col = mix(deep_color.rgb, mid_color.rgb, band * 0.6);
	float tone = step(0.62, fbm(p * 0.02 + drift * 0.01));
	col = mix(col, mid_color.rgb * 1.08, tone * 0.35);
	col = mix(col, shallow_color.rgb, step(0.45, shallow) * 0.85);
	col = mix(col, shallow_color.rgb * 1.1, step(0.8, shallow) * 0.5);
	// storms churn the sea darker and greener-grey
	col = mix(col, col * vec3(0.72, 0.8, 0.86), clamp((chop - 0.4) * 1.6, 0.0, 1.0));
	// toon cloud shadows drifting over the sea with the wind (+X)
	float cs = tn((p + wind_off * 3.5) * 0.0065) + tn((p + wind_off * 2.0) * 0.017 + vec2(3.0, 0.0)) * 0.35;
	col = mix(col, col * vec3(0.78, 0.84, 0.95), step(0.86, cs) * sparkle_amt * (1.0 - step(0.45, shallow)) * 0.8);

	// --- the swell in flat toon bands: lit crests, shaded troughs
	float open_sea = 1.0 - step(0.45, shallow);
	float swell_fade = 1.0 - smoothstep(150.0, 320.0, dist);
	col = mix(col, col * vec3(0.8, 0.86, 0.93), step(crest, -0.35) * 0.75 * open_sea * swell_fade);
	col = mix(col, mid_color.rgb * 1.12, step(0.3, crest) * 0.45 * open_sea * swell_fade);
	// a clean toon line outlines each swell's lit face as it rolls by (on the
	// steep shoulder, where the contour stays thin)
	float cw2 = min(fwidth(crest), 0.08) * 1.2 + 0.002;
	float ridge = 1.0 - smoothstep(cw2, cw2 * 1.8, abs(crest - 0.3));
	col = mix(col, foam_color.rgb * 0.94, ridge * (0.3 + 0.15 * crest_amt) * open_sea * (1.0 - smoothstep(50.0, 150.0, dist)));
	// whitecaps: crisp broken foam lines riding the tallest crests when the wind is up
	// (a filled crest is ~20 m wide on these long swells, so caps are drawn as a rim)
	if (crest_amt > 0.01 && dist < 200.0) {
		float cn = tn(p * 0.11 - drift * 0.03);
		float th = 0.85 - 0.1 * crest_amt;
		float cwc = min(fwidth(crest), 0.05) * (1.0 + 0.5 * crest_amt) + 0.004;
		float cap = (1.0 - smoothstep(cwc, cwc * 1.6, abs(crest - th))) * step(0.5 - 0.1 * crest_amt, cn);
		foam = max(foam, cap * step(0.15, crest_amt) * (1.0 - smoothstep(120.0, 200.0, dist)) * open_sea);
	}

	// --- sun sparkles: glints that swell and fade smoothly (no popping), near-ish only
	vec2 cell = floor(p * 0.9);
	vec2 hc = hash2(cell);
	float life = fract(TIME * 0.4 + hc.x * 7.0);
	vec2 hr = hash2(cell + floor(TIME * 0.4 + hc.x * 7.0));
	vec2 fp = fract(p * 0.9) - 0.5;
	float tw = sin(life * 3.14159);
	float star = step(abs(fp.x) + abs(fp.y), 0.1 * tw) * step(0.993, hr.x);
	float sparkle = star * (1.0 - smoothstep(18.0, 60.0, dist));

	col = mix(col, foam_color.rgb * 0.94, clamp(foam, 0.0, 1.0));
	sparkle *= sparkle_amt;
	col = mix(col, sparkle_tint, sparkle);
	// night: glowing plankton specks, densest around the boat's wake
	vec3 biocol = vec3(0.35, 1.0, 0.88);
	if (glow > 0.01) {
		vec2 pc = floor(p * 1.7);
		vec2 ph = hash2(pc + floor(TIME * 0.7 + hash2(pc).y * 7.0));
		vec2 pf = fract(p * 1.7) - 0.5;
		float near_boat = 1.0 - smoothstep(4.0, 22.0, distance(p, wake_bound.xy));
		float speck = step(length(pf), 0.11) * step(0.985 - near_boat * 0.08, ph.x) * (1.0 - smoothstep(20.0, 70.0, dist));
		bio = max(bio, speck);
		col = mix(col, biocol, bio * glow * 0.85);
	}
	ALBEDO = col;
	EMISSION = sparkle_tint * sparkle * 1.5 + biocol * bio * glow * 1.8;
	ROUGHNESS = 0.35;
	SPECULAR = 0.35;
	ALPHA = 0.95;
}
