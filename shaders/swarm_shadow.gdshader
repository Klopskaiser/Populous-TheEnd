shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// The swarm's shadow on the ground (SwarmLook): a soft, flickering dark patch the
// size of the sting radius, so the player sees where the swarm bites. A flat quad
// (PlaneMesh, 1 x 1, scaled to the diameter) under the cloud.

uniform vec3 color : source_color = vec3(0.05, 0.04, 0.02);
uniform float alpha = 0.42;
uniform float opacity = 1.0;
uniform float phase = 0.0;

void fragment() {
	vec2 q = UV - vec2(0.5);
	float r = length(q) * 2.0;
	float ang = atan(q.y, q.x);
	// Moving blotches: the insects' shadows crossing.
	float n = 0.5 + 0.25 * sin(ang * 3.0 + TIME * 2.1 + phase)
		+ 0.25 * sin(r * 9.0 - TIME * 3.3 + ang * 2.0 + phase * 2.0);
	float disc = 1.0 - smoothstep(0.62, 1.0, r);
	ALBEDO = color;
	ALPHA = disc * (0.55 + 0.45 * n) * alpha * opacity;
}
