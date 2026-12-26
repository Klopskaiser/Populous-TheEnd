shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Trailer Nr. 8: die Steine der Ritualkammer (und die Rinde der toten Baeume). Fels dreifach aufgetragen, Kerben, Risse, Flechten, unten Moos und
// Naesse, auf Wunsch eingemeisselte Zeichen, die violett gluehen. UV = Meter um den Stein und Meter ueber dem Fuss; `zeichen` = Reihe der Zeichen
// (Mitte u, von v, bis v, Groesse); `siegel` = das Stammeszeichen (Mitte u, Mitte v, Halbmesser); `platten` = Bodenplatten mit Fugen um die Mitte.

#include "gemeinsam.gdshaderinc"

uniform sampler2D fels : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stamm : filter_linear_mipmap, repeat_disable;
uniform vec3 ton = vec3(1.0);
uniform float moos = 0.7;
uniform float dichte = 0.55;
uniform float kerben = 0.0;            // behauene Oberflaeche: Meisselspuren, feine Risse
uniform float flechten = 0.0;
uniform float platten = 0.0;
uniform float einzel = 0.0;            // jeder Stein (Instanz) ein eigener Ton
uniform vec4 zeichen = vec4(0.0, 0.0, 0.0, 0.0);
uniform float ringsum = 0.0;           // 1: die Zeichen laufen waagerecht um (Altar, Stufe)
uniform vec3 siegel = vec3(0.0);
uniform vec3 glut_farbe = vec3(0.62, 0.20, 1.0);
uniform float glut = 1.0;
varying vec3 welt;
varying vec3 n;
varying float eigen;
varying vec3 innen;                     // Ort und Normale im Stein selbst
varying vec3 innen_n;

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	innen = VERTEX;
	innen_n = NORMAL;
	eigen = h12(MODEL_MATRIX[3].xz * 5.3 + MODEL_MATRIX[3].y * 9.1);
}

float strich(vec2 p, vec2 a, vec2 b) {
	vec2 d = b - a;
	return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0));
}

// Ein Zeichen im Feld -0.5..0.5: vier Striche zwischen neun Punkten, immer mit einem Stab
float zeichen_abstand(vec2 p, float nr) {
	float d = strich(p, vec2(0.0, -0.36), vec2(0.0, 0.36));
	for (int i = 0; i < 3; i++) {
		float a = h12(vec2(nr, float(i) + 0.5));
		float b = h12(vec2(nr + 7.3, float(i) + 3.5));
		vec2 von = vec2(0.0, floor(a * 3.0) * 0.30 - 0.30);
		vec2 bis = vec2(b < 0.5 ? -0.27 : 0.27, floor(fract(a * 7.0) * 3.0) * 0.30 - 0.30);
		d = min(d, strich(p, von, bis));
	}
	return d;
}

// Hoehe der feinen Oberflaeche: Korn, Meisselspuren, Risse
float relief(vec3 p) {
	float h = 0.55 * fbm3(p * 13.0, 3);
	if (kerben > 0.0) {
		vec3 q = vec3(p.x + p.z, p.y + 0.55 * (p.x - p.z), p.z - p.x);
		float wo = smoothstep(0.40, 0.62, rau3(p * 2.3 + 5.0));
		h += kerben * 0.50 * wo * rau3(q * vec3(6.0, 34.0, 6.0));
		float riss = abs(fbm3(p * vec3(1.5, 0.9, 1.5) + 0.05 * rau3(p * 14.0) + 21.0, 3) - 0.43);
		h -= kerben * 0.95 * smoothstep(0.012, 0.001, riss) * smoothstep(0.45, 0.60, rau3(p * 1.1 + 31.0));
	}
	return h;
}

// Flechten: runde Flecken verschiedener Groesse in Zellen; Rueckgabe Deckung und Kennzahl
vec2 flechte(vec2 p) {
	vec2 aus = vec2(0.0);
	vec2 z0 = floor(p);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 z = z0 + vec2(float(i), float(j));
			float a = h12(z + 0.31);
			vec2 m = z + vec2(h12(z + 3.7), h12(z + 8.9));
			float r = 0.62 * a * a;
			float d = length(p - m) + 0.30 * (fbm2(p * 5.0, 3) - 0.44);
			float da = smoothstep(r, r - 0.10, d) * mix(1.0, 0.62, smoothstep(r * 0.7, r * 0.25, d)) * step(0.30, a);
			if (da > aus.x) {
				aus = vec2(da, h12(z + 5.5));
			}
		}
	}
	return aus;
}

void fragment() {
	// was unter Wasser steckt, sieht die gespiegelte Kamera nicht
	if (CAMERA_POSITION_WORLD.y < 0.0 && welt.y < 0.0) {
		discard;
	}
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	float weit = length(VERTEX);
	vec3 p = welt * dichte;
	vec3 c = texture(fels, p.zy).rgb * w.x + texture(fels, p.xz).rgb * w.y + texture(fels, p.xy).rgb * w.z;
	float r = fbm3(welt * 1.6, 4);
	float h = relief(welt);
	float fein = fbm3(welt * 11.0, 3);
	c *= (0.50 + 0.80 * r) * (0.70 + 0.65 * fein);
	c = mix(vec3(dot(c, vec3(0.33))), c, 0.45) * vec3(0.93, 0.90, 1.03);
	c *= mix(1.0, 0.72 + 0.62 * eigen, einzel);
	// Bruchsteine: dunkel zu den Fugen hin
	vec3 a = abs(innen);
	float zweit = a.x + a.y + a.z - max(a.x, max(a.y, a.z)) - min(a.x, min(a.y, a.z));
	c *= 1.0 - einzel * 0.72 * smoothstep(0.66, 0.97, zweit + (fein - 0.45) * 0.12);
	vec3 nw = n;
	float nah = smoothstep(26.0, 7.0, weit);
	if (nah > 0.0) {
		float e = clamp(weit * 0.0012, 0.004, 0.02);
		vec3 g = vec3(relief(welt + vec3(e, 0.0, 0.0)), relief(welt + vec3(0.0, e, 0.0)), relief(welt + vec3(0.0, 0.0, e))) - h;
		g = g / e * mix(0.014, 0.020, kerben);
		g -= n * dot(g, n);
		nw = normalize(n - clamp(g, vec3(-0.6), vec3(0.6)) * nah);
	}
	c *= mix(1.0, 0.62 + 0.75 * clamp(h, 0.0, 1.0), kerben);
	float fuge = 0.0;
	if (platten > 0.5) {
		float rad = length(welt.xz);
		float win = atan(welt.z, welt.x) + PI;
		float oben_auf = step(0.5, n.y);
		float ring = rad > 4.42 ? 9.0 : floor((rad - 1.10) / 0.83);
		float viele = ring > 8.0 ? 22.0 : 9.0 + 5.0 * max(ring, 0.0);
		float a = win / TAU * viele + h12(vec2(ring, 2.0));
		float zelle = floor(a) + 40.0 * ring;
		float versatz = (h12(vec2(zelle, 4.0)) - 0.5) * 0.30;
		float quer = (0.5 - abs(fract(a) - 0.5)) / viele * TAU * rad;
		float laengs = (rad - 1.10) / 0.83;
		laengs = ring > 8.0 ? 1.0 : (0.5 - abs(fract(laengs) - 0.5)) * 0.83;
		float d = min(quer, mix(1.0, laengs, oben_auf)) + (fein - 0.45) * 0.030 + (r - 0.47) * 0.03;
		fuge = smoothstep(0.026, 0.008, d);
		c *= (0.76 + 0.50 * h12(vec2(zelle, 7.7))) * mix(1.0, 0.70, smoothstep(0.09, 0.02, d));
		nw = normalize(nw + oben_auf * vec3(h12(vec2(zelle, 1.1)) - 0.5, 0.0, h12(vec2(zelle, 2.2)) - 0.5) * 0.09 + versatz * 0.0);
		c = mix(c, vec3(0.026, 0.024, 0.020), fuge * 0.9);
	}
	float oben = smoothstep(0.50, 0.90, n.y + (r - 0.47) * 1.1);
	float unten = smoothstep(1.1, 0.1, welt.y + (r - 0.47) * 2.2);
	float gruen = max(oben, unten * 0.75) * moos;
	if (platten > 0.5) {
		gruen = max(gruen * smoothstep(0.42, 0.60, r) * 0.8, 0.75 * smoothstep(0.35, 0.9, fuge) * smoothstep(0.35, 0.55, r));
	}
	if (flechten > 0.0) {
		vec2 q = w.x > w.z ? welt.zy : welt.xy;
		q = w.y > max(w.x, w.z) ? welt.xz : q;
		vec2 f = flechte(q * 7.0) * vec2(smoothstep(0.42, 0.60, rau3(welt * 1.3 + 3.0)), 1.0);
		vec2 f2 = flechte(q * 19.0 + 7.0) * vec2(smoothstep(0.40, 0.58, rau3(welt * 1.9 + 13.0)), 1.0);
		vec3 blass = vec3(0.330, 0.350, 0.290) * (0.55 + 0.75 * fein);
		vec3 ocker = vec3(0.330, 0.215, 0.070) * (0.55 + 0.75 * fein);
		c = mix(c, f.y > 0.72 ? ocker : blass, f.x * flechten * 0.60 * (1.0 - gruen));
		c = mix(c, f2.y > 0.45 ? blass : ocker, f2.x * flechten * 0.45 * (1.0 - gruen));
	}
	c = mix(c, vec3(0.070, 0.090, 0.030) * (0.5 + 1.2 * fein), gruen);
	ALBEDO = c * ton;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	ROUGHNESS = 0.88;
	SPECULAR = 0.25;
	if (platten > 0.5) {
		// Runenkreis im Boden: acht Boegen, ganz schwach
		float rad = length(welt.xz);
		float bogen = smoothstep(0.42, 0.40, abs(fract((atan(welt.z, welt.x) + PI) / TAU * 8.0) - 0.5)) * step(0.5, n.y);
		float ring = smoothstep(0.045, 0.020, abs(rad - 2.35) + (fein - 0.45) * 0.03) * bogen;
		float licht = 0.80 + 0.20 * sin(film_zeit * 0.9 + atan(welt.z, welt.x) * 2.0);
		ALBEDO *= 1.0 - 0.7 * ring;
		EMISSION = glut_farbe * licht * (0.95 * ring + 0.07 * smoothstep(0.30, 0.0, abs(rad - 2.35)) * bogen);
	}
	if (siegel.z > 0.0) {
		vec2 q = (UV - siegel.xy) / siegel.z;
		float rad = length(q) + (fein - 0.45) * 0.03;
		float da = smoothstep(1.02, 0.97, rad);
		if (rad < 1.4 && innen_n.z > 0.75) {
			float hell = textureLod(stamm, vec2(0.5, 0.5) + vec2(q.x, -q.y) * 0.46 + (fein - 0.45) * 0.008, 2.6).r;
			float rille = smoothstep(0.52, 0.34, hell) * smoothstep(0.93, 0.88, rad);
			float rahmen = smoothstep(0.10, 0.03, abs(rad - 1.05));
			// Farbe des Stammes, vom Wetter abgerieben
			vec3 farbe = vec3(0.27, 0.085, 0.42) * (0.55 + 0.9 * fein);
			ALBEDO = mix(ALBEDO, farbe, da * smoothstep(0.80, 0.45, r + 0.25 * fein) * 0.85);
			ALBEDO *= (1.0 - 0.75 * rille) * (1.0 - 0.45 * rahmen);
			float puls = 0.85 + 0.15 * sin(film_zeit * 1.1);
			EMISSION = glut_farbe * glut * puls * (1.7 * rille + 0.12 * da);
		}
	}
	if (zeichen.w > 0.0) {
		vec2 q = ringsum > 0.5 ? vec2(UV.x, UV.y - zeichen.y) : vec2(UV.x - zeichen.x, UV.y);
		float nr;
		vec2 f;
		float da;
		if (ringsum > 0.5) {
			nr = floor(q.x / zeichen.w);
			f = vec2(fract(q.x / zeichen.w) - 0.5, q.y / zeichen.w);
			da = step(abs(f.y), 0.5);
		} else {
			nr = floor(q.y / zeichen.w);
			f = vec2(q.x / zeichen.w, fract(q.y / zeichen.w) - 0.5);
			da = step(abs(f.x), 0.5) * step(zeichen.y, q.y) * step(q.y, zeichen.z) * smoothstep(0.55, 0.75, innen_n.z);
		}
		float d = zeichen_abstand(f + (fein - 0.45) * 0.05, nr + 31.0 * zeichen.x + 5.0);
		float rille = smoothstep(0.075, 0.035, d) * da;
		float puls = 0.75 + 0.25 * sin(film_zeit * 1.3 + nr * 1.7);
		ALBEDO *= 1.0 - 0.8 * rille;
		EMISSION = glut_farbe * glut * puls * da * (2.6 * rille + 0.20 * smoothstep(0.30, 0.05, d));
	}
}
