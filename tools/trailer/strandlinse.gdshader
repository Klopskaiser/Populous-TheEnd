shader_type canvas_item;
render_mode unshaded;

// Trailer Nr. 7: eine Welle laeuft ueber die am Boden liegende Linse. Die Schaumkante nimmt das Schwarz mit, dahinter sieht man durch
// bewegtes Wasser, der Film laeuft nach unten ab, Tropfen und Rinnsale bleiben bis etwa 2,4 s. p: Bildhoehe = 1, y nach unten.

#include "gemeinsam.gdshaderinc"

uniform sampler2D bild : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float zeit = 0.0;
uniform float ankunft = -0.02;     // ab hier (s) ist die Kante im Bild
uniform float tempo = 4.1;        // Bildhoehen je s
uniform float ablauf = 0.47;      // ab hier (s) zieht das Wasser ab
uniform vec3 tuerkis = vec3(0.10, 0.62, 0.66);
const vec2 LAUF = vec2(0.928, 0.371);
const vec2 LICHT = vec2(-0.45, -0.89);

float wulst(vec2 p, int okt) {
	float s = 0.0;
	float a = 0.55;
	for (int i = 0; i < okt; i++) {
		s += a * (1.0 - abs(rau2(p) * 2.0 - 1.0));
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.07 + 9.1;
		a *= 0.5;
	}
	return s;
}

// Naechste Blase: xy Lage in der Blase (-1..1), z Abstand zur Mitte (1 = Rand), w Eigenart
vec4 blase(vec2 q, float dicht) {
	vec2 i = floor(q);
	vec2 f = q - i;
	vec4 fund = vec4(0.0, 0.0, 9.0, 0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = vec2(float(x), float(y));
			float a = h12(i + c + 3.7);
			float b = h12(i + c + 91.3);
			vec2 o = f - c - 0.5 - 0.62 * (vec2(a, b) - 0.5);
			float r = mix(0.16, 0.60, b * b) * step(fract(a * 17.0), dicht);
			float e = length(o) / max(r, 0.001);
			if (e < fund.z) {
				fund = vec4(o / max(r, 0.001), e, a);
			}
		}
	}
	return fund;
}

// Licht auf einer Blase: heller Rand, Glanzpunkt oben, Gegenlicht unten
float glanz(vec4 b) {
	float drin = smoothstep(1.0, 0.93, b.z);
	float rand = smoothstep(0.62, 0.95, b.z) * drin;
	float punkt = smoothstep(0.30, 0.05, length(b.xy - LICHT * 0.55));
	float unten = smoothstep(0.45, 0.10, length(b.xy + LICHT * 0.72)) * 0.45;
	return (rand * (0.35 + 0.65 * smoothstep(-0.6, 0.9, dot(b.xy, LICHT))) + punkt + unten) * drin;
}

float ablauflinie(vec2 p) {
	float quer = p.x * 0.97 + p.y * 0.24;
	float zieht = clamp((zeit - ablauf) / 0.44, 0.0, 1.35);
	return mix(-0.82, 0.86, zieht * zieht * (1.6 - 0.6 * zieht)) + 0.30 * (rau2(vec2(quer * 1.7 + 4.0, zeit * 0.7)) - 0.5) + 0.07 * (rau2(vec2(quer * 6.0, zeit * 1.1 + 5.0)) - 0.5)
		- 0.09 * pow(rau2(vec2(quer * 10.0 + 0.3 * sin(p.y * 9.0), 3.0)), 2.0) - 0.04 * (wulst(vec2(quer * 9.0, p.y * 6.0), 2) - 0.4);
}

float wasserberg(vec2 q) {
	return fbm2(q * vec2(1.6, 2.6) + vec2(-zeit * 1.1, zeit * 0.5), 3) + 0.30 * wulst(q * vec2(3.4, 6.0) + vec2(zeit * 1.7, -zeit * 0.8), 3);
}

// Tropfen, die liegen bleiben: xy Lage im Tropfen, z Deckung
vec3 liegend(vec2 p, float fein, float anteil, float eigen) {
	vec2 q = p * fein + eigen;
	vec2 i = floor(q);
	float a = h12(i + eigen * 7.0);
	float b = h12(i + eigen * 3.0 + 40.0);
	float c = h12(i + eigen * 5.0 + 80.0);
	float r = mix(0.10, 0.30, a * b * 1.4) * step(fract(c * 13.0), anteil);
	vec2 m = i + 0.5 + 2.0 * (0.43 - r * 1.16) * (vec2(a, b) - 0.5);
	vec2 mitte = (m - eigen) / fein;
	float da = smoothstep(0.0, 0.05, ablauflinie(mitte) - (mitte.y * 0.97 - mitte.x * 0.24));
	float ende = mix(0.95, 2.45, c * c);
	r *= da * (1.0 - smoothstep(ende - 0.45, ende, zeit));
	vec2 o = q - m;
	o += 0.10 * (vec2(rau2(q * 2.6), rau2(q * 2.6 + 30.0)) - 0.5);
	o.y *= 0.86;
	float e = length(o) / max(r, 0.0001);
	return r < 0.02 ? vec3(0.0) : vec3(o / r, smoothstep(1.0, 0.86, e));
}

// Rinnsale: ein Tropfen je Spalte laeuft ruckweise abwaerts und zieht eine schmale Spur
vec3 laufend(vec2 p, float breit, float eigen) {
	vec3 aus = vec3(0.0);
	float s = floor(p.x / breit);
	for (int k = -1; k <= 1; k++) {
		float n = s + float(k);
		float a = h12(vec2(n, eigen));
		float b = h12(vec2(n, eigen + 11.0));
		float c = h12(vec2(n, eigen + 23.0));
		if (c > 0.72) {
			continue;
		}
		float los = 0.66 + 0.75 * a;
		float alt = zeit - los;
		if (alt < 0.0) {
			continue;
		}
		float oben = -0.62 + 0.75 * b;
		float r = breit * mix(0.085, 0.17, fract(a * 7.0)) * (1.0 - smoothstep(1.75 + 0.3 * b, 2.42, zeit));
		float v = mix(0.32, 0.85, fract(b * 5.0));
		float y = oben + v * alt + 0.045 * sin(alt * 7.0 + a * 6.0) - 0.045 * sin(a * 6.0);
		float x = (n + 0.5 + 0.5 * (b - 0.5)) * breit + 0.010 * sin(p.y * 17.0 + a * 40.0) + 0.006 * sin(p.y * 41.0 + b * 40.0);
		vec2 o = vec2(p.x - x, p.y - y);
		o.y *= o.y > 0.0 ? 1.0 : 0.62;
		float e = length(o) / max(r, 0.0001);
		float drin = smoothstep(1.0, 0.86, e) * step(0.002, r);
		float hinter = y - p.y;
		float dick = r * 0.42 * (1.0 - smoothstep(0.0, 0.34, hinter)) * step(0.0, hinter) * smoothstep(oben - 0.02, oben + 0.05, p.y);
		dick *= 0.75 + 0.5 * rau2(vec2(p.y * 38.0, n));
		float spur = smoothstep(1.0, 0.6, abs(p.x - x) / max(dick, 0.0001)) * step(0.0012, dick);
		if (drin > aus.z) {
			aus = vec3(o / r, drin);
		} else if (spur * 0.85 > aus.z) {
			aus = vec3((p.x - x) / max(dick, 0.0001) * 0.8, 0.0, spur * 0.85);
		}
	}
	return aus;
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.7778, 1.0);
	float quer = dot(p, vec2(-LAUF.y, LAUF.x));
	float laengs = dot(p, LAUF);
	// Lage der Kante: laeuft herein, wird langsamer; das Wasser dahinter steht dann und zieht zurueck
	float front = -1.42 + tempo * (zeit - ankunft + 0.04);
	float mit = tempo * (min(zeit, 0.46) + 0.07 * (1.0 - exp(-max(zeit - 0.46, 0.0) / 0.07))) - 0.35 * pow(max(zeit - 0.55, 0.0), 1.5);
	vec2 q = vec2(laengs - mit, quer);
	// Zungen der Kante in drei Groessen
	float zunge = 0.42 * sin(quer * 2.6 + 0.6 + zeit * 1.2) * 0.5 + 0.34 * (fbm2(vec2(quer * 2.4 + 1.3, zeit * 1.3), 3) - 0.44) + 0.20 * (rau2(vec2(quer * 5.5, q.x * 1.5 + zeit * 2.0)) - 0.5) + 0.085 * (wulst(vec2(quer * 11.0, q.x * 6.0), 3) - 0.5);
	float u = front - laengs + zunge;
	vec3 aus;
	if (u < 0.0) {
		// Noch schwarz: das Licht der Welle eilt etwas voraus, Spritzer sitzen schon auf dem Glas
		float nah = exp(u * 5.0);
		float strahl = wulst(vec2(q.x * 1.6, quer * 5.0) + 0.25 * vec2(rau2(q * 5.0), 0.0), 3);
		aus = tuerkis * (0.42 * nah * nah + 0.30 * nah * smoothstep(0.45, 0.95, strahl)) + vec3(0.25, 0.75, 0.75) * 0.5 * exp(u * 22.0);
		vec4 b = blase(p * 14.0 + 7.0, 0.42 * smoothstep(-0.50, -0.05, u));
		aus += vec3(0.62, 0.90, 0.92) * glanz(b) * 0.55 * nah;
		b = blase(p * 33.0 + 3.0, 0.60 * smoothstep(-0.32, -0.02, u));
		aus += vec3(0.75, 0.95, 0.95) * glanz(b) * 0.6 * nah;
		aus *= smoothstep(0.0, 0.05, zeit);
		COLOR = vec4(aus, 1.0);
	} else {
		float linie = ablauflinie(p);
		float g = p.y * 0.97 - p.x * 0.24;
		float film = smoothstep(0.0, 0.055, g - linie);       // 1 = Wasser liegt noch auf dem Glas
		float dick = film * (1.0 - exp(-u * 5.0)) * mix(1.0, 0.55, smoothstep(0.45, 0.85, zeit));
		vec2 brich = vec2(0.0);
		float berg = 0.0;
		if (dick > 0.002) {
			float e = 0.012;
			berg = wasserberg(q);
			brich = vec2(wasserberg(q + vec2(e, 0.0)) - berg, wasserberg(q + vec2(0.0, e)) - berg) / e;
			brich = mat2(LAUF, vec2(-LAUF.y, LAUF.x)) * brich;
		}
		// Der Wulst am Rand des abziehenden Films
		float saum = smoothstep(0.0, 0.010, g - linie) * smoothstep(0.045, 0.010, g - linie) * step(ablauf, zeit) * step(0.15, u);
		vec2 versatz = brich * 0.030 * dick + vec2(0.05, -0.20) * saum * 0.35;
		float feucht = smoothstep(0.0, 0.3, linie - g) * (1.0 - smoothstep(0.85, 1.9, zeit)) * smoothstep(0.30, 0.62, fbm2(p * 5.0 + vec2(0.0, -zeit * 0.3), 3));
		// Tropfen erst, wo der Film weg ist
		vec3 t = liegend(p, 8.0, 0.40, 1.7);
		vec3 t2 = liegend(p, 17.0, 0.42, 5.3);
		t = t2.z > t.z ? t2 : t;
		t2 = laufend(p, 0.115, 3.0);
		t = t2.z > t.z ? t2 : t;
		t.z *= 1.0 - film;
		versatz = mix(versatz, -t.xy * 0.085 * (0.4 + 0.6 * dot(t.xy, t.xy)), t.z);
		vec2 uv = clamp(SCREEN_UV + versatz * vec2(0.5625, 1.0), vec2(0.002), vec2(0.998));
		float trueb = dick * 3.6 + saum * 2.0 + feucht * 1.6 + t.z * 1.2;
		vec3 sicht = textureLod(bild, uv, trueb).rgb;
		// Farbraender im dicken Wasser
		sicht.r = mix(sicht.r, textureLod(bild, clamp(uv + versatz * 0.16, vec2(0.002), vec2(0.998)), trueb).r, dick);
		vec3 wasser = mix(tuerkis * 0.62, vec3(0.42, 0.88, 0.86), smoothstep(0.25, 0.95, berg - p.y * 0.35));
		sicht = mix(sicht, sicht * vec3(0.52, 0.94, 0.95) * 0.75 + wasser * 0.36, dick * 0.88);
		// Schlieren: Licht, das sich im Wasser buendelt
		if (dick > 0.002) {
			vec2 w = q * vec2(3.0, 5.2) + brich * 0.05;
			float netz = 1.0 - abs(2.0 * fbm2(w + vec2(zeit * 1.6, 0.0), 3) / 0.875 - 1.0);
			sicht += vec3(0.55, 0.85, 0.78) * pow(netz, 9.0) * 0.55 * dick;
			sicht += vec3(0.85, 0.95, 0.95) * smoothstep(1.6, 3.2, dot(brich, LICHT)) * 0.22 * dick;
			// Einzelne Blasen treiben im Wasser
			vec4 b = blase(q * vec2(9.0, 10.0) + brich * 0.03, 0.34 * smoothstep(0.75, 0.2, zeit - 0.25));
			sicht += vec3(0.80, 1.0, 0.98) * glanz(b) * 0.55 * dick;
		}
		sicht += vec3(0.90, 0.98, 1.0) * saum * (0.04 + 0.40 * smoothstep(0.5, 0.85, rau2(vec2(p.x * 16.0, zeit * 3.0 + p.y * 9.0))));
		// Tropfen: dunkler Rand unten, Glanzpunkt oben
		float rund = clamp(length(t.xy), 0.0, 1.0);
		sicht *= mix(1.0, 1.06 - 0.45 * pow(rund, 5.0), t.z);
		sicht += vec3(1.0) * t.z * smoothstep(0.24, 0.08, length(t.xy - LICHT * 0.5)) * 0.65;

		// Schaum: dicht an der Kante, dahinter ein zweiter Schwall und loses Spitzenmuster, das zerfaellt
		float alt = smoothstep(0.40, 0.98, zeit);
		vec2 zug = q * vec2(0.62, 1.0);
		float muster = fbm2(zug * 4.2 + 0.9 * vec2(fbm2(zug * 2.2, 2), fbm2(zug * 2.2 + 9.0, 2)), 4) / 0.94;
		float netz = 1.0 - abs(2.0 * fbm2(zug * 5.0 + 21.0 + muster, 4) / 0.94 - 1.0);
		float schwall = 0.62 * exp(-pow((u - 1.02 + 0.3 * (muster - 0.5)) / 0.17, 2.0));
		float dichte = 1.25 * exp(-pow(u / 0.27, 1.8)) * smoothstep(-0.02, 0.07, u + 0.10 * (muster - 0.5)) + schwall + 0.42 * smoothstep(0.55, 0.98, netz) * smoothstep(2.6, 0.3, u) + 0.85 * (muster - 0.52);
		dichte -= alt * 1.15;
		// Mit dem Film laeuft auch der Schaum ab; an seinem Rand sammelt sich ein Rest
		dichte = mix(-0.4, dichte + 0.20 * saum, film);
		// Spitze: runde Loecher in drei Groessen, die mit abnehmender Dichte aufreissen; dazwischen bleiben weisse Stege
		vec2 krumm = zug + 0.030 * (vec2(rau2(zug * 9.0), rau2(zug * 9.0 + 40.0)) - 0.5) + 0.012 * (vec2(rau2(zug * 30.0), rau2(zug * 30.0 + 40.0)) - 0.5);
		vec4 b1 = blase(krumm * 8.5, 0.85);
		vec4 b2 = blase(krumm * 19.0 + 5.0, 0.90);
		vec4 b3 = blase(krumm * 43.0 + 9.0, 0.95);
		float x1 = 1.7 * smoothstep(0.80, 0.10, dichte);
		float x2 = 1.5 * smoothstep(0.66, 0.05, dichte);
		float x3 = 1.4 * smoothstep(0.52, 0.0, dichte);
		float weiss = smoothstep(x1 - 0.22, x1 + 0.02, b1.z) * smoothstep(x2 - 0.25, x2 + 0.02, b2.z) * smoothstep(x3 - 0.35, x3 + 0.02, b3.z) * smoothstep(0.0, 0.22, dichte);
		float grau = smoothstep(0.10, 0.60, dichte) * 0.30;        // Schaum unter der Oberflaeche
		sicht = mix(sicht, vec3(0.58, 0.88, 0.89), grau);
		sicht += vec3(0.85, 1.0, 1.0) * (glanz(b1) * smoothstep(0.05, 0.25, dichte) * step(b1.z, x1) + 0.6 * glanz(b2) * smoothstep(0.05, 0.25, dichte) * step(b2.z, x2)) * (1.0 - weiss) * 0.40;
		// Koerper des Schaums: Ballen mit Licht von oben, tuerkiser Schatten, Rundung an der vorderen Lippe
		if (weiss > 0.003) {
			vec2 d = vec2(0.016, 0.0);
			vec2 k = krumm * 6.5 + 1.4 * vec2(muster, netz);
			float h = 0.65 * fbm2(k, 3) / 0.875 + 0.35 * fbm2(k * 3.1 + 7.0, 2) / 0.75;
			vec2 hang = vec2(h - 0.65 * fbm2(k + d.xy * 6.5, 3) / 0.875 - 0.35 * fbm2((k + d.xy * 6.5) * 3.1 + 7.0, 2) / 0.75,
				h - 0.65 * fbm2(k + d.yx * 6.5, 3) / 0.875 - 0.35 * fbm2((k + d.yx * 6.5) * 3.1 + 7.0, 2) / 0.75) / 0.016 * 0.11;
			hang = mat2(LAUF, vec2(-LAUF.y, LAUF.x)) * hang;
			float lippe = smoothstep(0.10, 0.0, u);
			hang += LAUF * lippe * 0.8 + (0.22 * b1.xy * smoothstep(1.1, 0.7, b1.z) + 0.26 * b2.xy * smoothstep(1.1, 0.7, b2.z) + 0.20 * b3.xy * smoothstep(1.1, 0.7, b3.z));
			float licht = clamp(0.68 + 0.42 * dot(hang, LICHT) + 0.80 * (h - 0.5), 0.0, 1.0);
			float dunst = smoothstep(0.35, 1.2, dichte);
			vec3 schaum = mix(vec3(0.24, 0.62, 0.68), vec3(0.70, 0.92, 0.94), smoothstep(0.02, 0.55, licht));
			schaum = mix(schaum, vec3(0.99, 1.0, 0.985), smoothstep(0.48, 1.0, licht + 0.08 * dunst));
			// Die duenne Lippe laesst Licht durch
			schaum = mix(schaum, vec3(0.36, 0.86, 0.84), 0.45 * smoothstep(0.045, 0.0, u));
			// feine Blaeschen im dichten Schaum
			schaum *= 0.90 + 0.10 * smoothstep(0.2, 1.0, b3.z);
			schaum = mix(schaum, schaum * vec3(0.72, 0.88, 0.90), 0.55 * smoothstep(0.55, 0.95, b2.z) * smoothstep(1.15, 1.0, b2.z));
			schaum += vec3(0.30) * smoothstep(0.35, 0.10, length(b2.xy - LICHT * 0.5)) * step(b2.z, 1.0);
			sicht = mix(sicht, schaum, weiss * 0.97);
		}
		aus = mix(tuerkis * 0.72 + vec3(0.12, 0.37, 0.37), min(sicht, vec3(1.0)), smoothstep(0.0, 0.055, u + 0.03 * (muster - 0.5)));
		COLOR = vec4(aus, 1.0);
	}
	if (zeit < 0.005) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	}
}
