shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_opaque;

// The small flame of the dragon maid in the campaign menu (EmberBreath, 2026-12-24): one tongue of
// fire along +X of the quad, which turns around that axis to face the camera. Same colours and
// the same eaten edge as flame.gdshader (upright fire), and like there alpha scissor, so it also
// shows on the transparent picture of the stage.

uniform vec3 core : source_color = vec3(1.0, 0.95, 0.66);
uniform vec3 flame : source_color = vec3(1.0, 0.6, 0.1);
uniform vec3 deep : source_color = vec3(0.95, 0.3, 0.04);
uniform vec3 rim : source_color = vec3(0.62, 0.1, 0.02);
uniform float cut = 0.5;
// Seconds since the first fire; how far it reaches and where it still starts, 0..1 of the quad.
uniform float age = 0.0;
uniform float front = 1.0;
uniform float back = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return (0.5 * noise(p) + 0.25 * noise(p * 2.07 + vec2(17.1, 9.2)) + 0.125 * noise(p * 4.3 + vec2(5.3, 31.7))) / 0.875;
}

void vertex() {
	vec3 along = (MODELVIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
	vec3 origin = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float height = length((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 side = normalize(cross(along, origin));
	POSITION = PROJECTION_MATRIX * vec4(origin + along * VERTEX.x + side * height * VERTEX.y, 1.0);
}

void fragment() {
	// q.x: 0 at the mouth .. 1 at the tip, q.y: -1..1 across.
	vec2 q = vec2(UV.x, UV.y * 2.0 - 1.0);
	float y = q.y + (noise(vec2(q.x * 2.6 - age * 7.0, 3.7)) - 0.5) * 0.55 * q.x;
	float len = max(front, 0.001);
	float u = q.x / len;
	// Narrow at the mouth, widest at two thirds, then a tip.
	float w = mix(0.20, 0.80, smoothstep(0.0, 0.65, u)) * pow(max(1.0 - u, 0.0), 0.45);
	float body = 1.0 - abs(y) / max(w, 0.001);
	float n = fbm(vec2(q.x * 5.0 - age * 11.0, y * 2.6));
	float f = body * 0.9 + (n - 0.5) * (0.35 + 1.1 * q.x) + 0.34 - 0.22 * q.x;
	f -= 1.6 * (1.0 - smoothstep(back - 0.12, back + 0.12, q.x + 0.12 + (n - 0.5) * 0.3)) * step(0.001, back);
	float n2 = noise(vec2(q.x * 9.0 - age * 15.0, y * 4.0 + 11.0));
	float h = clamp((f - cut) / 0.6 + (n2 - 0.5) * 0.25, 0.0, 1.0) * (1.0 - 0.45 * q.x);
	vec3 col = mix(rim, deep, smoothstep(0.0, 0.1, h));
	col = mix(col, flame, smoothstep(0.1, 0.36, h));
	col = mix(col, core, smoothstep(0.5, 0.8, h));
	ALBEDO = col;
	ALPHA = f;
	ALPHA_SCISSOR_THRESHOLD = cut;
}
