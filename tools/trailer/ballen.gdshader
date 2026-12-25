shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer: weicher Ballen, der sich zur Kamera dreht: Wolkenfetzen (art 0) und Rauch aus dem Kamin (art 1).

#include "gemeinsam.gdshaderinc"

uniform vec3 hell : source_color = vec3(0.97, 0.98, 1.0);
uniform vec3 dunkel : source_color = vec3(0.66, 0.74, 0.88);
uniform float kraft = 0.8;
uniform float eigen = 0.0;
uniform float weich = 30.0;
uniform sampler2D tiefe : hint_depth_texture, filter_nearest;

void vertex() {
	vec3 g = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * g.x, INV_VIEW_MATRIX[1] * g.y, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = fbm2(p * 1.7 + eigen * 13.7 + film_zeit * 0.03, 6);
	float n2 = fbm2(p * 1.7 + vec2(0.16, -0.16) + eigen * 13.7 + film_zeit * 0.03, 5);
	float a = smoothstep(0.22, 0.75, n * 1.25 + 0.42 - length(p) * 0.95) * smoothstep(1.0, 0.72, length(p));
	float z = texture(tiefe, SCREEN_UV).r;
	vec4 q = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float ab = -q.z / q.w + VERTEX.z;
	ALBEDO = mix(dunkel, hell, clamp(0.60 + (n - n2) * 2.6 - p.y * 0.25, 0.0, 1.0));
	ALPHA = a * kraft * clamp(ab / weich, 0.0, 1.0) * smoothstep(1.0, 30.0, -VERTEX.z * 60.0 / weich);
}
