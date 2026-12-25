// Trailer Nr. 8: die Bahn des Lichts vom Altar zur Fuchsmagierin, gemeinsam fuer Faeden und Funken. Vom Koerper steigt es auf, zieht im Bogen
// zu ihr, legt sich einmal um sie (Brust und Taille, nie vor das Gesicht) und vergeht vor ihrer Brust.
#include "moor_aufloesen.gdshaderinc"

uniform mat4 figur;                // Lage des Braves
uniform vec3 mitte;                // ihre Hochachse, y = Mitte der Kreise
uniform vec3 ziel;                 // vor ihrer Brust
uniform float beginn = 5.9;        // s
uniform float aufloesen = 1.1;
uniform float faden = 1.3;
const float BOGEN = 0.72;          // Anteil der Bahn bis zu ihr, danach um sie herum
const float WINKEL = 2.75;         // hier trifft es auf sie (rad um die Hochachse, 0 = +x, PI/2 = +z = vorn)
const float RINGS = 0.42;          // Anteil der Faeden, die sich um sie legen; die anderen ziehen gerade zu ihrer Brust

vec3 schraube(float v, vec4 z) {
	// v 0..1: an ihrer Seite vorbei, vorn herum, hinten herum und zurueck, enger werdend; jeder Faden in seiner eigenen, nach vorn geneigten Ebene
	float w = WINKEL - v * 5.6;
	float r = mix(0.42 + 0.12 * z.x, 0.27, smoothstep(0.1, 0.9, v));
	vec3 p = mitte + vec3(cos(w) * r, 0.26 * (z.y - 0.5) + 0.14 * v - r * ((0.04 + 0.26 * z.z) * sin(w) + 0.5 * (z.x - 0.5) * cos(w)), sin(w) * r);
	return mix(p, ziel + 0.06 * (z.xyw - 0.5), smoothstep(0.72, 1.0, v));
}

vec3 bahn(vec3 von, vec4 z, float u) {
	vec3 weh = vec3(sin(film_zeit * 1.3 + z.x * 9.0 + u * 7.0), sin(film_zeit * 1.1 + z.y * 9.0 + u * 6.0), cos(film_zeit * 0.9 + z.z * 9.0 + u * 8.0));
	float bogen = z.w < RINGS ? BOGEN : 1.0;
	if (u > bogen) {
		return schraube((u - bogen) / (1.0 - bogen), z) + weh * 0.015 * smoothstep(1.0, 0.8, u);
	}
	float t = u / bogen;
	vec3 an = ziel + 0.10 * (z.xyz - 0.5);
	vec3 c = ziel + vec3(-0.75, 0.10 + 0.55 * (z.y - 0.5), -0.05 + 0.5 * z.x);
	if (bogen < 1.0) {
		an = schraube(0.0, z);
		c = an - normalize(schraube(0.03, z) - an) * 0.9;
	}
	vec3 b = von + vec3(0.15 + 0.8 * (z.x - 0.5), 0.85 + 0.85 * z.y, 0.45 + 0.8 * (z.z - 0.5));
	float s = 1.0 - t;
	vec3 p = von * s * s * s + 3.0 * b * s * s * t + 3.0 * c * s * t * t + an * t * t * t;
	return p + weh * mix(0.015, 0.05, sin(t * 3.14159)) * smoothstep(0.02, 0.25, u);
}

// Wie weit das Licht einer Stelle gekommen ist (0..1 auf der Bahn, darueber angekommen); erst zoegernd, dann ziehend
float lauf(float seit, float eile) {
	float x = max(seit, 0.0) / (faden * eile);
	return x < 1.0 ? x * x * (1.9 - 0.9 * x) : 1.0 + (x - 1.0) * 1.1;
}
