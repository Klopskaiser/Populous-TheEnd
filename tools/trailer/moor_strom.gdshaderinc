// Trailer Nr. 8: die Bahn eines Lichtstroms, gemeinsam fuer Koerper und Funken. 64 Punkte in gleichen Abstaenden, moor_licht.gd setzt sie je Bild.
// s = Laenge auf der Bahn, f = s - fluss: was mitzieht, haengt nur an f. Beim grossen Strom ist s im Bild gemessen, strom_mass(s) = Meter je s.
#include "gemeinsam.gdshaderinc"

uniform vec4 bahn[64];             // Ort, w = Dicke (m, Streuung der Glocke)
uniform vec3 quer[64];             // Querrichtung, laengs der Bahn ohne Verdrehen mitgenommen
uniform float lang = 8.0;
uniform float kopf = 0.0;          // so weit ist die Spitze (m)
uniform float ende = 0.0;          // hier hoert er hinten auf
uniform float fluss = 0.0;         // so weit ist der Inhalt gezogen
uniform float kraft = 1.0;
uniform float stoss[12];           // Orte (m) der hellen Stoesse: je Aufgeloestem einer

vec4 strom_ort(float s) {
	float u = clamp(s / lang, 0.0, 1.0) * 63.0;
	int i = min(int(u), 62);
	return mix(bahn[i], bahn[i + 1], u - float(i));
}

vec3 strom_quer(float s) {
	float u = clamp(s / lang, 0.0, 1.0) * 63.0;
	int i = min(int(u), 62);
	return mix(quer[i], quer[i + 1], u - float(i));
}

vec3 strom_richtung(float s) {
	float h = lang / 63.0;
	return normalize(strom_ort(min(s + h, lang)).xyz - strom_ort(max(s - h, 0.0)).xyz);
}

float strom_mass(float s) {
	float h = lang / 63.0;
	float a = max(s - h, 0.0);
	float b = min(s + h, lang);
	return max(distance(strom_ort(a).xyz, strom_ort(b).xyz) / max(b - a, 1e-4), 1e-3);
}

float strom_stoss(float s) {
	float a = 0.0;
	for (int i = 0; i < 12; i++) {
		float d = (s - stoss[i]) / 0.42;
		a += exp(-d * d);
	}
	return min(a, 1.0);
}

// Dicke an der Stelle s: schwillt mit dem Fluss an und ab, vorn und hinten laeuft er weich aus
float strom_dick(float s) {
	float f = s - fluss;
	float d = strom_ort(s).w * (0.74 + 0.52 * rau2(vec2(f * 1.7, 3.0)) + 0.10 * sin(film_zeit * 2.6 - s * 0.8));
	d *= 1.0 + 0.30 * strom_stoss(s);
	return d * sqrt(smoothstep(0.0, 0.50, kopf - s)) * sqrt(smoothstep(0.0, 0.45, s - ende));
}
