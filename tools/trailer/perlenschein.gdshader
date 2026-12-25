shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// Trailer Nr. 7: weicher Schein um eine Perle, mit eigener weicher Tiefenpruefung (Finger duerfen ihn schneiden, ohne harte Kante).

uniform vec3 perle = vec3(0.16, 1.0, 0.62);
uniform float kraft = 1.0;
uniform sampler2D tiefe : hint_depth_texture, filter_nearest;

void vertex() {
	float g = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * g, INV_VIEW_MATRIX[1] * g, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float z = texture(tiefe, SCREEN_UV).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float ab = smoothstep(-0.12, 0.05, -w.z / w.w + VERTEX.z);
	float s = 0.55 * exp(-r * r * 22.0) + 0.30 * exp(-r * 4.2);
	ALBEDO = (perle + 0.10) * s * smoothstep(1.0, 0.6, r) * kraft * ab;
}
