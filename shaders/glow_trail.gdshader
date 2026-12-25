shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// The deer's magic trail (GlowTrail, campaign I.6): soft lights lying on the ground, lit
// between two distances along the route, a wave of brightness running ahead to the animal.
// INSTANCE_CUSTOM: x = metres along the route, y and z = hashes.

uniform float lit_from = 0.0;
uniform float lit_to = 0.0;
uniform float size = 0.95;
uniform float wave_length = 9.0;
uniform float wave_speed = 7.0;
uniform vec3 color_near : source_color = vec3(0.35, 0.85, 1.0);
uniform vec3 color_far : source_color = vec3(0.75, 1.0, 0.8);
uniform float strength = 1.0;

varying flat float v_light;
varying flat float v_hue;

void vertex() {
	float d = INSTANCE_CUSTOM.x;
	float lit = smoothstep(lit_from - 5.0, lit_from + 1.0, d) * (1.0 - smoothstep(lit_to - 1.0, lit_to + 0.5, d));
	float wave = pow(0.5 + 0.5 * cos((d - TIME * wave_speed) / wave_length * 6.2832), 4.0);
	float flicker = 0.85 + 0.15 * sin(TIME * (2.0 + INSTANCE_CUSTOM.y * 2.0) + INSTANCE_CUSTOM.z * 6.28);
	v_light = lit * (0.4 + 0.8 * wave) * flicker;
	v_hue = INSTANCE_CUSTOM.z;
	VERTEX *= size * (0.6 + 0.6 * INSTANCE_CUSTOM.y) * step(0.001, lit);
}

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float core = (1.0 - smoothstep(0.0, 1.0, r)) * 0.5 + (1.0 - smoothstep(0.0, 0.3, r)) * 0.7;
	ALBEDO = mix(color_near, color_far, v_hue) * core * v_light * strength;
}
