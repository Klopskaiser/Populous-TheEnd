shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: was der Sturm auf dem Wasser der Bucht hinterlaesst, als eine Schicht ueber dem Meer: Kielwasser der drei Wirbel,
// Spiegelbild der Wasserhose, Ringwelle beim Zusammenbruch mit Schaumteppich, Ringe der Regentropfen. strand_regen.gd stellt.

#include "gemeinsam.gdshaderinc"
#include "strand_welle.gdshaderinc"
#include "strand_gelaende.gdshaderinc"

const int PUNKTE = 16;
uniform vec4 weg[48];             // je Wirbel 16 Punkte: x, z, Alter (s), halbe Breite (m)
uniform float spur = 0.0;         // 0..1
uniform vec3 fuss = vec3(0.0);
uniform vec2 neigt;
uniform float oben = 24.0;         // Hoehe der Hose (nicht "hoch": so heisst eine Groesse in strand_welle.gdshaderinc)
uniform vec2 spitzen;
uniform float dick = 0.0;         // Halbmesser des Schlauchs, 0 = kein Spiegelbild
uniform vec3 krone = vec3(0.0);   // Ringwelle: Halbmesser, Hoehe, Deckung
uniform float teppich = 0.0;      // Schaum, der danach liegen bleibt
uniform float regen = 0.0;
uniform float tag = 1.0;
uniform sampler3D rausch : repeat_enable, filter_linear;
uniform sampler2D schaum : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 welt;

float rau(vec3 p) {
	return textureLod(rausch, p, 0.0).r;
}

float welle(float d) {
	float a = (d - krone.x) / 1.1;
	float b = (d - krone.x * 0.66) / 0.9;
	return (0.50 * exp(-a * a) - 0.22 * exp(-(a + 1.5) * (a + 1.5)) + 0.20 * exp(-b * b)) * krone.z;
}

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	welt.y = wasserstand(welt.x, welt.z, film_zeit - 20.0) + 0.012 + 0.0012 * length(welt - CAMERA_POSITION_WORLD) + max(welle(length(welt.xz - fuss.xz)), 0.0);
	VERTEX = (VIEW_MATRIX * vec4(welt, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	vec2 p = welt.xz;
	float t = film_zeit - 20.0;
	if (sandhoehe(p) > welt.y - 0.03) {
		discard;
	}
	vec3 v = CAMERA_POSITION_WORLD - welt;
	float weit = length(v);
	v /= weit;
	float n1 = rau(vec3(p * 0.075, 0.2 + t * 0.03));
	float n2 = rau(vec3(p.yx * 0.23, 0.7 + t * 0.05));
	float n = 0.55 * n1 + 0.45 * n2;
	vec3 farbe = vec3(0.0);
	float deckt = 0.0;

	// Spiegelbild des Schlauchs, von den Wellen zerrissen
	if (dick > 0.01) {
		vec2 kr = vec2(rau(vec3(p * vec2(0.10, 0.10), t * 0.10)), rau(vec3(p.yx * 0.10 + 0.4, t * 0.10))) - 0.5;
		// feine Wellen zerreissen den Rand in Striche
		vec2 fk = vec2(rau(vec3(p * 0.75, t * 0.30)), rau(vec3(p.yx * 1.05 + 0.2, t * 0.34))) - 0.5;
		vec3 r = reflect(-v, normalize(vec3(kr.x * 0.16 + fk.x * 0.26, 1.0, kr.y * 0.16 + fk.y * 0.26)));
		r.y = max(r.y, 0.01);
		float lauf = max(dot(fuss.xz - p, r.xz), 0.0) / max(dot(r.xz, r.xz), 0.0001);
		float h = r.y * lauf;
		float ab = length(p + r.xz * lauf - fuss.xz - neigt * (h / oben) * (h / oben));
		float breit = min(dick, 1.75) * (1.0 + 0.03 * h);
		float da = smoothstep(breit * 1.25, breit * 0.55, ab) * max(smoothstep(spitzen.x, spitzen.x - 4.0, h), smoothstep(spitzen.y, spitzen.y + 4.0, h));
		da *= smoothstep(6.0, 18.0, weit) * smoothstep(oben, oben * 0.6, h);
		deckt = 0.32 * da * (0.45 + 0.9 * n2);
		farbe = vec3(0.42, 0.58, 0.58) * mix(0.7, 1.1, tag) * deckt;
	}

	// Kielwasser: Schaum laengs der Bahnen, wird breiter und reisst auf
	float dicht = 0.0;
	if (spur > 0.0) {
		for (int i = 0; i < 3; i++) {
			for (int k = 0; k < PUNKTE - 1; k++) {
				vec4 a = weg[i * PUNKTE + k];
				vec4 b = weg[i * PUNKTE + k + 1];
				vec2 l = b.xy - a.xy;
				float u = clamp(dot(p - a.xy, l) / max(dot(l, l), 0.00001), 0.0, 1.0);
				vec4 m = mix(a, b, u);
				float q = length(p - m.xy) / max(m.w, 0.01);
				if (q < 1.6) {
					// aussen zwei helle Kaemme, innen aufgewuehlt
					float kamm = exp(-pow((q - 0.75) / 0.28, 2.0)) + 0.75 * exp(-q * q * 2.5);
					dicht = max(dicht, kamm * exp(-m.z * 1.8) * smoothstep(0.0, 0.25, m.z));
				}
			}
		}
		// hoechstens so dicht, dass die Wirbel selbst das Hellste bleiben
		dicht = min(dicht, 0.58) * spur;
	}

	// Ringwelle: dunkle Flanke, weisser Kamm; dahinter bleibt Schaum liegen
	float d = length(p - fuss.xz);
	if (krone.z > 0.0 || teppich > 0.0) {
		float a = (d - krone.x) / 1.1;
		float flanke = exp(-(a - 1.0) * (a - 1.0) * 1.4) * krone.z * 0.65;
		farbe = mix(farbe, vec3(0.010, 0.120, 0.135) * mix(0.6, 1.2, tag), flanke);
		deckt = mix(deckt, 1.0, flanke);
		float kamm = exp(-pow((a + 0.35) / 0.55, 2.0)) * krone.z;
		float drin = teppich * smoothstep(krone.x + 0.6, krone.x - 1.5, d) * (0.62 + 0.25 * smoothstep(3.0, 9.0, d));
		dicht = max(dicht, max(1.05 * kamm, drin));
	}
	// Muster wie der Schaum im Meer (meer.gdshader)
	float netz = texture(schaum, p * 0.31).r;
	float netz2 = texture(schaum, p.yx * 0.83 + 0.3).r;
	float fein = texture(schaum, p * 1.7).g;
	float muster = clamp(0.46 * netz + 0.26 * netz2 + 0.30 * fein + 0.55 * (n - 0.42), 0.0, 1.0);
	float weiss = smoothstep(1.0 - dicht, 1.34 - dicht, muster + 0.10) * smoothstep(0.0, 0.10, dicht);
	vec3 hell = mix(vec3(0.46, 0.68, 0.74), vec3(0.95, 0.99, 0.99), clamp(0.25 + 0.6 * fein + 0.7 * netz + 0.5 * (n1 - 0.5), 0.0, 1.0)) * mix(0.55, 1.0, tag);
	farbe = mix(farbe, hell, weiss * 0.94);
	deckt = mix(deckt, 1.0, weiss * 0.94);

	// Ringe der Tropfen
	if (regen > 0.0 && weit < 24.0) {
		float ring = 0.0;
		float tupf = 0.0;
		for (int e = 0; e < 3; e++) {
			float zelle = 0.42 + 0.23 * float(e);
			vec2 q = p / zelle + float(e) * vec2(7.31, 3.17);
			vec2 id = floor(q);
			float eigen = h12(id + float(e) * 31.0);
			float takt = t / (0.62 + 0.25 * eigen) + eigen * 9.0;
			float k = floor(takt);
			float f = takt - k;
			float wurf = h12(id * 1.7 + k * 5.3 + float(e) * 11.0);
			if (wurf > regen * 0.75) {
				continue;
			}
			vec2 o = (q - id - 0.5 - (vec2(h12(id + k * 3.1), h12(id.yx + k * 7.7)) - 0.5) * 0.36) * zelle;
			float r = length(o);
			float gross = 0.02 + (0.30 * zelle) * sqrt(f);
			float breit = 0.010 + 0.0016 * weit + 0.010 * f;
			float x = (r - gross) / breit;
			float x2 = (r - gross * 0.55) / breit;
			float seite = 0.55 + 0.45 * dot(o / max(r, 0.001), vec2(-0.96, 0.28));
			ring += (exp(-x * x) + 0.55 * exp(-x2 * x2)) * (1.0 - f) * mix(-0.05, 1.0, seite);
			tupf += exp(-r * r / (0.0006 + 0.0000035 * weit * weit)) * smoothstep(0.22, 0.0, f);
		}
		ring *= smoothstep(24.0, 9.0, weit);
		tupf *= smoothstep(24.0, 14.0, weit);
		float a = clamp(max(ring, 0.0) * 0.55 + 0.9 * tupf, 0.0, 0.95);
		farbe = mix(farbe, vec3(0.88, 0.98, 1.0) * mix(0.6, 1.1, tag), a);
		deckt = mix(deckt, 1.0, a);
		a = clamp(-ring * 1.2, 0.0, 0.35);
		farbe *= 1.0 - a;
		deckt = mix(deckt, 1.0, a);
	}
	ALBEDO = farbe;
	ALPHA = clamp(deckt, 0.0, 1.0);
}
