shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 6: Rauch und Bodendampf der Panzerkolonne. Wie qualm.gdshader, aber weicher geballt und in sich quellend (film_zeit).

#include "gemeinsam.gdshaderinc"

uniform vec3 ton = vec3(0.0050, 0.0038, 0.0040);
uniform vec3 glut = vec3(0.030, 0.008, 0.003);
uniform vec3 saum = vec3(0.012, 0.017, 0.036);
uniform float kraft = 0.9;
uniform float eigen = 0.0;
uniform float dreh = 0.0;
uniform float weich = 1.0;
uniform float nahtod = 1.0;       // ab hier (m) blendet er vor der Kamera aus
uniform sampler2D tiefe : hint_depth_texture, filter_nearest;

void vertex() {
	vec3 g = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * g.x, INV_VIEW_MATRIX[1] * g.y, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

float ballung(vec2 p) {
	float s = 0.0;
	float a = 0.56;
	vec2 weg = vec2(0.0, film_zeit * 0.22);
	for (int i = 0; i < 4; i++) {
		float r = rau2(p + weg) * 2.0 - 1.0;
		s += a * (1.0 - sqrt(r * r + 0.012));
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.03 + 11.3;
		weg *= 1.4;
		a *= 0.42;
	}
	return s;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	mat2 r = mat2(vec2(cos(dreh), sin(dreh)), vec2(-sin(dreh), cos(dreh)));
	vec2 q = r * p * 1.25 + eigen * 13.7;
	float n = ballung(q);
	float nx = ballung(q + r * vec2(0.13, 0.0));
	float ny = ballung(q + r * vec2(0.0, 0.13));
	float rund = length(p);
	float a = smoothstep(0.14, 0.46, n * 1.05 + 0.42 - rund * 1.02) * smoothstep(1.0, 0.72, rund);
	// Scheinnormale aus Wulst und Rundung
	vec2 k = vec2(n - nx, n - ny) * 2.6 + p * 0.85;
	float unten = clamp(0.22 + k.y * 0.8, 0.0, 1.0);
	float seite = clamp(k.x * 0.7 - k.y * 0.8, 0.0, 1.0);
	float z = texture(tiefe, SCREEN_UV).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float ab = -w.z / w.w + VERTEX.z;
	ALBEDO = ton * (0.5 + 0.9 * n) + glut * unten * unten + saum * seite * seite;
	ALPHA = a * kraft * clamp(ab / weich, 0.0, 1.0) * smoothstep(0.3 * nahtod, 1.6 * nahtod, -VERTEX.z);
}
