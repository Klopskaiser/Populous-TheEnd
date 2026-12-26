shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 8: ein Lichtstrom, wie seidiger Rauch oder fluessiges Licht. Die Huelle ist ein Schlauch um die Bahn (UV.x laengs, UV.y ringsum);
// ab ihr geht der Sehstrahl in kleinen Schritten durch den Strom, die Stelle s der Bahn zieht dabei mit. So stimmt er aus jeder Richtung.
// Liegt mit render_priority ueber dem Dunst (100), der sonst das Licht nach der Tiefe des Hintergrunds verschluckt.

#include "moor_strom.gdshaderinc"

uniform sampler2D tiefe : hint_depth_texture, filter_nearest;
uniform float schlaengeln = 0.55;  // so weit wandert der Kern im Strom hin und her (Dicken)
uniform float vor_grund = 1.0;     // ueber so viele Dicken laeuft er vor dem aus, was dahinter steht
uniform float weit = 3.4;          // Huelle: so viele Dicken
varying float stelle;
varying vec3 welt;

void vertex() {
	float s = mix(ende, kopf, UV.x);
	vec3 n = strom_quer(s);
	vec3 r = strom_richtung(s);
	n = normalize(n - r * dot(n, r));
	float w = UV.y * TAU;
	float rand = strom_ort(s).w * 1.45 * weit * sqrt(smoothstep(0.0, 0.10, min(UV.x, 1.0 - UV.x) * (kopf - ende)));
	vec3 aus = n * cos(w) + cross(r, n) * sin(w);
	welt = strom_ort(s).xyz + aus * rand;
	stelle = s;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(welt, 1.0);
}

void fragment() {
	vec3 blick = normalize(welt - CAMERA_POSITION_WORLD);
	vec4 g = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(tiefe, SCREEN_UV).r, 1.0);
	float grund = length(g.xyz / g.w) - length(welt - CAMERA_POSITION_WORLD);     // so weit ist es bis zu dem, was dahinter steht
	float s = stelle;
	float dick = strom_ort(s).w;
	float h = dick * 0.24 * h12(FRAGCOORD.xy);
	vec3 licht = vec3(0.0);
	float durch = 1.0;
	for (int i = 0; i < 110; i++) {
		if (h > grund || durch < 0.02) {
			break;
		}
		vec3 p = welt + blick * h;
		for (int k = 0; k < 2; k++) {
			s = clamp(s + dot(p - strom_ort(s).xyz, strom_richtung(s)) / strom_mass(s), ende, kopf);
		}
		vec3 r = strom_richtung(s);
		// sieht man laengs hinein, sind die Schritte groesser
		float schritt = dick * mix(0.24, 0.9, pow(abs(dot(r, blick)), 4.0));
		float schraeg = max(length(cross(r, blick)), 0.15);      // laeuft er auf die Kamera zu, sammelt sich sonst zu viel Licht
		vec3 n = strom_quer(s);
		n = normalize(n - r * dot(n, r));
		vec3 d = p - strom_ort(s).xyz;
		float weich = smoothstep(0.0, dick * vor_grund, grund - h);        // laeuft weich in Robe und Stein aus
		h += schritt;
		if (i > 6 && length(d) > dick * 1.5 * weit) {
			break;
		}
		float breit = max(strom_dick(s), 0.0015);
		float f = s - fluss;
		vec2 q = vec2(dot(d, n), dot(d, cross(r, n)));
		// der Kern schlaengelt sich im Strom, die Lagen drehen sich langsam umeinander
		q += breit * schlaengeln * vec2(sin(f * 5.1 + film_zeit * 0.8), cos(f * 4.3 - film_zeit * 0.7));
		float w = f * 2.6 + film_zeit * 0.9;
		q = mat2(vec2(cos(w), sin(w)), vec2(-sin(w), cos(w))) * q;
		vec2 e = q / breit;
		float x = dot(e, e);
		// Seide: gefaltete Lagen, in die Laenge gezogen
		vec3 falten = vec3(e * 0.80, f * 2.6);
		falten.xy += 1.3 * vec2(rau3(vec3(e * 0.5, f * 1.5 + film_zeit * 0.4)), rau3(vec3(e * 0.5 + 9.0, f * 1.5 - film_zeit * 0.3)));
		float seide = fbm3(falten, 3) / 0.875;
		float falte = pow(1.0 - abs(2.0 * seide - 1.0), 4.0);
		falte *= 0.55 + 0.9 * rau3(vec3(e * 1.9, f * 7.0));
		float leib = exp(-0.5 * x) * (0.16 + 1.15 * falte);
		float huelle = exp(-0.5 * x / 4.4) * smoothstep(0.30, 0.68, seide) * 0.30;
		float kern = exp(-0.5 * x / 0.22) * (0.35 + 0.65 * falte);
		float rand = smoothstep(1.0, 0.55, length(d) / (dick * 1.42 * weit));      // vor der Huelle ausgelaufen, sonst zieht sie auf dunklem Haar eine Kante
		float hell = kraft * (1.0 + 0.7 * strom_stoss(s)) * rand * smoothstep(0.0, 0.70, kopf - s);      // die Spitze verweht
		float a = 1.0 - exp(-(1.05 * leib + huelle + 0.55 * kern) * hell * weich * schritt / dick * 0.80 * schraeg);
		vec3 farbe = mix(vec3(0.38, 0.09, 1.00), vec3(0.74, 0.36, 1.40), smoothstep(0.12, 0.85, leib));
		farbe = mix(farbe, vec3(1.45, 1.12, 1.80), clamp(kern * 0.9 + 0.35 * smoothstep(0.55, 1.1, leib), 0.0, 1.0) * mix(0.15, 1.0, min(kraft, 1.0)));
		licht += durch * a * farbe * (0.85 + 0.25 * hell);
		durch *= 1.0 - a * 0.85;
	}
	ALBEDO = licht;
	ALPHA = clamp(1.0 - durch, 0.0, 1.0);
}
