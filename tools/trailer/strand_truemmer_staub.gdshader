shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: Strohstaub, der beim Bersten der Attrappe herausfliegt (strand_truemmer.gd). Tafel zur Kamera, Groesse aus der Instanz.
// INSTANCE_CUSTOM: x Deckung, y eigener Anfang, z Alter (s), w Helligkeit.

#include "gemeinsam.gdshaderinc"

varying flat vec4 art;

void vertex() {
	art = INSTANCE_CUSTOM;
	vec3 m = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	VERTEX = m + vec3(VERTEX.xy * length(MODEL_MATRIX[0].xyz), 0.0);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float w = art.y * TAU + art.z * 1.6;
	vec2 q = mat2(vec2(cos(w), sin(w)), vec2(-sin(w), cos(w))) * p;
	float n = fbm2(q * 1.7 + art.y * 40.0 + vec2(0.0, art.z * 0.8), 4);
	// Halme im Staub: helle, laengliche Flecken
	float strich = smoothstep(0.66, 0.82, rau2(q * vec2(5.0, 17.0) + art.y * 90.0));
	float da = smoothstep(1.0, 0.25, length(p) + 0.9 * (n - 0.45)) * art.x;
	float a = da * (0.12 + 0.28 * strich);
	vec3 farbe = mix(vec3(0.42, 0.31, 0.17), vec3(0.88, 0.72, 0.42), clamp(n * 0.9 + 0.55 * strich + 0.25 * p.y * -1.0, 0.0, 1.0)) * art.w;
	ALBEDO = farbe * a;
	ALPHA = a;
}
