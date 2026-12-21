shader_type spatial;

// Fog of war over the whole 3D view (FogView, user spec 2026-12-20): a full-screen quad
// reads the depth of every opaque pixel, rebuilds its world position and darkens it by
// the player's fog grid (FogOfWar.player_overlay, alpha = darkness): never seen dark,
// seen before dimmed, in sight untouched. Terrain, trees, buildings and the sea dim the
// same way. The sky (no depth) stays as it is. Two grids are blended over the refresh
// interval, so the edge of sight glides instead of jumping cell by cell.
render_mode unshaded, blend_mix, cull_disabled, depth_test_disabled, depth_draw_never,
	shadows_disabled, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform sampler2D fog_prev : filter_linear, repeat_disable;
uniform sampler2D fog_cur : filter_linear, repeat_disable;
uniform float blend = 1.0;
// World metres covered by the grid (FogOfWar.extent()).
uniform float extent = 144.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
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
	vec3 world_pos = world.xyz / world.w;
	vec2 uv = world_pos.xz / extent;
	float dark = mix(texture(fog_prev, uv).a, texture(fog_cur, uv).a, clamp(blend, 0.0, 1.0));
	ALBEDO = vec3(0.0);
	ALPHA = dark;
}
