shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, depth_draw_never;

// Trailer Nr. 6: Aschehimmel ueber dem Glutpfad, von unten gluehend; die blaue Sonne steht hinter Schleiern.

#include "gemeinsam.gdshaderinc"

uniform vec3 sonne = vec3(0.35, 0.30, -0.9);
uniform vec3 berg = vec3(-0.5, 0.36, -0.8);
uniform float groesse = 0.15;
varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

void fragment() {
	vec3 d = normalize(dir);
	vec3 s = normalize(sonne);
	float h = max(d.y, 0.0);
	float w = acos(clamp(dot(d, s), -1.0, 1.0));
	vec3 col = mix(vec3(0.62, 0.20, 0.07), vec3(0.30, 0.075, 0.055), smoothstep(0.0, 0.16, h));
	col = mix(col, vec3(0.085, 0.030, 0.050), smoothstep(0.10, 0.55, h));
	float zum = max(dot(d, normalize(berg)), 0.0);
	col += vec3(0.75, 0.20, 0.03) * (pow(zum, 40.0) * 0.55 + pow(zum, 7.0) * 0.16);
	// die Sonne
	float rau = fbm3(d * 26.0 + 1.6 * vec3(rau3(d * 21.0), rau3(d.yzx * 19.0 + 5.0), rau3(d.zxy * 23.0 + 9.0)), 5);
	vec3 ball = mix(vec3(0.20, 0.46, 1.05), vec3(0.42, 0.72, 1.30), smoothstep(0.25, 0.75, rau));
	float scheibe = 1.0 - smoothstep(groesse - 0.006, groesse + 0.004, w);
	col += vec3(0.10, 0.20, 0.55) * (0.95 * exp(-max(w - groesse, 0.0) * 8.0) + 0.30 * exp(-max(w - groesse, 0.0) * 2.4));
	col = mix(col, ball, scheibe);
	// zwei Lagen Aschewolken: Unterseite gluehend, vor der Sonne blau durchscheinend
	for (int i = 0; i < 2; i++) {
		float fi = float(i);
		vec2 p = d.xz / (h + 0.16 + 0.10 * fi) * (1.5 - 0.5 * fi) + vec2(film_zeit * 0.012, film_zeit * 0.02) * (1.0 + fi) + fi * 19.0;
		vec2 wirr = vec2(fbm2(p * 1.3, 3), fbm2(p * 1.3 + 8.0, 3)) * 1.1;
		float n = fbm2(p * 1.25 + wirr, 7);
		float n2 = fbm2(p * 1.25 + wirr + vec2(0.0, 0.16), 5);
		float deck = smoothstep(0.40 + 0.05 * fi, 0.66, n) * smoothstep(0.015, 0.12, h);
		vec3 dunkel = mix(vec3(0.120, 0.050, 0.052), vec3(0.040, 0.022, 0.036), smoothstep(0.05, 0.6, h));
		vec3 glut = mix(vec3(0.85, 0.27, 0.07), vec3(0.36, 0.085, 0.060), smoothstep(0.04, 0.5, h)) * (0.75 + 0.9 * pow(zum, 6.0));
		vec3 ton = mix(dunkel, glut, clamp(0.30 + (n2 - n) * 4.5, 0.0, 1.0));
		ton += vec3(0.16, 0.34, 0.95) * exp(-max(w - groesse * 0.6, 0.0) * 7.0) * (1.0 - smoothstep(0.55, 0.85, n)) * 0.9;
		col = mix(col, ton, deck * (0.80 + 0.12 * fi) * mix(1.0, 0.62, scheibe));
	}
	col = mix(vec3(0.60, 0.20, 0.075), col, smoothstep(-0.02, 0.05, d.y));
	ALBEDO = pow(max(col, vec3(0.0)), vec3(1.7)) * 0.95;
}
