shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Campaign screen (2026-12-22): one drawn orbit. The mesh is a ring of point pairs on the
// same spot: NORMAL is the tangent, UV.x runs 0..1 around, UV.y is the side (0/1). The
// ribbon is opened towards the camera here, never thinner than a pixel or so.

uniform vec3 tint : source_color = vec3(0.95, 0.78, 0.42);
uniform float strength = 0.35;
uniform float width = 0.05;
/// The planet's place on the ring (0..1) and how long the trail behind it is.
uniform float head = 0.0;
uniform float trail = 0.10;
uniform float trail_strength = 0.0;
uniform float ticks = 120.0;
/// Half the piece around the planet that stays empty (share of the ring).
uniform float gap = 0.015;
/// What is left of a line far away (0 = nothing, 1 = it does not fade).
uniform float far_strength = 0.12;

varying float side;
varying float near;

void vertex() {
	vec3 to_eye = CAMERA_POSITION_WORLD - VERTEX;
	float dist = length(to_eye);
	vec3 across = normalize(cross(NORMAL, to_eye));
	side = UV.y * 2.0 - 1.0;
	// Far lines fade, or all orbits pile up to one bar at the horizon.
	near = 1.0 - smoothstep(50.0, 210.0, dist);
	VERTEX += across * side * max(width, dist * 0.0013);
}

void fragment() {
	float soft = 1.0 - side * side;
	float behind = fract(head - UV.x);
	float glow = pow(max(0.0, 1.0 - behind / trail), 2.0) * trail_strength;
	// Small marks along the line: they show the planet moving on it.
	float t = abs(fract(UV.x * ticks) - 0.5) * 2.0;
	float mark = smoothstep(0.90, 0.96, t) * 0.9;
	ALBEDO = tint * soft * (strength * (0.75 + mark) * mix(far_strength, 1.0, near) + glow * mix(0.3, 1.0, near))
		* smoothstep(gap, gap * 1.5, abs(fract(UV.x - head + 0.5) - 0.5));
}
