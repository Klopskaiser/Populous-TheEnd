// Trailer Nr. 8: Himmel ueber dem Spiegelmoor je Richtung (Kuppel und Ferne im Dunst nehmen dieselben Farben).
#include "gemeinsam.gdshaderinc"

uniform vec3 sonne = vec3(0.20, 0.20, -0.95);
uniform float groesse = 0.115;
uniform float dunkel = 0.0;        // 0..1, zum Schluss hin wird es dunkler
const vec3 DUNST = vec3(0.42, 0.305, 0.62);

// mit_scheibe 0: nur Himmel und Schein (Dunst schaut in eine verbogene Richtung, dort stuende sonst eine zweite, verzerrte Sonne)
vec3 moor_himmel(vec3 d, float mit_scheibe) {
	float h = max(d.y, 0.0);
	vec3 col = mix(DUNST, vec3(0.235, 0.165, 0.43), smoothstep(0.02, 0.42, h));
	col = mix(col, vec3(0.075, 0.050, 0.19), smoothstep(0.30, 1.0, h));
	// lange, flache Schleier
	vec2 q = d.xz / (h + 0.12);
	float n = fbm2(q * vec2(0.55, 1.5) + vec2(film_zeit * 0.012, 0.0), 5) / 0.94;
	float schleier = smoothstep(0.42, 0.72, n) * smoothstep(0.015, 0.12, h);
	col = mix(col, vec3(0.58, 0.42, 0.76), schleier * 0.42);
	float w = acos(clamp(dot(d, normalize(sonne)), -1.0, 1.0));
	col += vec3(0.24, 0.27, 0.36) * exp(-max(w - groesse, 0.0) * 4.5);
	float scheibe = smoothstep(groesse + 0.004, groesse - 0.004, w);
	float r = clamp(w / groesse, 0.0, 1.0);
	vec3 sonnig = mix(vec3(0.88, 0.95, 1.0), vec3(0.52, 0.72, 1.0), r * r);
	col = mix(col, sonnig * 1.05, scheibe * mix(0.92, 0.45, schleier) * smoothstep(-0.01, 0.06, d.y) * mit_scheibe);
	return col * mix(1.0, 0.34, dunkel);
}
