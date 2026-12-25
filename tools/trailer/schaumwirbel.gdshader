shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// Trailer Nr. 7: bis zu drei Schaumwirbel auf einem Netz ueber dem Wasserspiegel: eingedellte Flaeche, spiralige Schaumarme, Leuchten der
// Perle in der Mitte, Ringwellen vom Aufschlag. Alles in Weltmassen; strand_sturm.gd gibt Lage, Halbmesser und Drehung vor.

#include "gemeinsam.gdshaderinc"

uniform sampler2D spiegel : filter_linear, repeat_disable;     // r Wasserspiegel, g Sand
uniform vec3 feld;                // Mitte x, z, Breite des Netzes
uniform vec4 wirbel[3];           // x, z, Halbmesser, Drehung
uniform vec4 stand[3];            // Delle, Schaum, Leuchten, Alter des Aufschlags (s, < 0: noch keiner)
uniform vec3 perle = vec3(0.16, 1.0, 0.62);
uniform float fein = 1.0;         // Zellen des Schaums je Halbmesser
uniform float hell = 1.0;
uniform float ganz = 1.0;
uniform sampler2D tiefe : hint_depth_texture, filter_nearest;
varying vec3 welt;

float delle(vec2 p) {
	float s = 0.0;
	for (int i = 0; i < 3; i++) {
		float d = length(p - wirbel[i].xy);
		float r = max(wirbel[i].z, 0.001);
		float x = d / r;
		float a = atan(p.y - wirbel[i].y, p.x - wirbel[i].x);
		float arm = cos(3.0 * (a - wirbel[i].w + 2.3 * log(x + 0.08)));
		s += stand[i].x * r * (-0.30 * exp(-x * x * 6.5) + 0.11 * exp(-(x - 0.80) * (x - 0.80) * 14.0) + 0.030 * arm * smoothstep(0.1, 0.35, x) * smoothstep(1.25, 0.6, x));
		float alt = stand[i].w;
		if (alt > 0.0 && alt < 2.2) {
			float lauf = 0.62 * alt + 0.03;
			float q = (d - lauf) / (0.045 + 0.05 * alt);
			s += 0.017 * exp(-q * q * 0.5) * cos(q * 2.6) * exp(-alt * 1.5) * smoothstep(0.0, 0.05, alt);
			q = (d - lauf * 0.62) / (0.035 + 0.04 * alt);
			s += 0.010 * exp(-q * q * 0.5) * cos(q * 2.6) * exp(-alt * 1.8);
		}
	}
	return s;
}

void vertex() {
	vec2 p = VERTEX.xz * feld.z + feld.xy;
	welt = vec3(p.x, texture(spiegel, UV).r + delle(p) * ganz + 0.004, p.y);
	VERTEX = welt;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(welt, 1.0);
}

void fragment() {
	vec2 p = welt.xz;
	float grund = texture(spiegel, UV).g;
	float nass = smoothstep(0.004, 0.045, texture(spiegel, UV).r - grund);
	float e = 0.012 * max(1.0, feld.z / 3.0);
	float h = delle(p);
	vec3 n = normalize(vec3(h - delle(p + vec2(e, 0.0)), e * 0.80, h - delle(p + vec2(0.0, e))));
	vec3 v = normalize(CAMERA_POSITION_WORLD - welt);
	float schaum = 0.0;
	float koerper = 0.0;
	float glut = 0.0;
	float kern = 0.0;
	float licht = 0.0;
	for (int i = 0; i < 3; i++) {
		vec2 o = p - wirbel[i].xy;
		float r = max(wirbel[i].z, 0.001);
		float d = length(o);
		float x = d / r;
		if (x > 2.6 && d > 1.5) {
			continue;
		}
		float a = atan(o.y, o.x);
		// Log-Spirale: aussen haengt das Muster nach, der Schaum zieht nach innen
		float ps = a - wirbel[i].w + 2.3 * log(x + 0.08);
		vec2 k = vec2(cos(ps), sin(ps));
		float zug = log(x + 0.10) * 2.4 + film_zeit * 0.55;
		float n1 = fbm3(vec3(k * 1.7 * fein, zug * 1.3) + float(i) * 7.3, 3) / 0.875;
		float n2 = fbm3(vec3(k * 5.5 * fein, zug * 3.6) + float(i) * 3.1 + 20.0, 3) / 0.875;
		float arm = pow(0.5 + 0.5 * cos(3.0 * ps + 2.6 * (n1 - 0.5)), 2.1);
		float huelle = smoothstep(1.18, 0.62, x + 0.35 * (n1 - 0.5));
		float dicht = arm * 1.05 + 1.0 * (n2 - 0.5) + 0.35 * (n1 - 0.5) + 0.55 * exp(-pow((x - 0.24) / 0.11, 2.0)) - 0.10;
		float f = smoothstep(0.40, 0.66, dicht) * huelle * smoothstep(0.03, 0.13, x);
		// duenne Faeden zwischen den Armen
		f = max(f, 0.38 * smoothstep(0.88, 0.98, 1.0 - abs(2.0 * n2 - 1.0)) * huelle);
		// Aufschlag: ein kurzer Schaumfleck
		float alt = stand[i].w;
		if (alt > 0.0) {
			f = max(f, smoothstep(0.42, 0.62, n2 + 0.30 * exp(-pow((d - 0.05 - 0.28 * alt) / 0.05, 2.0)) - 0.05) * exp(-alt * 2.4) * smoothstep(0.34, 0.10, d));
		}
		schaum = max(schaum, f * stand[i].y);
		koerper = max(koerper, smoothstep(1.30, 0.50, x) * clamp(stand[i].x * 1.6, 0.0, 1.0));
		kern = max(kern, exp(-x * x * 5.0) * stand[i].x);
		float s = stand[i].z;
		glut += s * (0.95 * exp(-d * d / (0.0030 + 0.018 * r)) + 0.15 * exp(-d / (0.05 + 0.34 * r)));
		licht += s * exp(-d / (0.10 + 0.60 * r));
	}
	float wellig = clamp(length(n.xz) * 3.0, 0.0, 1.0) * smoothstep(1.9, 1.0, length((p - feld.xy) / feld.z) * 4.0);
	float fres = 0.04 + 0.96 * pow(1.0 - max(dot(n, v), 0.0), 4.0);
	vec3 r = reflect(-v, n);
	vec3 himmel = mix(vec3(0.70, 0.88, 0.96), vec3(0.16, 0.42, 0.74), smoothstep(0.0, 0.75, abs(r.y)));
	vec3 wasser = mix(vec3(0.030, 0.36, 0.42), vec3(0.002, 0.060, 0.105), clamp(kern * 1.1 + 0.45 * koerper, 0.0, 1.0));
	wasser = mix(wasser, himmel, clamp(fres, 0.0, 0.85) * (1.0 - 0.7 * max(kern, 0.8 * koerper))) * hell;
	wasser += vec3(0.95, 1.0, 1.0) * pow(max(dot(r, normalize(vec3(-0.75, 0.60, 0.22))), 0.0), 40.0) * 0.8 * hell;
	float a = clamp(max(koerper * 0.95, wellig * 0.55), 0.0, 1.0);
	vec3 weiss = mix(vec3(0.60, 0.80, 0.83), vec3(0.98, 1.0, 0.99), smoothstep(-0.25, 0.55, dot(n, normalize(vec3(-0.65, 0.65, 0.22))) - 0.25)) * 0.96 * hell;
	weiss = mix(weiss, weiss * 0.55 + perle * 0.75, clamp(licht * 0.45, 0.0, 0.6));
	vec3 farbe = mix(wasser * a, weiss, schaum * 0.95);
	a = mix(a, 1.0, schaum * 0.95);
	farbe += perle * glut * (1.0 - 0.55 * schaum) * 1.25 + vec3(0.75, 1.0, 0.92) * pow(clamp(glut, 0.0, 1.6), 3.0) * 0.40;
	// Eigene Tiefenpruefung: die Delle liegt unter dem Spiegel des Strands, soll aber nicht davon verdeckt werden
	float z = texture(tiefe, SCREEN_UV).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float vorn = -w.z / w.w - length((VIEW_MATRIX * vec4(welt, 1.0)).z);
	float frei = smoothstep(-0.10 - 2.6 * max(-h, 0.0), -0.04 - 2.6 * max(-h, 0.0), vorn);
	float rand = smoothstep(0.5, 0.42, max(abs(UV.x - 0.5), abs(UV.y - 0.5)));
	float deckt = frei * nass * rand * ganz;
	ALBEDO = farbe * deckt;
	ALPHA = clamp(a * deckt, 0.0, 1.0);
}
