shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

// The insects of the swarm (SwarmLook): one MultiMesh of tiny quads whose flight is
// computed HERE from TIME — one draw call, nothing ticked per frame. Every insect
// loops on its own Lissajous path around the swarm's centre; the paths are denser
// towards the core, and each insect trails the swarm's motion by its own lag, so a
// moving swarm streams instead of sliding like a rigid ball.
//
// INSTANCE_CUSTOM: x, y = path phases (0..1), z = speed factor (0..1),
//                  w = spread / size / shade seed (0..1).
// Mesh: a unit quad in the XY plane (-0.5..0.5); the node is NOT scaled (metres).

// Horizontal and vertical reach of the cloud in metres.
uniform float radius = 2.0;
uniform float height = 0.9;
// Edge length of an insect quad in metres (varied per instance).
uniform float size = 0.28;
uniform vec3 body_color : source_color = vec3(0.07, 0.06, 0.04);
uniform vec3 wing_color : source_color = vec3(0.78, 0.80, 0.72);
// Swarm velocity (m/s, world = model space: the node is neither turned nor
// scaled); the insects lag behind it.
uniform vec3 trail = vec3(0.0);
uniform float opacity = 1.0;
uniform float phase = 0.0;
global uniform vec3 weather_tint;

varying float v_shade;
varying float v_flap;

void vertex() {
	float a = INSTANCE_CUSTOM.x;
	float b = INSTANCE_CUSTOM.y;
	float c = INSTANCE_CUSTOM.z;
	float d = INSTANCE_CUSTOM.w;
	float t = TIME * (0.9 + 1.1 * c) + phase;
	// Denser in the middle: the spread runs 0.3 .. 1.0 of the radius.
	float spread = radius * (0.3 + 0.7 * pow(fract(d * 7.31 + b), 1.6));
	vec3 p = vec3(
		0.62 * sin(t * 1.30 + a * TAU) + 0.38 * sin(t * 2.70 + b * 17.0),
		0.0,
		0.62 * cos(t * 1.10 + a * TAU * 1.3) + 0.38 * sin(t * 2.30 + d * 23.0)) * spread;
	p.y = height * (0.55 * sin(t * 1.90 + a * 31.0) + 0.35 * sin(t * 3.40 + b * 9.0));
	// Quick darting jitter on top of the smooth loop.
	p += 0.08 * vec3(sin(t * 11.0 + a * 50.0), sin(t * 13.0 + b * 40.0), cos(t * 12.0 + d * 30.0));
	p -= trail * (0.12 + 0.45 * d);
	vec4 view_centre = MODELVIEW_MATRIX * vec4(p, 1.0);
	float s = size * (0.7 + 0.6 * fract(d * 3.7));
	view_centre.xy += VERTEX.xy * s;
	POSITION = PROJECTION_MATRIX * view_centre;
	v_shade = d;
	// Wing beat: fast, every insect on its own phase.
	v_flap = 0.5 + 0.5 * sin(TIME * (38.0 + 14.0 * c) + a * 60.0);
}

void fragment() {
	vec2 q = UV - vec2(0.5);
	// Body: a small dark ellipse, slightly elongated.
	float body = 1.0 - smoothstep(0.10, 0.16, length(q * vec2(1.7, 1.0)));
	// Wings: two pale blobs left and right that open and close with the beat.
	float span = mix(0.12, 0.30, v_flap);
	float wl = 1.0 - smoothstep(0.08, 0.15, length((q - vec2(-span, 0.06)) * vec2(1.0, 1.6)));
	float wr = 1.0 - smoothstep(0.08, 0.15, length((q - vec2(span, 0.06)) * vec2(1.0, 1.6)));
	float wing = max(wl, wr) * (0.35 + 0.25 * v_flap);
	ALBEDO = mix(wing_color, body_color * (0.8 + 0.5 * v_shade), body) * weather_tint;
	ALPHA = max(body, wing) * opacity;
}
