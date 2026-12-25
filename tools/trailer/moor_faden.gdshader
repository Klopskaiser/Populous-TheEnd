shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 8: feine Lichtfaeden. Band je Faden: VERTEX = Stelle am Koerper des Braves (dort loest er sich), UV.x = laengs 0..1, UV.y = Seite -1/1,
// COLOR = Zufall. Liegt mit render_priority ueber dem Dunst (100), der sonst das Licht nach der Tiefe des Hintergrunds verschluckt.

#include "moor_faden.gdshaderinc"

varying float hell;
varying float seite;
varying float zart;

void vertex() {
	vec4 z = COLOR;
	vec3 von = (figur * vec4(VERTEX, 1.0)).xyz;
	float geburt = beginn + aufloesen * 0.80 * moor_schwelle(VERTEX);
	float eile = 0.80 + 0.20 * z.w;
	float t = film_zeit - 20.0;
	float kopf = min(lauf(t - geburt, eile), 1.0);
	float ende = min(lauf(t - geburt - 0.46 - 0.12 * z.y, eile * 0.86), 1.0);
	float u = mix(ende, kopf, UV.x);
	vec3 p = bahn(von, z, u);
	vec3 q = bahn(von, z, min(u + 0.012, 1.0));
	vec3 r = bahn(von, z, max(u - 0.012, 0.0));
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	vec3 weg = (VIEW_MATRIX * vec4(q - r, 0.0)).xyz;
	vec2 quer = vec2(-weg.y, weg.x);
	quer /= max(length(quer), 1e-5);
	float punkt = -v.z * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);      // Groesse eines Bildpunkts dort
	float breit = max(0.0060 * (0.6 + 0.8 * z.x), punkt * 2.1);
	v.xy += quer * UV.y * breit;
	POSITION = PROJECTION_MATRIX * v;
	seite = UV.y;
	// spitz an beiden Enden, der Kopf heller; beim Ankommen vergeht er
	hell = smoothstep(0.0, 0.45, UV.x) * smoothstep(1.0, 0.90, UV.x) * (0.45 + 0.75 * UV.x * UV.x);
	hell *= smoothstep(0.004, 0.03, kopf - ende) * smoothstep(1.0, 0.80, u) * (0.30 + 0.80 * z.z * z.z);
	hell *= z.w < RINGS ? mix(1.0, 0.62, smoothstep(0.6, 0.8, u)) : 1.0;
	hell *= 1.0 - 0.6 * smoothstep(9.4, 10.2, t);          // ihre Augen haben den Schluss fuer sich
	float perle = 0.5 + 0.5 * sin(u * 70.0 - film_zeit * 9.0 + z.w * 40.0);
	hell *= 0.80 + 0.60 * pow(perle, 8.0);
	zart = clamp(0.0060 / breit, 0.35, 1.0);
}

void fragment() {
	float x = abs(seite);
	float kern = exp(-x * x * 22.0);
	float hof = exp(-x * x * 4.0) * (1.0 - x);
	float a = hell * (0.95 * kern + 0.62 * hof) * mix(0.75, 1.0, zart);
	vec3 col = mix(vec3(0.50, 0.12, 1.05), vec3(1.55, 1.20, 1.90), kern * clamp(hell * 1.2, 0.0, 1.0));
	ALBEDO = col * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
