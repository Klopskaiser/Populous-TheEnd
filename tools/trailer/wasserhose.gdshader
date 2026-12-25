shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// Trailer Nr. 7: die Wasserhose als Koerper aus Wasser und Dunst, auf dem Sehstrahl aufsummiert: gedrehte Straenge mit Furchen und Fransen,
// unten der wirbelnde Gischtfuss, beim Zusammenbruch der Gischtkranz der Ringwelle. Netz: Kasten, der alles umschliesst; Masse in
// Weltmetern. wasserhose.gd gibt Lage, Drehung und die Spitzen der beiden Haelften vor. Rauschen aus einer Raumtextur (0..1, kachelt).

#include "gemeinsam.gdshaderinc"

uniform vec3 fuss;                // Ort auf dem Wasser
uniform vec2 neigt;               // so weit haengt das obere Ende zur Seite (m)
uniform float hoch = 24.0;
uniform float weit = 15.0;        // Halbmesser des umschliessenden Zylinders
uniform float kraft = 1.0;        // 0..1: Dicke
uniform vec2 spitzen;             // bis hier steht der untere Teil, ab hier haengt der obere (m ueber dem Wasser)
uniform float naht = 1.0;         // 0..1: wie dick beide verbunden sind
uniform float phase = 0.0;        // Drehwinkel
uniform float sturz = 0.0;        // m: so weit ist der untere Teil gefallen
uniform float gischt = 1.0;       // Hoehe des Gischtfusses 0..1
uniform float fenster = 0.0;      // 0..1: vorn unten durchsichtig, damit man sieht, was die Hose zerreisst
uniform vec3 krone = vec3(0.0);   // Ringwelle: Halbmesser, Hoehe des Kranzes, Deckung
uniform float tag = 0.4;          // Helligkeit 0..1
uniform float blitz = 0.0;
uniform float blitz_art = 0.0;
uniform vec3 perle = vec3(0.16, 1.0, 0.62);
uniform vec3 licht = vec3(-0.75, 0.60, 0.22);
uniform vec3 hell = vec3(0.80, 0.90, 0.90);
uniform vec3 schatten = vec3(0.020, 0.055, 0.070);
uniform sampler3D rausch : repeat_enable, filter_linear;
uniform sampler2D tiefe : hint_depth_texture, filter_nearest;
varying vec3 welt;

const float ZWIRN = 0.40;         // rad je m: so steil laufen die Straenge

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float rau(vec3 p) {
	return textureLod(rausch, p, 0.0).r;
}

vec2 achse(float h) {
	float t = h / hoch;
	float w = film_zeit * 1.1;
	return fuss.xz + neigt * t * t + vec2(sin(w - t * 4.6), cos(w * 0.83 - t * 4.0)) * (0.25 + 1.5 * t) * (1.8 - 0.8 * kraft) * smoothstep(0.0, 0.30, t);
}

float halb(float h) {
	float t = clamp(h / hoch, 0.0, 1.0);
	float r = (2.05 + 0.75 * exp(-max(h, 0.0) * 0.45) + 0.05 * h) * mix(0.20, 1.0, kraft) + 9.0 * t * t * t * t * mix(0.45, 1.0, kraft);
	float u = pow(smoothstep(-0.5, sturz > 0.0 ? 3.5 : 7.0, spitzen.x - h), 0.40);
	u = max(u, 0.55 * smoothstep(0.0, 1.5, sturz));      // im Sturz nicht spitz: das Ende macht die Maske in fragment()
	float o = pow(smoothstep(-0.5, 9.0, h - spitzen.y), 0.45);
	r *= 1.0 + smoothstep(0.0, 4.0, sturz) * (0.12 + 0.60 * exp(-max(h, 0.0) * 0.28));
	return r * max(max(u, o), naht);
}

// Feld des Schlauchs: < 0 innen. strang: 0 Furche .. 1 Kamm eines Strangs; x Abstand in Halbmessern
float schlauch(vec3 p, float r, out float x, out float strang) {
	float h = p.y - fuss.y;
	vec2 o = p.xz - achse(h);
	x = length(o) / max(r, 0.02);
	float hs = h + sturz * step(h, spitzen.x + 1.0);
	float ph = (atan(o.y, o.x) + phase - ZWIRN * hs) / 6.2831853;
	float n1 = rau(vec3(ph, hs * 0.014 - film_zeit * 0.06, 0.10 + x * 0.10));
	float n2 = rau(vec3(ph * 2.0, hs * 0.042 - film_zeit * 0.22, 0.60 + x * 0.16));
	float n3 = rau(vec3(ph * 4.0, hs * 0.08 - film_zeit * 0.50, 0.30 + x * 0.30));
	strang = 0.54 * n1 + 0.33 * n2 + 0.13 * n3;
	// solange die Trichter sich nicht verbunden haben, ist es eher ein Buendel Spritzer als ein Schlauch
	return x - 0.92 - (1.25 + 1.5 * (1.0 - naht) * step(kraft, 0.7)) * (strang - 0.5);
}

// Gischt am Fuss und Kranz der Ringwelle; licht_hier: heller an den Kaemmen
float gischtfuss(vec3 p, out float licht_hier) {
	float h = p.y - fuss.y;
	vec2 o = p.xz - fuss.xz;
	float d = length(o);
	float a = atan(o.y, o.x);
	float aus = 0.0;
	licht_hier = 0.5;
	if (gischt > 0.01 && d < 9.5) {
		// Drei Arme laufen um, aussen haengen sie nach; Gischt fliegt laengs der Arme nach aussen und oben
		float ph = a + phase * 0.85 + 1.5 * log(d + 0.6);
		float arm = 0.5 + 0.5 * cos(3.0 * ph);
		float n = 0.6 * rau(vec3((ph - 0.55 * h) / 6.2831853, h * 0.12 - film_zeit * 0.30, d * 0.10 - film_zeit * 0.20))
			+ 0.4 * rau(vec3((ph - 0.55 * h) / 3.1415927, h * 0.27 - film_zeit * 0.60, d * 0.24 - film_zeit * 0.45 + 0.4));
		float innen = halb(1.5);
		float dach = (3.3 * exp(-pow((d - innen - 0.5) / 1.5, 2.0)) * (0.30 + 1.0 * arm) + 1.7 * arm * smoothstep(8.8, 3.0, d) + 0.35) * gischt;
		float hh = h / max(dach, 0.05);
		float g = smoothstep(0.40, 0.66, n + 0.30 * (0.55 - hh)) * smoothstep(1.5, 0.6, hh) * smoothstep(9.0, 5.0, d);
		aus = 1.15 * g * min(gischt * 2.0, 1.0);
		licht_hier = clamp(0.20 + 0.55 * hh + 1.3 * (n - 0.45), 0.0, 1.0);
	}
	if (krone.z > 0.01) {
		// Kranz: Finger aus Wasser, die nach aussen kippen; dahinter liegt Dunst
		float zacke = rau(vec3(a / 6.2831853 * 3.0, 0.31, krone.x * 0.012));
		float fein = rau(vec3(a / 6.2831853 * 5.0, h * 0.10 - film_zeit * 0.30, d * 0.12 - film_zeit * 0.25));
		float hk = krone.y * (0.35 + 1.25 * zacke);
		float ab = d - krone.x - 0.42 * h;
		float dick = 0.55 + 0.25 * h;
		float g = exp(-ab * ab / (dick * dick)) * smoothstep(1.10, 0.75, h / max(hk, 0.05) + 0.9 * (fein - 0.5));
		g += 0.15 * smoothstep(0.0, -4.0, ab) * smoothstep(-9.0, -3.0, ab) * smoothstep(1.0, 0.2, h / max(hk, 0.05) + 1.2 * (fein - 0.5));
		aus += 2.1 * g * krone.z;
		licht_hier = mix(licht_hier, clamp(0.35 + 0.5 * h / max(hk, 0.05) + 1.2 * (fein - 0.45), 0.0, 1.0), clamp(g * krone.z * 2.0, 0.0, 1.0));
	}
	return aus * smoothstep(-0.05, 0.10, h);
}

void fragment() {
	vec3 von = CAMERA_POSITION_WORLD;
	vec3 r = normalize(welt - von);
	float z = texture(tiefe, SCREEN_UV).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float ende = length(w.xyz / w.w);
	// Zylinder um den Fuss, samt Schieflage
	vec2 o = von.xz - fuss.xz - neigt * 0.4;
	float qa = max(dot(r.xz, r.xz), 0.00001);
	float qb = dot(o, r.xz);
	float wurzel = qb * qb - qa * (dot(o, o) - weit * weit);
	if (wurzel <= 0.0) {
		discard;
	}
	wurzel = sqrt(wurzel);
	float s = max((-qb - wurzel) / qa, 0.0);
	ende = min(ende, (-qb + wurzel) / qa);
	if (r.y < -0.0001) {
		ende = min(ende, (fuss.y - 0.1 - von.y) / r.y);
	} else if (r.y > 0.0001) {
		ende = min(ende, (fuss.y + hoch - von.y) / r.y);
	}
	s += h12(FRAGCOORD.xy) * 0.34;
	vec3 farbe = vec3(0.0);
	float durch = 1.0;
	vec3 l = normalize(licht);
	vec2 zur = normalize(von.xz - fuss.xz);
	float ringweit = max(9.5 * step(0.01, gischt), (krone.x + 4.0) * step(0.01, krone.z));
	float ringhoch = max(6.0 * gischt, krone.y * 1.7 * step(0.01, krone.z));
	for (int i = 0; i < 150; i++) {
		if (s > ende || durch < 0.02) {
			break;
		}
		vec3 p = von + r * s;
		float h = p.y - fuss.y;
		float rr = halb(h);
		vec2 q = p.xz - achse(h);
		float d = length(q);
		bool unten = h < ringhoch + 0.3;
		float grenze = unten ? max(rr * 2.0, ringweit) : rr * 2.0;
		if (d > grenze + 0.3 || (rr < 0.03 && !unten)) {
			s += clamp((d - grenze) * 0.75, 0.3, 6.0);
			continue;
		}
		float schritt = clamp(rr * 0.11, 0.10, 0.34);
		schritt = unten ? min(max(schritt, 0.22), 0.30) : schritt;
		schritt = blitz > 0.02 ? min(schritt, 0.16) : schritt;
		float vorn = smoothstep(-1.2, 1.6, dot(p.xz - fuss.xz, zur)) * smoothstep(9.0, 4.5, h) * fenster;
		float blick = 1.0 - 0.80 * vorn;
		vec3 c;
		if (rr > 0.03 && d < rr * 2.0) {
			float x;
			float strang;
			float f = schlauch(p, rr, x, strang);
			// Wand, und aussen duenne Fetzen, die sich loesen
			float n = 2.6 * smoothstep(0.10, -0.14, f) + 0.34 * smoothstep(0.95, 0.10, f) * smoothstep(0.50, 0.68, strang);
			// Die Spitzen zerfasern
			n *= blick * max(naht, smoothstep(0.0, 1.0, (max(spitzen.x - h, h - spitzen.y) + (sturz > 0.0 ? 14.0 * (0.6 * rau(vec3(p.x, p.y + sturz, p.z) * 0.12) + 0.4 * strang - 0.50) : 8.0 * (strang - 0.62))) / 2.5));
			n *= mix(1.0, 0.25, smoothstep(1.5, 7.0, sturz) * step(h, spitzen.x + 3.0));      // der Rest zerfaellt zu Schleiern
			if (n > 0.01) {
				float x2;
				float s2;
				float nah = schlauch(p + l * 0.22 * rr, rr, x2, s2) - f;
				float fern = schlauch(p + l * 0.75 * rr, rr, x2, s2);
				float seite = clamp(0.42 + 1.9 * nah, 0.0, 1.0) * mix(0.45, 1.0, smoothstep(-0.45, 0.35, fern));
				float kamm = smoothstep(0.40, 0.68, strang);
				float saum = smoothstep(-0.16, 0.10, f);
				c = mix(schatten, hell, clamp(seite * (0.09 + 1.05 * kamm) + 0.08 * saum, 0.0, 1.0));
				c += vec3(0.02, 0.10, 0.09) * (0.4 + 0.6 * kamm);
				c *= mix(1.0, 0.30, smoothstep(0.28, 0.85, h / hoch));
				// Der Schein der Perlen kommt nur noch unten durch die Furchen
				c += perle * 0.30 * exp(-h * 0.22) * (1.0 - kamm) * (1.0 - smoothstep(0.0, 3.0, sturz));
				c = mix(c, hell * (0.34 + 0.72 * seite) * (0.55 + 0.55 * kamm), 0.50 * smoothstep(0.0, 2.0, sturz) * step(h, spitzen.x + 2.0));
				c = mix(c, hell * (0.35 + 0.6 * seite), 0.5 * (1.0 - naht) * step(kraft, 0.7) * step(h, spitzen.x));
				c *= mix(0.62, 1.12, tag);
				c += vec3(0.62, 0.90, 1.0) * blitz * (0.12 + 0.75 * (1.0 - kamm)) * mix(0.5, 1.0, smoothstep(0.1, 0.8, h / hoch));
				float a = 1.0 - exp(-n * schritt * 1.5 / clamp(rr * 0.5, 0.35, 1.0));
				farbe += durch * a * c;
				durch *= 1.0 - a;
			}
		}
		if (unten) {
			float hier;
			float n = gischtfuss(p, hier) * blick;
			if (n > 0.01) {
				c = mix(vec3(0.16, 0.30, 0.33), vec3(0.88, 0.96, 0.95), hier) * mix(0.62, 1.05, tag);
				c += perle * 0.16 * exp(-d * 0.35) * (1.0 - hier) * gischt;
				c += vec3(0.62, 0.90, 1.0) * blitz * 0.5;
				float a = 1.0 - exp(-n * schritt);
				farbe += durch * a * c;
				durch *= 1.0 - a;
			}
		}
		if (blitz > 0.02 && d < max(rr, 0.8) * 2.0) {
			// Der Strahl: gezackter Faden vorn am Schlauch
			vec2 zick = (vec2(rau2(vec2(h * 0.55, blitz_art)), rau2(vec2(h * 0.55, blitz_art + 9.0))) - 0.5) * 1.9 * rr
				+ (vec2(rau2(vec2(h * 2.6, blitz_art + 3.0)), rau2(vec2(h * 2.6, blitz_art + 5.0))) - 0.5) * 0.8;
			float e = length(q - zick * 0.6 - zur * rr * 1.1);
			farbe += vec3(0.75, 0.97, 1.0) * blitz * (0.12 * exp(-e * 1.8) + 3.2 * exp(-e * e * 22.0)) * schritt * 2.0 * durch;
		}
		s += schritt;
	}
	ALBEDO = farbe;
	ALPHA = 1.0 - durch;
}
