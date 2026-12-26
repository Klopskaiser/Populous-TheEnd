shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 8: weicher Schein in der Luft um ein Licht (Tafel zur Kamera), ueber dem Dunst.

uniform float kraft = 0.0;
uniform vec3 farbe = vec3(0.55, 0.22, 1.0);
uniform sampler2D tiefe : hint_depth_texture, filter_nearest;
varying vec3 im_bild;

void vertex() {
	vec4 v = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	v.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz);
	im_bild = v.xyz;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = kraft * (0.65 * exp(-r * r * 9.0) + 0.35 * exp(-r * 4.5)) * smoothstep(1.0, 0.6, r);
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(tiefe, SCREEN_UV).r, 1.0);
	a *= smoothstep(-0.10, 0.55, im_bild.z - w.z / w.w);      // weich an Steinen und Leuten
	ALBEDO = farbe * a;
	ALPHA = clamp(a * 0.55, 0.0, 1.0);
}
