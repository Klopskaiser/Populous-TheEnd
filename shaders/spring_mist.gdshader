shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// Spray over the foot of the spring's fall (SpringFall, 2026-12-23): billboards of one
// MultiMesh, each rising, growing and fading over its own life. No tick, no particles.
//   INSTANCE_CUSTOM  x = phase, y = life in seconds, z = 0 mist / 1 drop, w = salt

uniform vec3 tint : source_color = vec3(0.90, 0.96, 1.0);
uniform float mist_alpha = 0.6;

global uniform vec3 weather_tint;

varying flat vec4 inst;
varying flat float age;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	inst = INSTANCE_CUSTOM;
	age = fract(TIME / max(inst.y, 0.1) + inst.x);
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 away = normalize(vec2(sin(inst.w * 41.0), cos(inst.w * 41.0)));
	float size;
	if (inst.z > 0.5) {
		// A drop: thrown up, falls back.
		origin.xz += away * age * 2.1;
		origin.y += 4.6 * age * (1.0 - age) * (0.6 + inst.w);
		size = 0.16;
	} else {
		origin.xz += away * age * 1.6;
		origin.y += age * (1.4 + 1.8 * inst.w);
		size = mix(1.5, 4.2, age) * (0.75 + 0.5 * inst.w);
	}
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 world = origin + (right * VERTEX.x + up * VERTEX.y) * size;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float disc = 1.0 - smoothstep(0.1, 1.0, length(p));
	float live = smoothstep(0.0, 0.18, age) * (1.0 - smoothstep(0.45, 1.0, age));
	float cloud = 0.45 + 0.75 * noise2(UV * 3.2 + vec2(inst.w * 17.0, -age * 1.5));
	ALBEDO = tint * weather_tint;
	ALPHA = inst.z > 0.5 ? disc * live * 0.85 : disc * cloud * live * mist_alpha;
}
