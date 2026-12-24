shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_prepass_alpha, shadows_disabled;

// The falling brook of a mountain spring (SpringFall, campaign I.4, 2026-12-23): one ribbon
// from the rock over the lip and down two steps. Unshaded like the fall at the world's rim
// (waterfall.gdshader) and in the sea's own colours, so brook, fall and river are one water.
//   UV.x     -1 .. 1 across the ribbon
//   UV.y     metres along the water (a pattern that runs down needs `y - t`)
//   COLOR.r  how steeply it falls here (0 = brook, 1 = free fall)
//   COLOR.g  foam: white water at the foot of a step

uniform vec3 deep : source_color = vec3(0.02, 0.13, 0.27);
uniform vec3 crest : source_color = vec3(0.10, 0.34, 0.50);
uniform float brook_speed = 2.2;
uniform float fall_speed = 7.5;

global uniform vec3 weather_tint;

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
	// The curtain breathes a little; the brook lies still.
	float w = sin(UV.y * 1.7 - TIME * 6.0 + UV.x * 3.0) + 0.6 * sin(UV.y * 3.1 - TIME * 9.0 - UV.x * 5.0);
	VERTEX += NORMAL * w * 0.045 * COLOR.r;
}

void fragment() {
	float steep = COLOR.r;
	// Two patterns at two speeds, blended: one speed that changes along the water would tear it.
	vec2 slow = vec2(UV.x * 3.0, UV.y * 0.9 - TIME * brook_speed * 0.9);
	float ripple = 0.6 * noise2(slow) + 0.4 * noise2(slow * vec2(2.3, 2.1) + 7.0);
	vec2 fast = vec2(UV.x * 9.0, UV.y * 0.42 - TIME * fall_speed * 0.42);
	float strands = 0.5 * noise2(fast) + 0.3 * noise2(fast * vec2(2.7, 1.6) + 3.0)
		+ 0.2 * noise2(fast * vec2(6.1, 2.4) + 11.0);

	vec3 brook = mix(deep * 2.2, crest * 2.1, ripple);
	brook = mix(brook, vec3(0.86, 0.95, 1.0), smoothstep(0.66, 0.90, ripple) * 0.35);
	vec3 fall = mix(crest * 1.6, vec3(0.93, 0.98, 1.0), smoothstep(0.26, 0.62, strands));
	vec3 col = mix(brook, fall, steep);
	float froth = COLOR.g * smoothstep(0.18, 0.62, 0.5 * strands + 0.5 * ripple + COLOR.g * 0.25);
	col = mix(col, vec3(0.95, 0.99, 1.0), froth);

	// Ragged at the sides, more so where it falls; thin between the strands.
	float side = 1.0 - abs(UV.x);
	float torn = noise2(vec2(UV.x * 4.0 + 9.0, UV.y * 1.3 - TIME * mix(brook_speed, fall_speed, steep) * 0.7));
	float edge = smoothstep(0.0, mix(0.10, 0.34, steep), side - torn * mix(0.02, 0.22, steep));
	ALBEDO = col * weather_tint;
	ALPHA = edge * mix(1.0, 0.72 + 0.28 * smoothstep(0.15, 0.5, strands), steep);
}
