shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// Green motes of the growth zone (GrowthZoneLook, spell "Baumwachstum"): small
// glowing specks appear near the ground inside the circle, float up, swell a
// little and burn out. One MultiMesh per zone; each instance sits on the ground
// (its transform), the rise and the fade come from TIME. Each cycle the mote
// reappears a little beside its spot (hashed per cycle), so the field never
// repeats visibly. INSTANCE_CUSTOM: x = phase, y = speed, z = size, w = sway.

uniform float lifetime = 2.8;
uniform float rise = 1.6;
uniform float size = 0.3;
uniform float jitter = 0.45;
uniform vec3 color_young : source_color = vec3(0.45, 1.0, 0.35);
uniform vec3 color_old : source_color = vec3(0.85, 1.0, 0.45);
uniform float strength = 1.3;
uniform float opacity = 1.0;
uniform float phase = 0.0;

varying float v_age;

float hash(float n) {
	return fract(sin(n * 12.9898 + 4.1414) * 43758.5453);
}

void vertex() {
	float a = INSTANCE_CUSTOM.x;
	float b = INSTANCE_CUSTOM.y;
	float c = INSTANCE_CUSTOM.z;
	float d = INSTANCE_CUSTOM.w;
	float life = lifetime * (0.75 + 0.5 * b);
	float t = (TIME + phase) / life + a;
	float cycle = floor(t);
	float age = fract(t);
	vec3 p = vec3((hash(cycle + a * 91.0) - 0.5) * 2.0 * jitter, 0.0,
		(hash(cycle * 1.7 + a * 37.0) - 0.5) * 2.0 * jitter);
	p.y = age * rise * (0.7 + 0.6 * b);
	float sway = (age * 5.0 + d * 6.28);
	p.x += sin(sway) * 0.12 * (0.5 + d);
	p.z += cos(sway * 0.8) * 0.12 * (0.5 + d);
	vec4 view_centre = MODELVIEW_MATRIX * vec4(p, 1.0);
	// Swells while it rises, then shrinks as it burns out.
	float grow = smoothstep(0.0, 0.25, age) * (1.0 - 0.55 * smoothstep(0.5, 1.0, age));
	view_centre.xy += VERTEX.xy * size * (0.7 + 0.6 * c) * grow;
	POSITION = PROJECTION_MATRIX * view_centre;
	v_age = age;
}

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	// Bright centre with a soft green halo.
	float core = (1.0 - smoothstep(0.0, 1.0, r)) * 0.6 + (1.0 - smoothstep(0.0, 0.35, r)) * 0.8;
	float fade = smoothstep(0.0, 0.15, v_age) * (1.0 - smoothstep(0.55, 1.0, v_age));
	ALBEDO = mix(color_young, color_old, v_age) * core * fade * strength * opacity;
}
