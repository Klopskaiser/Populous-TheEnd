shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Trailer Nr. 8: dunkles, altes Holz des Lesepults. Faser im Teil selbst: an den Wangen (Normale quer) nach vorn, sonst quer ueber das Pult.

#include "gemeinsam.gdshaderinc"

varying vec3 ort;
varying vec3 n;

float faser(vec2 p) {
	float weich = fbm2(vec2(p.x * 5.0, p.y * 26.0), 3);
	return 0.6 * rau2(vec2(p.x * 7.0 + 3.0 * weich, p.y * 190.0 + 7.0 * weich)) + 0.4 * rau2(vec2(p.x * 16.0, p.y * 420.0));
}

void vertex() {
	ort = VERTEX;
	n = NORMAL;
}

void fragment() {
	vec2 p = abs(n.x) > 0.7 ? ort.zy : vec2(ort.x, ort.y * 1.3 - ort.z);
	float f = faser(p);
	float grob = fbm3(ort * vec3(9.0, 14.0, 9.0), 3);
	vec3 c = mix(vec3(0.030, 0.017, 0.014), vec3(0.135, 0.084, 0.064), clamp(f * 0.75 + grob * 0.55 - 0.12, 0.0, 1.0));
	// blank gegriffene Kanten
	float kante = 1.0 - smoothstep(0.90, 0.995, max(abs(n.x), max(abs(n.y), abs(n.z))));
	c = mix(c, vec3(0.235, 0.140, 0.090), kante * 0.35 * smoothstep(0.35, 0.6, grob));
	// alt: Schmutz in Flecken, nach unten zu ein Anflug von Moos
	float fleck = fbm3(ort * 5.0 + 9.0, 4);
	c *= 0.55 + 0.95 * smoothstep(0.25, 0.65, fleck);
	c = mix(c, vec3(0.060, 0.072, 0.034) * (0.5 + f), 0.65 * smoothstep(0.50, 0.66, fleck + 0.30 * smoothstep(1.02, 0.84, ort.y) + 0.12 * (f - 0.5)));
	ALBEDO = c;
	ROUGHNESS = mix(0.50, 0.78, f);
	SPECULAR = 0.35;
}
