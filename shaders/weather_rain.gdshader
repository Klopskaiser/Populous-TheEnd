shader_type spatial;

// Falling rain (WeatherView, 2026-12-23): one MultiMesh of thin streaks in a box over the
// ground the camera looks at, from the sea up to the clouds. The streaks are anchored in the
// WORLD — the box only decides which part of the endless pattern is drawn — so they do not
// swim along when the view moves.
//
// `fallen` is the way the rain has come so far, added up by WeatherView: with TIME times a
// velocity every change of the slant would throw all streaks across the box.
//
// INSTANCE_CUSTOM: xyz = place in the box (0..1), w = speed and brightness seed (0..1).
// Mesh: a unit quad in the XY plane (-0.5..0.5).
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled,
	skip_vertex_transform, fog_disabled;

uniform vec3 fallen = vec3(0.0);
// Direction the rain falls in (normalised).
uniform vec3 fall_dir = vec3(0.0, -1.0, 0.0);
// Middle of the box and its size: wider the further the camera is away (WeatherView).
uniform vec3 centre = vec3(64.0, 14.0, 64.0);
uniform vec3 box = vec3(70.0, 24.0, 70.0);
// Length and width of a streak in metres.
uniform vec2 streak = vec2(1.3, 0.035);
uniform vec3 color : source_color = vec3(0.72, 0.80, 0.92);
uniform float opacity = 0.34;
// It rains on the world, not beside it: streaks outside the disc or below the sea vanish.
uniform vec2 disc_center = vec2(64.0, 64.0);
uniform float disc_radius = 64.0;
uniform float sea_y = 2.0;

varying float shade;

void vertex() {
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 p = INSTANCE_CUSTOM.xyz * box + fallen * (1.0 + 0.3 * INSTANCE_CUSTOM.w);
	p = centre + mod(p - centre, box) - box * 0.5;
	bool outside = distance(p.xz, disc_center) > disc_radius || p.y < sea_y;
	vec3 side = normalize(cross(fall_dir, p - cam));
	vec3 at = p;
	if (!outside) {
		at += side * VERTEX.x * streak.y + fall_dir * VERTEX.y * streak.x;
	}
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	// Right in front of the camera a streak would be a beam across the screen; towards the
	// clouds the rain fades, or it would stand like a fence behind the rim of the disc.
	shade = (0.7 + 0.6 * INSTANCE_CUSTOM.w) * smoothstep(8.0, 16.0, distance(p, cam))
			* (1.0 - smoothstep(0.35, 1.0, (p.y - sea_y) / box.y));
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	ALBEDO = color;
	ALPHA = opacity * shade * across * smoothstep(0.0, 0.4, UV.y) * (1.0 - UV.y * 0.3);
}
