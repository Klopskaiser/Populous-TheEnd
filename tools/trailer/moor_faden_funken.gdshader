shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 8: Lichtpunkte, in die der Brave zerfaellt. VERTEX = Stelle am Koerper, UV = Ecke -1..1, COLOR = Zufall. Erst haengen sie einen
// Augenblick, wo er stand, und steigen; ein Teil verglueht, der andere wandert auf derselben Bahn wie die Faeden zu ihr.

#include "moor_faden.gdshaderinc"

varying float hell;
varying vec2 ecke;

void vertex() {
	vec4 z = COLOR;
	vec3 von = (figur * vec4(VERTEX, 1.0)).xyz;
	float geburt = beginn + aufloesen * 0.92 * moor_schwelle(VERTEX);
	float t = film_zeit - 20.0 - geburt;
	bool wandert = z.w < 0.55;
	vec3 p;
	float u = 0.0;
	if (wandert) {
		u = lauf(t - 0.10 * z.x, 0.86 + 0.32 * z.w);
		p = bahn(von, z, min(u, 1.0));
		hell = smoothstep(0.0, 0.05, t) * smoothstep(1.0, 0.88, u);
	} else {
		vec3 dreh = vec3(rau3(von * 3.0 + film_zeit * 0.5), rau3(von * 3.0 + 7.0 + film_zeit * 0.5), rau3(von * 3.0 + 15.0 + film_zeit * 0.5)) - 0.5;
		p = von + vec3(0.0, 0.16 * t + 0.34 * t * t, 0.0) + dreh * 0.55 * t;
		hell = smoothstep(0.0, 0.05, t) * smoothstep(0.55 + 0.75 * z.x, 0.10, t);
	}
	hell *= 0.55 + 0.45 * sin(film_zeit * (7.0 + 9.0 * z.y) + z.x * 40.0);
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	float punkt = -v.z * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float gross = 0.011 + 0.017 * z.z * z.z * z.z;
	gross *= wandert ? mix(1.0, 0.62, smoothstep(0.2, 0.8, u)) : 1.0;
	float da = max(gross, punkt * 2.0);
	hell *= clamp(gross * gross / (da * da), 0.25, 1.0);
	v.xy += UV * da;
	ecke = UV;
	POSITION = hell > 0.004 ? PROJECTION_MATRIX * v : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float r = length(ecke);
	float kern = exp(-r * r * 26.0);
	float hof = exp(-r * r * 5.0) * smoothstep(1.0, 0.6, r);
	float a = hell * (kern + 0.42 * hof);
	ALBEDO = mix(vec3(0.52, 0.14, 1.08), vec3(1.8, 1.45, 2.1), kern) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
