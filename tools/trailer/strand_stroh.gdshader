shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

// Trailer Nr. 7: Stroh der Uebungspuppen und der Panzerattrappe (strand_floss.gd). COLOR.rgb Ton des Halms, COLOR.a wie weit er im Wind
// ausschlaegt. `brand` 0..1: verkohlt vom Rand her und faellt in sich zusammen, `glut` = wie hell die Raender glimmen.

#include "gemeinsam.gdshaderinc"

uniform float brand = 0.0;
uniform float glut = 0.0;
uniform float eigen = 0.0;
uniform float wind = 1.0;
uniform float nass = 0.0;         // im Regen: nasse, graue Asche statt tiefschwarzer Kohle
uniform float mitte = 1.2;        // Hoehe (m), zu der das verkohlte Stroh zusammensinkt
varying vec3 ort;

void vertex() {
	ort = VERTEX;
	float t = film_zeit * 2.6 + eigen + VERTEX.x * 2.0 + VERTEX.y * 3.0;
	VERTEX.xz += vec2(0.7 * sin(t) + 0.4 * sin(t * 2.3), 0.8 * cos(t * 1.2)) * 0.035 * COLOR.a * wind;
	float zu = brand * 0.34;
	VERTEX.xz -= VERTEX.xz * vec2(zu * 0.55, zu);
	VERTEX.y -= (VERTEX.y - mitte * 0.55) * zu * 0.45 * (1.0 - smoothstep(0.12, 0.35, abs(VERTEX.x))) * (1.0 - smoothstep(1.30, 1.58, ort.y)) + COLOR.a * brand * 0.10;
}

void fragment() {
	float n = rau3(ort * 7.0 + eigen) * 0.65 + rau3(ort * 19.0 - eigen) * 0.35;
	float weit = brand * 1.55 - n * 0.60 - 0.02;
	float kohle = smoothstep(0.0, 0.30, weit);
	float rand = smoothstep(-0.10, 0.02, weit) * (1.0 - smoothstep(0.06, 0.55, weit));
	vec3 farbe = pow(max(COLOR.rgb, vec3(0.0)), vec3(1.75)) * vec3(1.12, 1.08, 1.12) * (0.80 + 0.4 * rau3(ort * 40.0));
	farbe = mix(farbe, farbe * vec3(0.55, 0.36, 0.22), smoothstep(-0.25, 0.0, weit));
	ALBEDO = mix(farbe, vec3(0.022, 0.018, 0.017), kohle);
	ALBEDO += vec3(0.082, 0.066, 0.055) * nass * kohle * (0.4 + 1.2 * n);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;       // die Normale zeigt vom Buendel weg, auch auf der Rueckseite des Halms
	ROUGHNESS = 0.95;
	float flackert = 0.6 + 0.6 * rau3(vec3(ort.xy * 6.0, film_zeit * 5.0 + eigen));
	EMISSION = vec3(2.6, 0.55, 0.05) * glut * flackert * (rand + 0.16 * kohle * smoothstep(0.62, 0.8, n)) * step(0.004, brand);
}
