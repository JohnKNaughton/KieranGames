// Shared ocean swell: 4 Gerstner waves, mirrored exactly by ocean.gd
// (Ocean.height_at / normal_at). ocean.gd feeds every uniform each frame.
uniform vec4 ocean_w[4];               // xy = heading (unit, world xz), z = wavenumber k, w = amplitude (m)
uniform vec4 ocean_c = vec4(0.0);      // per-wave phase offset (rad), integrated on the CPU
uniform float ocean_q = 2.0;           // horizontal pinch (x amplitude)
uniform float ocean_amp = 0.05;        // total amplitude (for normalising crest height)
uniform float crest_amt = 0.0;         // 0..1 whitecaps on the crests
uniform sampler2D shore_tex : hint_default_white, filter_linear, repeat_disable;

const float OCEAN_SHORE_HALF = 1137.75;   // = Ocean.SHORE_HALF (ocean.gd)
const vec2 OCEAN_SHORE_SIZE = vec2(2275.5, 3587.5);   // = Ocean.SHORE_W x SHORE_RES texels of SHORE_CELL m

// 0 at the shore .. 1 in open water
float ocean_shore(vec2 p) {
	return textureLod(shore_tex, (p + OCEAN_SHORE_HALF) / OCEAN_SHORE_SIZE, 0.0).r;
}

// displacement of the surface point resting at p; n = surface normal
vec3 ocean_disp(vec2 p, float s, out vec3 n) {
	vec3 d = vec3(0.0);
	n = vec3(0.0, 1.0, 0.0);
	for (int i = 0; i < 4; i++) {
		vec4 w = ocean_w[i];
		float a = w.w * s;
		float th = w.z * dot(w.xy, p) - ocean_c[i];
		float c = cos(th);
		float sn = sin(th);
		d.x += ocean_q * a * w.x * c;
		d.z += ocean_q * a * w.y * c;
		d.y += a * sn;
		n.x -= w.x * w.z * a * c;
		n.z -= w.y * w.z * a * c;
		n.y -= ocean_q * w.z * a * sn;
	}
	n = normalize(n);
	return d;
}
