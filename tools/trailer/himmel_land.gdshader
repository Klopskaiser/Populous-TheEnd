shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, depth_draw_never;

// Trailer, Einstellung 2: Taghimmel der Furtwacht mit der riesigen blauen Sonne hinter Dunst und Wolken.

#include "gemeinsam.gdshaderinc"

uniform vec3 sonne = vec3(0.6, 0.5, -0.5);
uniform float groesse = 0.262;   // Halbmesser der Sonne in rad, wie im All
varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

void fragment() {
	vec3 d = normalize(dir);
	float h = max(d.y, 0.0);
	vec3 col = mix(vec3(0.44, 0.61, 0.88), vec3(0.09, 0.24, 0.62), pow(smoothstep(0.0, 0.75, h), 0.65));
	float w = acos(clamp(dot(d, normalize(sonne)), -1.0, 1.0));
	col += vec3(0.20, 0.32, 0.45) * exp(-max(w - groesse, 0.0) * 5.0);
	float rau = fbm3(d * 52.0 + film_zeit * 0.01, 5);
	vec3 ball = mix(vec3(0.17, 0.45, 0.95), vec3(0.27, 0.56, 1.0), smoothstep(0.25, 0.75, rau)) + 0.12 * smoothstep(0.75, 1.0, w / groesse);
	col = mix(col, ball, (1.0 - smoothstep(groesse - 0.010, groesse + 0.006, w)) * 0.92);
	// Wolken als ebene Schicht, zum Horizont hin gestaucht
	vec2 p = d.xz / (h + 0.10);
	float n = fbm2(p * 1.15 + vec2(film_zeit * 0.006, 3.0), 7);
	float n2 = fbm2((p + normalize(sonne).xz * 0.10) * 1.15 + vec2(film_zeit * 0.006, 3.0), 5);
	float a = smoothstep(0.55, 0.80, n) * smoothstep(0.0, 0.16, h) * mix(0.10, 1.0, smoothstep(groesse * 0.8, groesse * 1.5, w));
	vec3 wolke = mix(vec3(0.58, 0.68, 0.86), vec3(0.98, 0.99, 1.0), clamp(0.62 + (n - n2) * 4.5, 0.0, 1.0));
	col = mix(col, wolke, a * 0.88);
	col = mix(vec3(0.50, 0.65, 0.89), col, smoothstep(-0.02, 0.12, d.y));
	ALBEDO = col;
}
