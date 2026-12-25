shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 8: Irrlichter ueber dem Wasser, schwach und blass violett. Quadrate zur Kamera; INSTANCE_CUSTOM: x, y Eigenart, z Groesse, w Staerke.
// Sie ziehen langsam auf krummen Bahnen und atmen auf und ab, alles nur nach film_zeit.

#include "gemeinsam.gdshaderinc"

uniform float dunkel = 0.0;
varying flat vec2 art;
varying flat float stark;

void vertex() {
	vec4 e = INSTANCE_CUSTOM;
	float t = film_zeit;
	vec3 m = MODEL_MATRIX[3].xyz;
	m += vec3(sin(t * (0.13 + 0.10 * e.x) + e.y * 40.0), 0.0, cos(t * (0.11 + 0.10 * e.y) + e.x * 40.0)) * 0.55;
	m.y += 0.13 * sin(t * (0.45 + 0.3 * e.x) + e.y * 17.0) + 0.04 * sin(t * 1.3 + e.x * 60.0);
	stark = e.w * (0.35 + 0.65 * smoothstep(-0.5, 0.8, sin(t * (0.35 + 0.35 * e.y) + e.x * 30.0)));
	art = e.xy;
	vec4 v = VIEW_MATRIX * vec4(m, 1.0);
	// ganz nah vor der Linse verschwinden sie
	stark *= smoothstep(1.2, 2.6, length(v.xyz));
	// der Dunst schluckt sie zur Ferne hin
	stark *= exp(-0.012 * length(v.xyz));
	v.xy += VERTEX.xy * e.z;
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float hof = pow(max(1.0 - r, 0.0), 2.6);
	float kern = smoothstep(0.17, 0.05, r);
	vec3 farbe = mix(vec3(0.60, 0.42, 1.0), vec3(0.80, 0.66, 1.0), art.x);
	ALBEDO = (farbe * hof * 0.80 + vec3(1.30, 1.12, 1.60) * kern) * stark * mix(1.0, 0.75, dunkel);
}
