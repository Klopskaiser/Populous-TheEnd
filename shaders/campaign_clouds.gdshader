shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, diffuse_lambert_wrap, specular_disabled;

// Campaign screen (2026-12-22): a thin sheet of clouds over a world disc.

uniform vec3 tint : source_color = vec3(1.0);
uniform float cover = 0.5;
uniform float opacity = 0.7;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

varying vec3 obj;

// Adjacent cells must agree exactly on the values at their shared corners.
float hash1(ivec2 p) {
	uint h = uint(p.x) * 1597334677u + uint(p.y) * 3812015801u;
	h = (h ^ (h >> 16u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float(h ^ (h >> 16u)) / 4294967296.0;
}

float noise(vec2 p) {
	ivec2 i = ivec2(floor(p));
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + ivec2(1, 0)), f.x),
		mix(hash1(i + ivec2(0, 1)), hash1(i + ivec2(1, 1)), f.x), f.y);
}

void vertex() {
	obj = VERTEX;
}

void fragment() {
	vec2 p = obj.xz * 0.62 + vec2(TIME * 0.015, TIME * 0.006);
	// Bend the broad shapes and rotate successive layers to hide the square noise grid.
	p += 0.32 * (vec2(noise(p * 1.7 + 7.0), noise(p * 1.7 - 3.0)) - 0.5);
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	float n = 0.5 * noise(p);
	p = turn * p * 2.1 + 5.0;
	n += 0.26 * noise(p);
	p = turn * p * 2.1 + 9.0;
	n += 0.14 * noise(p);
	p = turn * p * 2.1;
	n += 0.07 * noise(p) + 0.03 * noise(turn * p * 2.1);
	float edge = 1.0 - smoothstep(0.52, 0.86, length(obj.xz) / 6.0);
	// Fade into slopes and treetops where they cross the cloud layer.
	float depth = texture(depth_texture, SCREEN_UV).r;
	float z = mix(CLIP_SPACE_FAR, 1.0, depth);
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float contact = smoothstep(0.0, 0.65, VERTEX.z - scene.z / scene.w);
	ALBEDO = tint;
	ALPHA = smoothstep(0.98 - cover, 1.27 - cover, n) * opacity * edge * contact;
	EMISSION = tint * 0.08;
}
