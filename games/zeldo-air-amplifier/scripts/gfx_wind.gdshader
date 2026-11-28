shader_type spatial;
// Wind Waker-style wind streak: a white ribbon that races along a curly path
// and ends in a loop. UV.x = 0..1 along the path, UV.y = -1/+1 side; NORMAL
// carries the path tangent. The ribbon turns to face the camera.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform float phase = 0.0;      // seconds offset
uniform float period = 3.2;     // seconds per streak
uniform float width = 0.09;
uniform float strength = 1.0;   // 0 hides (night fade etc.)

varying float vis;

void vertex() {
	float s = UV.x;
	float t = fract((TIME + phase) / period);
	float head = t * 1.5 - 0.1;
	float tail = head - 0.38;
	// ribbon is visible between tail and head, tapered at both ends
	float k = clamp((s - tail) / max(head - tail, 0.001), 0.0, 1.0);
	float on = step(tail, s) * step(s, head);
	float taper = sin(k * 3.14159) * on;
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 side = normalize(cross(NORMAL, cam - VERTEX));
	VERTEX += side * UV.y * width * taper;
	vis = taper;
}

void fragment() {
	ALBEDO = vec3(1.0);
	ALPHA = smoothstep(0.05, 0.3, vis) * 0.85 * strength;
}
