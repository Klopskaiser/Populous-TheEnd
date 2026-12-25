shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;

// Trailer Nr. 7: das Meer am Strand. Wasserstand aus strand_welle.gdshaderinc; der Grund kommt aus dem fertigen Bild und wird je nach Tiefe
// tuerkis bis blau. Das Netz liegt ueberall mindestens 3 mm ueber dem Sand: wo kein Wasser steht, malt es nur die Spiegelung des nassen Sands,
// so gibt es am Saum weder Kante noch Flimmern. Es wird vor allen anderen durchsichtigen Dingen gemalt (render_priority in strand.gd).

#include "gemeinsam.gdshaderinc"
#include "strand_welle.gdshaderinc"
#include "strand_gelaende.gdshaderinc"
#include "strand_himmel.gdshaderinc"

uniform sampler2D bild : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D tiefe : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D wellen : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D schaum : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 hose = vec2(-28.0, -22.0);      // Fuss der Wasserhose (strand.gd)
varying vec3 welt;

float brandung(vec2 p, float t, float sand) {
	float riff = smoothstep(-2.2, -0.5, sand) * smoothstep(70.0, 110.0, length(p));
	if (riff < 0.001) {
		return 0.0;
	}
	float u = t / 5.0 + sin(p.y * 0.03) * 0.6 + sin(p.y * 0.011 + 1.0) - p.x * 0.012;
	float lauf = fract(u);
	return riff * (0.35 + 0.9 * pow(1.0 - abs(lauf - 0.5) * 2.0, 2.0) * (0.5 + 0.8 * rau2(vec2(p.y * 0.07, floor(u)))));
}

void vertex() {
	VERTEX.xz = netz_ort(VERTEX.xz);
	welt = VERTEX;
	float sand = sandhoehe(welt.xz);
	float t = film_zeit - 20.0;
	welt.y = max(wasserstand(welt.x, welt.z, t) + brandung(welt.xz, t, sand), sand + 0.003);
	VERTEX.y = welt.y;
}

vec3 kraeusel(vec2 p, float t) {
	vec2 a = texture(wellen, p * 0.115 + vec2(0.020, 0.006) * t).rg - 0.5;
	vec2 b = texture(wellen, p.yx * 0.31 + vec2(-0.028, 0.041) * t).gr - 0.5;
	vec2 c = texture(wellen, p * 1.05 + vec2(0.11, -0.07) * t).rg - 0.5;
	vec2 g = texture(wellen, p * 0.021 + vec2(0.006, 0.002) * t).rg - 0.5;
	return vec3(a * 0.42 + b * 0.30 + g * 0.30, length(c)) + vec3(c * 0.22, 0.0);
}

vec3 punkt(vec2 uv, float d, mat4 inv) {
	vec4 v = inv * vec4(uv * 2.0 - 1.0, d, 1.0);
	return v.xyz / v.w;
}

// Spiegelung dessen, was schon im Bild steht: Strahl durch die Tiefenkarte. a = Treffer
vec4 spiegel(vec3 von, vec3 ri, mat4 proj, mat4 inv, float matt) {
	float l = 0.05;
	float vor = 0.0;
	for (int i = 0; i < 34; i++) {
		vec3 q = von + ri * l;
		vec4 c = proj * vec4(q, 1.0);
		vec2 uv = c.xy / c.w * 0.5 + 0.5;
		if (q.z > -0.04 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			return vec4(0.0);
		}
		float d = textureLod(tiefe, uv, 0.0).r;
		float z = punkt(uv, d, inv).z;
		if (d > 0.0 && q.z < z && z - q.z < (l - vor) * 1.6 + 0.05) {
			float a = vor;
			float b = l;
			for (int k = 0; k < 5; k++) {
				float m = 0.5 * (a + b);
				vec3 qm = von + ri * m;
				vec4 cm = proj * vec4(qm, 1.0);
				vec2 um = cm.xy / cm.w * 0.5 + 0.5;
				if (qm.z < punkt(um, textureLod(tiefe, um, 0.0).r, inv).z) {
					b = m;
				} else {
					a = m;
				}
			}
			vec4 ce = proj * vec4(von + ri * b, 1.0);
			vec2 ue = ce.xy / ce.w * 0.5 + 0.5;
			vec2 rand = smoothstep(vec2(0.0), vec2(0.06), ue) * smoothstep(vec2(1.0), vec2(0.94), ue);
			vec3 c = textureLod(bild, ue, 0.0).rgb;
			if (matt > 0.0) {        // nasser Sand spiegelt verwaschen
				vec2 a1 = vec2(0.006, 0.004) * matt;
				vec2 a2 = vec2(-0.003, 0.012) * matt;
				c = 0.2 * (c + textureLod(bild, ue + a1, 0.0).rgb + textureLod(bild, ue - a1, 0.0).rgb + textureLod(bild, ue + a2, 0.0).rgb + textureLod(bild, ue - a2, 0.0).rgb);
			}
			return vec4(c, rand.x * rand.y);
		}
		vor = l;
		l *= 1.24;
	}
	return vec4(0.0);
}

void fragment() {
	float t = film_zeit - 20.0;
	vec2 p = welt.xz;
	vec3 zu = CAMERA_POSITION_WORLD - welt;
	float weit = length(zu);
	vec3 v = zu / weit;
	// der Wolkenschatten kommt von der Wasserhose her ueber die Bucht; nach dem Sturm wandern Sonnenflecken darueber
	float schatten = dunkel;
	if (dunkel > 0.0) {
		float reif = clamp(dunkel / 0.92, 0.0, 1.0);
		float fern_ = min(length(p - hose) / 90.0, 1.1) + 0.25 * (rau2(p * 0.05) - 0.5);
		float flecken = smoothstep(0.35, 0.62, rau2(p * vec2(0.07, 0.045) + vec2(0.35, 0.10) * t) + 0.25 * auf);
		schatten = auf > 0.0 ? dunkel * mix(1.0, 1.25 - 1.25 * flecken, smoothstep(0.0, 0.3, auf)) : 0.92 * smoothstep(reif * 1.9, reif * 1.9 - 0.7, fern_) * smoothstep(0.0, 0.04, reif);
	}
	float hell = 1.0 - 0.72 * schatten;
	float see = seegang(t);
	float sand = sandhoehe(p);
	float riff = brandung(p, t, sand);
	float stand = wasserstand(p.x, p.y, t);
	float tief = stand + riff - sand;
	float drin = smoothstep(0.0, 0.006, tief);
	vec4 w = strand_welle(p.x, p.y, t);

	// Flaeche: grosse Wellen aus der Formel, Kraeusel aus der Karte
	float e = 0.05 + weit * 0.004;
	vec2 g = vec2(wasserstand(p.x + e, p.y, t), wasserstand(p.x, p.y + e, t)) - stand;
	vec3 kr = kraeusel(p, t);
	float ruhig = mix(0.10, 1.0, smoothstep(0.0, 0.5, tief)) * mix(1.0, 0.45, smoothstep(20.0, 260.0, weit)) * (1.0 + 1.6 * schatten);
	vec2 schraeg = g / e + kr.xy * ruhig;
	vec3 n = normalize(vec3(-schraeg.x, 1.0, -schraeg.y));
	vec3 nk = normalize(mix(vec3(0.0, 1.0, 0.0), n, drin));
	nk = normalize(nk + v * max(0.02 - dot(nk, v), 0.0));

	// Grund, gebrochen
	vec2 ver = -(VIEW_MATRIX * vec4(schraeg.x, 0.0, schraeg.y, 0.0)).xy * vec2(1.0, 1.6) * clamp(tief, 0.0, 0.8) * 0.16 / max(weit * 0.28, 0.6);
	vec2 uv = SCREEN_UV + ver * drin;
	vec3 unten = punkt(uv, textureLod(tiefe, uv, 0.0).r, INV_PROJECTION_MATRIX);
	if (unten.z > VERTEX.z) {        // dort steht etwas vor dem Wasser
		uv = SCREEN_UV;
		unten = punkt(uv, textureLod(tiefe, uv, 0.0).r, INV_PROJECTION_MATRIX);
	}
	vec3 grund = textureLod(bild, uv, 0.0).rgb;
	float unter = max(welt.y - (INV_VIEW_MATRIX * vec4(unten, 1.0)).y, 0.0);
	unter = min(unter, max(tief, 0.0) + 0.3);
	// zum Saeplatz hin (z > -3) faerbt schon knietiefes Wasser, sonst stuende sie in Graubraun
	float weg = unter * 1.45 + 0.9 * smoothstep(0.03, 0.16, unter) * smoothstep(-3.0, 1.0, p.y);
	vec3 durch = exp(-weg * vec3(1.05, 0.105, 0.120));
	vec3 trueb = mix(vec3(0.012, 0.40, 0.42), vec3(0.006, 0.200, 0.400), smoothstep(1.4, 4.0, tief));
	trueb = mix(trueb, vec3(0.006, 0.075, 0.270), smoothstep(5.0, 15.0, tief));
	trueb = mix(trueb, vec3(0.010, 0.125, 0.250), 0.88 * schatten);
	vec3 wasser = grund * durch * mix(vec3(1.0), vec3(0.45, 0.68, 1.12), 0.9 * schatten) + trueb * hell * hell * (1.0 - exp(-weg * mix(1.2, 0.42, smoothstep(0.3, 1.2, tief))));
	// Licht scheint durch die Kaemme
	wasser += vec3(0.02, 0.20, 0.17) * hell * smoothstep(0.02, 0.12, stand) * smoothstep(1.0, 4.0, w.z) * smoothstep(60.0, 20.0, w.z);

	// Spiegelung
	vec3 r = reflect(-v, nk);
	r.y = abs(r.y);
	float ab = sonnenabstand(r);
	vec3 him = himmel_grund(r, ab);
	vec4 wo = himmel_wolken(r);
	him = mix(him, wo.rgb, wo.a);
	him = zu_licht(gewitter_farbe(r, him, 3));
	him += (vec3(0.25, 0.75, 1.7) * smoothstep(groesse + 0.01, groesse - 0.02, ab) + vec3(0.9, 1.3, 1.7) * smoothstep(0.06, 0.0, ab)) * (1.0 - schatten);
	float flach = 1.0 - max(dot(nk, v), 0.0);
	float fres = 0.02 + 0.98 * flach * flach * flach * flach * flach;
	float feucht = strand_nass(p.x, p.y, t, sand).x * smoothstep(0.30, 0.75, strand_nass(p.x, p.y, t, sand).x) * smoothstep(80.0, 40.0, weit);
	// fern zeigt der nasse Sand kaum Spiegelbild, sonst steht der Hain darin wie eine Mauer
	float mauer = (1.0 - drin) * smoothstep(4.0, 9.0, weit);
	float anteil = mix(fres * 0.60 * feucht, fres * 0.50, drin) * mix(1.0, 0.5, mauer);
	// zum Land hin steht der Hain am Horizont, nicht der helle Himmel
	float land = smoothstep(0.1, 0.4, r.x) * (1.0 - smoothstep(0.30, 0.55, r.y));
	him = mix(him, vec3(0.16, 0.20, 0.12) * hell, 0.8 * land);
	if (anteil > 0.01) {
		vec3 rs = normalize((VIEW_MATRIX * vec4(reflect(-v, normalize(mix(vec3(0.0, 1.0, 0.0), nk, 0.55))), 0.0)).xyz);
		vec4 sp = spiegel(VERTEX, rs, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, 1.0 - drin);
		him = mix(him, sp.rgb, sp.a * mix(1.0, 0.35, land * (1.0 - drin)) * mix(1.0, 0.25, mauer));
	}
	vec3 col = mix(mix(grund, wasser, drin), him, anteil);

	// Schaum
	vec2 fp = p + vec2(0.35, 0.0) * strand_form(w.x) + 0.05 * kr.xy;
	float netz = texture(schaum, fp * 0.55).r;
	float netz2 = texture(schaum, fp.yx * 1.35 + 0.3).r;
	float fein = texture(schaum, fp * 2.1).g;
	float fleck = texture(schaum, p * vec2(0.05, 0.031) + vec2(0.0, 0.17 * w.w)).b;
	float muster = clamp(0.50 * netz + 0.28 * netz2 + 0.34 * fein, 0.0, 1.0);
	float rand = tief / 0.075;       // Abstand zur Wasserkante in m
	float steigt = smoothstep(0.30, 0.42, w.x);
	float neu = smoothstep(0.0, 0.14, w.x);        // die naechste Welle bringt neuen Schaum, ohne Sprung am Wechsel
	float dicht = smoothstep(0.55, 0.0, rand) * mix(0.42, 0.95, neu * (1.0 - steigt)) * (1.0 - smoothstep(0.1, 1.0, w.z));
	dicht = max(dicht, smoothstep(2.6, 0.2, rand) * mix(0.16, 0.46, neu * (1.0 - smoothstep(0.3, 0.8, w.x))) * (1.0 - smoothstep(0.0, 2.5, w.z)));
	// ab dem Sturm reissen die Schaumbaender auf (bleibt auch danach so)
	float wild = smoothstep(10.6, 12.4, t);
	float bricht = smoothstep(1.2, 4.0, w.z) * (1.0 - smoothstep(11.0, 17.0, w.z)) * smoothstep(0.46, 0.72, fleck + 0.25 * (w.y - 0.8));
	// brechender Kamm: vorn dicht, dahinter zerreisst er zu Fetzen
	dicht = max(dicht, bricht * smoothstep(0.15, 0.27, w.x + 0.10 * (netz2 - 0.4)) * mix(mix(0.92, 0.72, wild), 0.0, smoothstep(0.27, mix(0.80, 0.50, wild), w.x)));
	dicht = max(dicht, smoothstep(0.25, 0.9, riff) * (0.55 + 0.5 * fleck));
	if (wild > 0.0) {
		float grob = texture(schaum, (p + vec2(-0.30, 0.0) * t) * 0.17 + 0.05 * kr.xy).r;
		muster = mix(muster, clamp(0.46 * grob + 0.30 * netz + 0.14 * netz2 + 0.22 * fein, 0.0, 1.0), wild);
		vec2 lauf = p + vec2(-0.30, 0.0) * t;
		float loch = texture(schaum, lauf * vec2(0.17, 0.11)).b * 0.6 + texture(schaum, lauf.yx * vec2(0.42, 0.55) + 0.4).b * 0.4;
		dicht *= mix(1.0, smoothstep(0.50, 0.70, loch) * 0.90, wild * smoothstep(1.2, 4.0, w.z));
	}
	float kamm = 0.0;
	if (see > 0.0) {
		// Schaumkaemme auf den Sturmwellen, am Ruecken zerrissen, und Windstreifen, die auf die Hose zulaufen
		float draussen = see * smoothstep(2.0, 9.0, w.z);
		float hoch = sturmsee(p.x, p.y, t).y;
		float hinten = sturmsee(p.x + 0.8, p.y + 0.3, t).y;
		float wurf = texture(schaum, p * vec2(0.115, 0.075) - 0.012 * t).b;
		kamm = smoothstep(0.66, 0.90, hoch + 0.95 * (wurf - 0.5)) * smoothstep(260.0, 60.0, weit);
		float fahne = smoothstep(0.66, 0.98, hinten + 0.95 * (wurf - 0.5)) * 0.52 * smoothstep(60.0, 20.0, weit);
		vec2 o = p - vec2(-28.0, -22.0);
		float ferne = length(o);
		float ps = (atan(o.y, o.x) + 0.55 * log(ferne)) / 6.2831853;
		vec2 su = vec2(ps * 52.0, log(ferne) * 0.62 + 0.085 * t);
		float streif = textureGrad(schaum, su, vec2(0.12, 0.0) * weit / ferne / 40.0, vec2(0.0, 0.02)).b;
		streif = smoothstep(0.56, 0.78, streif) * smoothstep(4.0, 12.0, ferne) * smoothstep(70.0, 25.0, weit) * (0.45 + 0.55 * wurf);
		dicht = max(dicht, draussen * max(max(0.80 * kamm, fahne), 0.55 * streif));
	}
	dicht *= drin;
	float deck = smoothstep(1.0 - dicht, 1.34 - dicht, muster + 0.10) * smoothstep(0.0, 0.10, dicht);
	// Schaum ist nicht flach weiss: Blasen, Schatten auf der Vorderseite der Welle
	float hang = clamp(dot(normalize(vec3(-schraeg.x * 2.2, 1.0, -schraeg.y * 2.2)), normalize(vec3(-0.66, 0.74, 0.34))) * 1.35, 0.0, 1.15);
	vec3 weiss = mix(vec3(0.42, 0.66, 0.74), vec3(0.93, 0.97, 0.97), clamp(hang * (0.45 + 0.55 * fein + 0.35 * netz) + 0.5 * kamm, 0.0, 1.0)) * mix(hell, 1.0 - 0.50 * schatten, wild * smoothstep(420.0, 140.0, weit)) * mix(vec3(1.0), vec3(0.88, 0.98, 1.0), wild * schatten);
	weiss *= mix(1.0, 0.62 + 0.55 * netz + 0.20 * fein, wild);
	col = mix(col, weiss, clamp(deck, 0.0, 1.0) * 0.93);

	ALBEDO = col;
	ALPHA = 1.0;
}
