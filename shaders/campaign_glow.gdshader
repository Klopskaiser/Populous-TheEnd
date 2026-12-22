shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Campaign screen (2026-12-22): soft round light that always faces the camera — the sun's
// corona (rays > 0) and the shimmer of air around a world disc.

uniform vec3 tint : source_color = vec3(1.0, 0.75, 0.4);
uniform float strength = 1.0;
uniform float falloff = 3.0;
uniform float rays = 0.0;
/// Moves the light away from the camera without changing its place in the picture: the air
/// of a disc has to lie behind the whole disc, not cut through its middle.
uniform float push = 0.0;

void vertex() {
	mat4 face = mat4(
		normalize(INV_VIEW_MATRIX[0]) * length(MODEL_MATRIX[0]),
		normalize(INV_VIEW_MATRIX[1]) * length(MODEL_MATRIX[1]),
		normalize(INV_VIEW_MATRIX[2]),
		MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
	vec3 at = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	at *= 1.0 + push / max(length(MODELVIEW_MATRIX[3].xyz), 0.001);
	POSITION = PROJECTION_MATRIX * vec4(at, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float g = pow(max(0.0, 1.0 - r), falloff);
	if (rays > 0.0) {
		float a = atan(p.y, p.x);
		float beam = 0.5 + 0.5 * sin(a * 9.0 + TIME * 0.07) * sin(a * 5.0 - TIME * 0.05);
		g *= mix(1.0, beam * 1.6, rays * smoothstep(0.08, 0.5, r));
	}
	ALBEDO = tint * g * strength;
}
