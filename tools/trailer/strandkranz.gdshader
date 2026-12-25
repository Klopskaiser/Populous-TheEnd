shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: Wasser am Koerper der Lamia. Schaumkranz um den Rumpf, Bugwelle, Ringwellen, auseinanderlaufendes Kielwasser entlang ihres
// Wegs und Schaumsaeume am Schwanz, wo er dicht unter dem Spiegel liegt. Liegt als duenne Schicht auf dem Wasser des Strands.

#include "gemeinsam.gdshaderinc"

uniform sampler2D spiegel : filter_linear, repeat_disable;     // r Wasserspiegel, g Sand
uniform vec3 feld;                // Mitte x, z, Breite
uniform vec4 weg[14];             // Rumpf vor 0, 0.13, ... s: x, z, Alter, Tempo
uniform vec4 schwanz[14];         // Schwanzlinie: x, z, halbe Breite, wie nah am Spiegel (0..1)
uniform vec2 fahrt;               // Laufrichtung
uniform float rumpf = 0.17;       // halbe Breite des Rumpfs am Spiegel
uniform float kraft = 1.0;
varying vec3 welt;

void vertex() {
	vec2 p = VERTEX.xz * feld.z + feld.xy;
	welt = vec3(p.x, texture(spiegel, UV).r + 0.006, p.y);
	VERTEX = welt;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(welt, 1.0);
}

// Abstand zum Kielwasser (x) und Alter an der naechsten Stelle (y)
vec2 kiel(vec2 p) {
	vec2 aus = vec2(9.0, 9.0);
	for (int i = 0; i < 13; i++) {
		vec2 a = weg[i].xy;
		vec2 ab = weg[i + 1].xy - a;
		float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.00001), 0.0, 1.0);
		float d = length(p - a - ab * t);
		if (d < aus.x) {
			aus = vec2(d, mix(weg[i].z, weg[i + 1].z, t));
		}
	}
	return aus;
}

float wellen(vec2 p) {
	float d = length(p - weg[0].xy);
	float ruck = weg[0].w;
	vec2 k = kiel(p);
	float h = 0.030 * sin((d - film_zeit * 0.75) * 21.0) * exp(-d * 1.55) * smoothstep(rumpf * 0.7, rumpf * 1.6, d);
	float bug = dot(normalize(p - weg[0].xy + 0.0001), fahrt);
	h += 0.055 * ruck * exp(-pow((d - rumpf - 0.09) / 0.07, 2.0)) * smoothstep(-0.1, 0.9, bug);
	// V des Kielwassers: der Kamm laeuft mit dem Alter nach aussen
	float kamm = (k.x - rumpf - 0.52 * k.y) / (0.055 + 0.05 * k.y);
	h += 0.045 * ruck * exp(-kamm * kamm) * exp(-k.y * 1.1);
	return h;
}

void fragment() {
	vec2 p = welt.xz;
	float grund = texture(spiegel, UV).g;
	float tief = texture(spiegel, UV).r - grund;
	float nass = smoothstep(0.0, 0.05, tief);
	float e = 0.02;
	float h = wellen(p);
	vec3 n = normalize(vec3(h - wellen(p + vec2(e, 0.0)), e * 0.9, h - wellen(p + vec2(0.0, e))));
	vec3 v = normalize(CAMERA_POSITION_WORLD - welt);
	float d = length(p - weg[0].xy);
	vec2 k = kiel(p);
	vec2 q = p - fahrt * film_zeit * 0.12;
	float n1 = fbm2(q * 9.0, 4) / 0.94;
	float n2 = fbm2(q * 27.0 + 5.0 * n1 + film_zeit * 0.4, 3) / 0.875;
	float netz = 1.0 - abs(2.0 * fbm2(q * 14.0 + 3.0 * n1 + vec2(0.0, film_zeit * 0.25), 3) / 0.875 - 1.0);
	float bug = dot(normalize(p - weg[0].xy + 0.0001), fahrt);
	float ruck = weg[0].w;
	float tiefe_hier = smoothstep(0.02, 0.14, tief);
	// Kranz am Rumpf, vorn dichter
	float s = exp(-pow((d - rumpf - 0.02 - 0.05 * n1) / (0.07 + 0.05 * bug * ruck), 2.0)) * (0.85 + 0.45 * smoothstep(-0.2, 0.9, bug) * ruck);
	// Schaumspur hinter ihr und Kaemme des V
	float breit = rumpf * 0.9 + 0.20 * k.y;
	s = max(s, 0.86 * smoothstep(breit + 0.10, breit - 0.08, k.x) * exp(-k.y * 0.95) * smoothstep(0.02, 0.25, k.y) * ruck);
	s = max(s, 0.95 * exp(-pow((k.x - rumpf - 0.52 * k.y) / (0.045 + 0.035 * k.y), 2.0)) * exp(-k.y * 1.25) * ruck);
	// Schwanz dicht unter dem Spiegel
	float w = 9.0;
	float nah = 0.0;
	for (int i = 0; i < 13; i++) {
		vec2 ab = schwanz[i + 1].xy - schwanz[i].xy;
		float t = clamp(dot(p - schwanz[i].xy, ab) / max(dot(ab, ab), 0.00001), 0.0, 1.0);
		float x = length(p - schwanz[i].xy - ab * t) - mix(schwanz[i].z, schwanz[i + 1].z, t);
		if (x < w) {
			w = x;
			nah = mix(schwanz[i].w, schwanz[i + 1].w, t);
		}
	}
	s = max(s, nah * 0.80 * exp(-pow((w - 0.015) / 0.045, 2.0)));
	s = max(s, nah * 0.30 * smoothstep(0.30, 0.05, w));
	float schaum = smoothstep(0.42, 0.78, s * 0.95 + 0.62 * (n1 - 0.5) + 0.45 * (n2 - 0.5)) * smoothstep(0.02, 0.25, s);
	schaum = max(schaum, 0.75 * smoothstep(0.74, 0.95, netz) * smoothstep(0.10, 0.45, s));
	schaum *= kraft * tiefe_hier;
	vec3 r = reflect(-v, n);
	float fres = 0.03 + 0.97 * pow(1.0 - max(dot(n, v), 0.0), 4.0);
	vec3 himmel = mix(vec3(0.74, 0.90, 0.97), vec3(0.18, 0.44, 0.74), smoothstep(0.0, 0.7, abs(r.y)));
	vec3 wasser = mix(vec3(0.02, 0.36, 0.42), himmel, clamp(fres * 1.4, 0.0, 1.0));
	wasser += vec3(1.0) * pow(max(dot(r, normalize(vec3(-0.75, 0.60, 0.22))), 0.0), 30.0) * 0.7;
	float a = clamp(length(n.xz) * 2.0, 0.0, 0.62) * kraft * tiefe_hier;
	vec3 weiss = mix(vec3(0.62, 0.82, 0.86), vec3(0.98, 1.0, 1.0), smoothstep(0.25, 0.75, n1 * 0.6 + n2 * 0.4 + dot(n.xz, vec2(-0.6, 0.2))));
	vec3 farbe = mix(wasser * a, weiss, schaum * 0.92);
	a = mix(a, 1.0, schaum * 0.92);
	float deckt = nass * smoothstep(0.5, 0.36, length(UV - 0.5));
	ALBEDO = farbe * deckt;
	ALPHA = clamp(a * deckt, 0.0, 1.0);
}
