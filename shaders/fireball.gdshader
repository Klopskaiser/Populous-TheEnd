shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

// The look of every thrown fireball (FireballLook, 2026-12-10): a comet — a
// white-hot head with a licking flame tail — in place of the flat orange sphere.
//
// Built for the mass case (a firewarrior line throws hundreds): ONE six-vertex
// strip per ball, one shared material, no texture, no light, no particles and no
// screen read. All balls share mesh and material, so the renderer batches them;
// the only per-ball value is `seed` (an instance uniform), which keeps the
// flicker of two balls from running in step.
//
// The strip is an AXIAL BILLBOARD: it turns around the ball's flight axis (the
// node's local +Z points down the tail) to face the camera. The head part is laid
// out on the screen plane instead, so a ball flying straight at the camera stays a
// round fire and does not collapse into a line.
//
// Mesh layout (FireballLook._comet_mesh): VERTEX.x = -1..1 across, VERTEX.z = -1
// (front of the head) .. 0 (centre) .. TAIL (tail end), in head radii; the node's
// scale is the head radius. UV.x repeats x, UV.y runs -1..0..1 along.

// Colours from the inside out.
uniform vec3 core : source_color = vec3(1.0, 0.96, 0.72);
uniform vec3 flame : source_color = vec3(1.0, 0.52, 0.07);
uniform vec3 rim : source_color = vec3(0.86, 0.17, 0.02);
// How fast the tongues run down the tail.
uniform float flicker_speed = 7.0;
instance uniform float seed = 0.0;

varying vec2 lp;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	lp = UV;
	// Everything in VIEW space (skip_vertex_transform): the camera sits at the origin.
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 axis = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;   // down the tail
	float size = length(axis);
	axis /= max(size, 0.00001);
	vec3 to_cam = normalize(-centre);
	vec3 side = cross(axis, to_cam);
	float sl = length(side);
	side = sl > 0.001 ? side / sl : vec3(1.0, 0.0, 0.0);
	// The flight axis as it appears on screen, unit length.
	vec3 flat_axis = cross(to_cam, side);
	vec3 p = centre + side * (VERTEX.x * size);
	p += (VERTEX.z < 0.0 ? flat_axis : axis) * (VERTEX.z * size);
	VERTEX = p;
	NORMAL = to_cam;
}

void fragment() {
	float x = lp.x;
	float t = max(lp.y, 0.0);                 // 0 at the head, 1 at the tail end
	float time = TIME * flicker_speed + seed * 37.0;
	// The tail narrows and sways; the head stays round.
	float sway = (noise(vec2(t * 2.6 - time * 0.55, seed * 11.0)) - 0.5) * 1.1 * t;
	float width = mix(1.0, 0.22, pow(t, 0.7));
	float r = length(vec2((x - sway) / width, min(lp.y, 0.0)));
	// Tongues: two octaves of noise running down the tail eat into the body, the
	// more the further back — the tail breaks up into licks instead of ending as
	// one smooth spike. The head keeps a faint boil only.
	float turb = 0.65 * noise(vec2(x * 3.0 + seed * 5.0, t * 5.0 - time))
			+ 0.35 * noise(vec2(x * 7.0 - seed * 3.0, t * 11.0 - time * 1.7));
	float heat = (1.0 - r) * (1.0 - 0.45 * t) - turb * (0.10 + 1.05 * t);
	vec3 col = mix(rim, flame, smoothstep(0.02, 0.34, heat));
	col = mix(col, core, smoothstep(0.46, 0.85, heat));
	ALBEDO = col;
	// A soft outer edge: the flame thins out instead of ending on a drawn line.
	ALPHA = smoothstep(-0.02, 0.26, heat) * (1.0 - smoothstep(0.72, 1.0, t));
}
