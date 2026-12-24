shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// White water where the spring's fall strikes a pool (SpringFall, 2026-12-23): a flat disc on
// the surface, boiling in the middle, rings of foam running outwards and breaking up.
//   UV  -1 .. 1 over the disc, y = the way the water flows on

uniform float strength = 1.0;
uniform float drift = 0.35;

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

void fragment() {
	vec2 p = UV;
	float r = length(p);
	vec2 q = p * 7.0 - vec2(0.0, TIME * drift * 4.0);
	float churn = 0.6 * noise2(q + noise2(p * 5.0 + TIME) * 1.4) + 0.4 * noise2(q * 2.3 - TIME * 0.8);
	// The rings wobble and tear, else they look like a target.
	float bend = noise2(normalize(p + vec2(0.0001)) * 2.6 + vec2(TIME * 0.15, 3.0));
	float ring = 0.5 + 0.5 * sin(r * 17.0 - TIME * 3.0 + churn * 4.5 + bend * 7.0);
	// The heart is as wide as the curtain that falls into it.
	float heart = 1.0 - smoothstep(0.16, 0.62, length(p * vec2(0.78, 1.7) + vec2(0.0, 0.12)));
	float veil = (1.0 - smoothstep(0.35, 1.0, r)) * smoothstep(0.55, 1.0, 0.45 * ring + 0.75 * churn);
	ALBEDO = vec3(0.93, 0.98, 1.0) * weather_tint;
	ALPHA = clamp(heart * smoothstep(0.12, 0.55, churn) * 0.95 + veil * 0.6, 0.0, 1.0) * strength;
}
