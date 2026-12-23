shader_type spatial;

// Fog and storm haze (WeatherView, 2026-12-23): a full-screen quad like the fog of war
// (fog_of_war.gdshader), drawn just before it, so ground nobody sees stays dark. It rebuilds
// the world position of every opaque pixel and lays drifting banks over it: dense in the
// hollows and over the sea, thin on the heights, so mountains stand out of it. The sky
// (no depth) stays clear, and so does the rock below the disc.
//
// Much cheaper than Godot's volumetric fog (measured 2026-12-22: +0.2 ms against +1.4 ms at
// 1080p), and unlike the environment fog it can drift.
render_mode unshaded, blend_mix, cull_disabled, depth_test_disabled, depth_draw_never,
	shadows_disabled, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform vec3 color : source_color = vec3(0.74, 0.79, 0.84);
// Opacity on low ground, averaged over the banks.
uniform float amount : hint_range(0.0, 1.0) = 0.35;
// World heights between which the fog thins out, and how much is left above.
uniform float low_y = 3.0;
uniform float high_y = 14.0;
uniform float high_share : hint_range(0.0, 1.0) = 0.3;
uniform float sea_y = 2.0;
// Size of the large banks in metres.
uniform float bank_size = 21.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float hash12(vec2 p) {
	vec3 q = fract(p.xyx * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x),
		mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).x;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
	bool sky = depth >= 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	bool sky = depth <= 0.0;
#endif
	if (sky) {
		discard;
	}
	vec4 world = INV_VIEW_MATRIX * INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vec3 p = world.xyz / world.w;
	// Two layers drifting against each other: the banks change their shape on the way.
	float banks = 0.62 * vnoise(p.xz / bank_size + vec2(TIME * 0.045, TIME * 0.02))
			+ 0.38 * vnoise(p.xz / (bank_size * 0.37) - vec2(TIME * 0.03, TIME * 0.075));
	float height = mix(1.0, high_share, smoothstep(low_y, high_y, p.y));
	float above_rim = smoothstep(sea_y - 6.0, sea_y - 0.5, p.y);
	ALBEDO = color;
	ALPHA = clamp(amount * height * above_rim * (0.4 + 1.2 * banks), 0.0, 0.85);
}
