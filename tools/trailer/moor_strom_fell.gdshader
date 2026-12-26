shader_type spatial;
render_mode diffuse_burley, specular_disabled;

// Trailer Nr. 8: das Fell der Fuchsmagierin wie res://shaders/campaign_fur.gdshader (gleiche Straehnen, gleiche Farben), dazu glimmt es von innen,
// wo das Licht des Schreins durch sie laeuft: am Grund violett, an den Spitzen hell. Kommt die Kamera nah, gehen die Zellen des Musters in feine Haare
// ueber, die von der Nase weg ueber Gesicht, Ohren und Hals streichen; je naeher, desto feiner. Der Lidstrich wird hier gerechnet (je Bildpunkt weich)
// und weicht dem Fell, wenn die Lider zugehen.

#include "moor_strom_koerper.gdshaderinc"
#include "moor_auge.gdshaderinc"

uniform float shell = 0.0;
uniform float fur_length = 0.066;
uniform vec3 rim_tint : source_color = vec3(0.45, 0.62, 1.0);
uniform float rim = 0.28;
uniform float lider_zu = 0.0;           // 0 offen .. 1 geschlossen
uniform float ist_lid = 0.0;            // 1 = bewegliches Lid, seine Ruhelage ist die offene
// Oberlid im Schlussblick gewoelbt (lidbogen): je Auge in der Welt wie in moor_auge.gdshader
uniform vec3 auge_mitte[2];
uniform vec3 lid_quer[2];
uniform vec3 lid_hoch[2];
uniform float woelbt = 0.0;
uniform float bogen_hoch = 0.7;
varying vec3 rest;
varying float hair;
const vec3 NASE = vec3(0.0, -0.262, 1.560);              // von hier streicht das Fell weg

float hash1(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Haare laengs des Strichs, Mittel 0: x grobe Buesche, y feine Haare. `punkt` = Groesse eines Bildpunkts (m)
vec2 haare(vec3 p, float punkt) {
	vec3 d = p - NASE;
	float r = length(d);
	d /= r;
	vec2 uv = d.xz / (1.02 + d.y);                         // aendert sich laengs des Strichs nicht
	uv += 0.010 * (vec2(rau3(p * 55.0), rau3(p * 55.0 + 31.0)) - 0.5);        // leicht gewellt
	vec2 s = vec2(0.0);
	vec2 g = vec2(0.0001);
	float f = 64.0;
	for (int o = 0; o < 7; o++) {
		float breit = r * 2.0 / f;                         // Breite eines Haars in dieser Lage (m)
		float da = smoothstep(1.1, 2.6, breit / punkt) * smoothstep(0.00014, 0.00030, breit);
		vec2 w = da * vec2(smoothstep(0.0012, 0.0035, breit) * smoothstep(0.016, 0.007, breit), smoothstep(0.0032, 0.0012, breit));
		if (w.x + w.y > 0.01) {
			float n = rau3(vec3(uv * f + float(o) * 7.3, r / (0.004 + breit * 9.0))) - 0.5;
			s += w * n;
			g += w * w;
		}
		f *= 1.9;
	}
	return s / sqrt(g) * smoothstep(vec2(0.0), vec2(0.25), g);
}

void vertex() {
	weg = CUSTOM0.xy;
	still = CUSTOM1.xyz;
	rest = vec3(UV.x, 1.0 - UV.y, UV2.x);
	hair = clamp(1.0 - UV2.y, 0.0, 1.0);
	if (ist_lid > 0.5 && woelbt > 0.0) {
		vec3 a = vec3(abs(rest.x), rest.yz) - AUGE_MITTE;
		a = vec3(dot(a, AUGE_QUER), dot(a, AUGE_HOCH), dot(a, AUGE_VORN)) / KOPF_MASS;
		if (a.y > 0.0) {
			float r0 = AUGE_R + 0.0018;
			float ab = degrees(atan(a.y, a.z)) - 50.0 - degrees(asin(clamp(naht(a.x) / sqrt(max(1e-9, r0 * r0 - a.x * a.x)), -1.0, 1.0)));      // Grad ab der Lidkante
			int i = rest.x > 0.0 ? 0 : 1;
			vec3 vorn = cross(lid_quer[i], lid_hoch[i]) * (i == 0 ? 1.0 : -1.0);
			vec3 d = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - auge_mitte[i];
			vec3 l = vec3(dot(d, lid_quer[i]), dot(d, lid_hoch[i]), dot(d, vorn));
			float ist = atan(l.y, l.z);
			float w = mix(ist, radians(lidbogen(l.x / KOPF_MASS, bogen_hoch, r0) + ab), woelbt);
			float r = length(l.yz);
			d = lid_quer[i] * l.x + lid_hoch[i] * (r * sin(w)) + vorn * (r * cos(w));
			VERTEX = (inverse(MODEL_MATRIX) * vec4(auge_mitte[i] + d, 1.0)).xyz;
		}
	}
	float up = shell * hair * fur_length;
	vec3 comb = vec3(0.0, -0.85, -0.25);
	comb -= NORMAL * dot(comb, NORMAL);
	VERTEX += NORMAL * up * 0.72 + comb * up * shell * 0.95;
}

void fragment() {
	float fern = -VERTEX.z;
	float nah = smoothstep(2.1, 1.0, fern);
	vec3 p = rest * vec3(330.0, 330.0, 120.0);
	vec3 cell = floor(p);
	float grow = hash1(cell);
	float tone = hash1(cell + 19.0);
	float clump = hash1(floor(rest * vec3(70.0, 70.0, 26.0)) + 7.0);
	float len = mix(0.35, 1.0, grow) * mix(0.75, 1.0, clump);
	vec2 h = vec2(0.0);
	float hoch = len * (1.0 - length(fract(p).xy - 0.5) / 0.75);        // so hoch steht hier ein Haar
	if (nah > 0.0) {
		h = haare(rest, fern * 2.0 / abs(PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y));
		hoch = mix(hoch, clamp(0.31 + 0.80 * h.x + 0.85 * h.y, 0.02, 1.0), nah);
	}
	if (shell > 0.001 && shell > hoch) {
		discard;
	}
	vec3 col = COLOR.rgb;
	// Lidstrich und Lider
	float strich = 0.0;
	vec3 a = vec3(abs(rest.x), rest.yz) - AUGE_MITTE;
	a = vec3(dot(a, AUGE_QUER), dot(a, AUGE_HOCH), dot(a, AUGE_VORN)) / KOPF_MASS;
	if (a.z > -0.022 && length(a.xy) < 0.045) {
		vec3 schwarz = vec3(0.0105, 0.0078, 0.0086);
		float offen = 1.0 - lider_zu;
		float rauh = h.y * 0.0011;
		float dunkel = 0.0;
		float falte = 0.0;
		if (ist_lid > 0.5) {
			bool oben = a.y > 0.0;
			float r0 = AUGE_R + (oben ? 0.0018 : 0.0015);
			float kante = degrees(asin(clamp(naht(a.x) / sqrt(max(1e-9, r0 * r0 - a.x * a.x)), -1.0, 1.0)));
			float w = degrees(atan(a.y, a.z));
			w = oben ? w - 50.0 - kante : kante - 21.0 - w;            // Grad ab der Lidkante
			float x = abs(a.x) / MANDEL.x;
			dunkel = smoothstep(4.6, 2.0, w + rauh * 900.0) * mix(1.0, 0.9, x);
			dunkel = max(dunkel, offen);
			// das kurze Fell der Lider ist so dunkel wie das lange daneben, zur Hoehle hin tiefer
			falte = 0.34 + smoothstep(0.55, 1.0, x) * 0.25 + (oben ? smoothstep(16.0, 34.0, w) * 0.30 : 0.0);
		} else {
			float d = mandel(a.xy);
			float aussen = smoothstep(-0.4, 1.0, a.x / MANDEL.x);
			float breit = (a.y > 0.0 ? mix(0.0014, 0.0030, aussen) : mix(0.0008, 0.0014, aussen));
			dunkel = smoothstep(breit + 0.0030, breit, d + rauh) * offen;
			// geschlossen laeuft die Naht noch ein Stueck ueber die Augenwinkel hinaus
			float ueber = (abs(a.x) - MANDEL.x) / 0.0045;
			dunkel = max(dunkel, smoothstep(0.0016, 0.0004, abs(a.y + rauh * 0.5)) * smoothstep(1.0, 0.0, ueber) * smoothstep(-0.35, 0.0, ueber) * lider_zu);
			// kurzer Traenenstrich vom inneren Augenwinkel zur Nase
			float s = (-a.x - MANDEL.x + 0.001) / 0.0165;
			float mitte = -0.0050 * s;
			dunkel = max(dunkel, 0.80 * smoothstep(0.0028, 0.0006, abs(a.y - mitte + rauh) + 0.0014 * s) * smoothstep(-0.05, 0.05, s) * smoothstep(1.0, 0.45, s));
			falte = 0.20 * smoothstep(0.0040, 0.0, d);
			dunkel = max(dunkel, smoothstep(0.0016, 0.0008, length(a) - AUGE_R));      // Augenhoehle
			falte = max(falte, 0.50 * lider_zu * smoothstep(0.0016, 0.0003, abs(d + 0.0002) + rauh * 0.4));      // der feste Rand um das geschlossene Lid
			dunkel *= smoothstep(-0.022, -0.017, a.z);
		}
		col *= 1.0 - falte;
		strich = clamp(dunkel, 0.0, 1.0);
		col = mix(col, schwarz, strich);
	}
	// feine dunkle Rinne von der Nase zur Lippe, darin endet der kurze Steg der Nase
	col = mix(col, vec3(0.085, 0.055, 0.058), 0.75 * smoothstep(0.0165, 0.0095, length((rest - vec3(0.0, -0.262, 1.5600)) * vec3(1.0, 1.0, 1.25)) + 0.0012 * h.y));
	col = mix(col, vec3(0.045, 0.030, 0.033), 0.60 * smoothstep(0.0021, 0.0003, abs(rest.x) + 0.0005 * h.y) * smoothstep(-0.238, -0.246, rest.y) * smoothstep(1.534, 1.540, rest.z)
		* smoothstep(1.566, 1.562, rest.z));
	float shade = mix(mix(0.50, 0.38, nah), mix(1.12, 1.02, nah), smoothstep(0.0, 0.85, shell));
	shade = mix(0.94, shade, smoothstep(0.08, 0.40, hair));
	float korn = (0.86 + 0.24 * tone) * (0.93 + 0.14 * clump);
	korn = mix(korn, clamp(0.98 + 0.42 * h.x + 0.95 * h.y, 0.55, 1.5), nah);
	ALBEDO = col * shade * korn;
	ROUGHNESS = 0.9;
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_tint * edge * rim * (0.25 + 0.75 * shell) * (0.3 + col) * (1.0 - strich);
	vec2 licht = durchstroemt(film_zeit - 20.0);
	float weiss = smoothstep(0.10, 0.45, COLOR.b);                     // Kehle und Halsfell ueberstrahlen sonst
	ALBEDO *= 1.0 - 0.14 * weiss;
	if (licht.x > 0.002) {
		tone = mix(tone, clamp(0.5 + 1.6 * h.y, 0.0, 1.0), nah);
		// Das Fell behaelt seine Farbe: das Licht steht nur in duennen, verzweigten Adern und dort vor allem auf den Haarspitzen
		float fuss = 0.0;
		float ader = feine_ader(still, fuss);
		// im Gesicht wird es ganz schwach, sobald sie in die Kamera sieht
		float gesicht = smoothstep(1.40, 1.50, rest.z) * smoothstep(10.1, 10.7, film_zeit - 20.0);
		float hell = licht.x * mix(1.0, 0.14, gesicht);
		float spitze = smoothstep(0.30, 0.85, shell) * (0.35 + 1.3 * tone * tone);
		spitze = mix(0.50, spitze, smoothstep(0.05, 0.30, hair));      // kurzes Fell hat keine Spitzen
		vec3 innen = vec3(0.42, 0.10, 0.95) * (0.05 + 0.50 * fuss);
		vec3 aussen = mix(vec3(0.62, 0.26, 1.20), vec3(0.95, 0.62, 1.45), licht.y) * 2.6 * ader;
		EMISSION += hell * mix(vec3(1.0), vec3(0.52, 0.55, 0.50), weiss) * (innen + aussen * spitze) * (0.70 + 0.50 * edge) * mix(1.0, korn * korn, nah) * (1.0 - 0.75 * strich);
		// neben der hellen Ader steht das rote Fell etwas dunkler; im weissen zeichnen sich die Adern violett ab, statt es nur aufzuhellen
		float satt = smoothstep(0.02, 0.80, hell);
		ALBEDO *= mix(vec3(1.0 - 0.45 * satt * fuss), mix(vec3(1.0), vec3(0.70, 0.56, 0.88), satt * (0.45 + 0.25 * fuss)), weiss);
	}
}

// Burley wie im Vorgabestoff. Nur die violetten Lampen des Manastroms wirken anders: auf rotem Fell gaebe ihr Licht Lachsrot, hier wird es Violett, und
// das weisse Fell an Kehle und Hals nehmen sie weniger mit (es stand am Anschlag).
void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	float nv = max(dot(NORMAL, VIEW), 1e-4);
	float lh = clamp(dot(LIGHT, normalize(VIEW + LIGHT)), 0.0, 1.0);
	float f = 2.0 * lh * lh * ROUGHNESS - 0.5;
	vec3 farbe = LIGHT_COLOR;
	if (!LIGHT_IS_DIRECTIONAL && farbe.b > farbe.r) {
		float violett = smoothstep(0.75, 0.60, farbe.g / max(farbe.r, 1e-5));
		float bunt = smoothstep(0.55, 0.88, 1.0 - ALBEDO.b / max(ALBEDO.r, 1e-5));
		farbe *= mix(mix(vec3(0.50, 0.55, 0.38), vec3(0.15, 0.55, 1.1), bunt), vec3(1.0), 1.0 - violett);
	}
	DIFFUSE_LIGHT += farbe * ATTENUATION * nl / PI * (1.0 + f * pow(1.0 - nv, 5.0)) * (1.0 + f * pow(1.0 - nl, 5.0));
}
