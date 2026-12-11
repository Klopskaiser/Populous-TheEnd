shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// The body of the swarm (SwarmLook): a few large, faint, dark-brown puffs that
// drift and breathe inside the cloud, so it reads as a dense mass from afar — the
// single insects alone are too small at the usual camera height. One MultiMesh,
// motion from TIME. Same INSTANCE_CUSTOM layout as swarm_insects.gdshader.

uniform float radius = 2.0;
uniform float height = 0.9;
// Edge length of a puff in metres (varied per instance).
uniform float size = 2.2;
uniform vec3 color : source_color = vec3(0.10, 0.08, 0.04);
uniform float alpha = 0.42;
uniform vec3 trail = vec3(0.0);
uniform float opacity = 1.0;
uniform float phase = 0.0;

varying float v_seed;
varying float v_breathe;

void vertex() {
	float a = INSTANCE_CUSTOM.x;
	float b = INSTANCE_CUSTOM.y;
	float c = INSTANCE_CUSTOM.z;
	float d = INSTANCE_CUSTOM.w;
	float t = TIME * (0.35 + 0.3 * c) + phase;
	vec3 p = vec3(sin(t + a * TAU), 0.0, cos(t * 0.8 + b * TAU)) * radius * (0.2 + 0.55 * d);
	p.y = height * 0.35 * sin(t * 1.3 + a * 9.0);
	p -= trail * (0.1 + 0.25 * d);
	vec4 view_centre = MODELVIEW_MATRIX * vec4(p, 1.0);
	v_breathe = 0.85 + 0.15 * sin(TIME * (1.5 + c) + b * 20.0);
	view_centre.xy += VERTEX.xy * size * (0.7 + 0.6 * d) * v_breathe;
	POSITION = PROJECTION_MATRIX * view_centre;
	v_seed = d;
}

void fragment() {
	vec2 q = UV - vec2(0.5);
	float r = length(q) * 2.0;
	// Soft round puff with a slightly ragged rim.
	float ang = atan(q.y, q.x);
	float rim = 0.85 + 0.15 * sin(ang * 5.0 + v_seed * 40.0 + TIME * 1.7);
	float a = 1.0 - smoothstep(0.25 * rim, 1.0 * rim, r);
	ALBEDO = color;
	ALPHA = a * a * alpha * opacity;
}
