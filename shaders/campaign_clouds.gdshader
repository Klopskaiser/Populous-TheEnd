shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, diffuse_lambert_wrap, specular_disabled;

// Campaign screen (2026-12-22): a thin sheet of clouds over a world disc.

uniform vec3 tint : source_color = vec3(1.0);
uniform float cover = 0.5;
uniform float opacity = 0.7;

varying vec3 obj;

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1, 0)), f.x), mix(hash1(i + vec2(0, 1)), hash1(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	obj = VERTEX;
}

void fragment() {
	vec2 p = obj.xz * 0.62 + vec2(TIME * 0.015, TIME * 0.006);
	float n = noise(p) * 0.5 + noise(p * 2.1 + 5.0) * 0.27 + noise(p * 4.3 + 9.0) * 0.15 + noise(p * 8.9) * 0.08;
	float edge = 1.0 - smoothstep(0.52, 0.86, length(obj.xz) / 6.0);
	ALBEDO = tint;
	ALPHA = smoothstep(1.0 - cover, 1.25 - cover, n) * opacity * edge;
	EMISSION = tint * 0.08;
}
