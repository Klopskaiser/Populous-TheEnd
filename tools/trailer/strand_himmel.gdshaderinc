// Trailer Nr. 7: Farbe des Himmels ueber Perlgrund je Richtung. Kuppel, Spiegelung im Wasser und Umgebungslicht nehmen dieselbe Formel.
// wolken: Panorama aus strand_wolken.gdshader (u um die Hochachse, v Hoehe 0..60 Grad), rgb Licht, a Deckung.

uniform sampler2D wolken : filter_linear, repeat_enable;
uniform vec3 sonne = vec3(-0.62, 0.26, -0.74);
uniform float groesse = 0.135;
uniform float dunkel = 0.0;

const float WOLKEN_HOCH = 1.047;

vec3 himmel_grund(vec3 d, float w) {
	float h = max(d.y, 0.0);
	vec3 col = mix(vec3(0.70, 0.89, 0.97), vec3(0.30, 0.64, 0.94), smoothstep(0.0, 0.26, h));
	col = mix(col, vec3(0.09, 0.34, 0.80), smoothstep(0.16, 0.85, h));
	// heller Hof um die blaue Sonne
	col = mix(col, vec3(0.86, 0.97, 1.0), 0.75 * exp(-max(w - groesse, 0.0) * 7.0));
	return col;
}

vec4 himmel_wolken(vec3 d) {
	float u = atan(d.x, -d.z) / 6.2831853 + 0.5 + film_zeit * 0.00006;
	float v = asin(clamp(d.y, -1.0, 1.0)) / WOLKEN_HOCH;
	vec4 c = textureLod(wolken, vec2(u, clamp(1.0 - v, 0.002, 0.998)), 0.0);
	c.a *= smoothstep(1.0, 0.8, v) * smoothstep(-0.01, 0.0, v);
	return c;
}

// Gewitter (dunkel 0..1). Es liegt auf einer Wolkendecke (Ebene ueber der Kamera, Lage q) und zieht mit gezackter Front von der Bucht her auf;
// die Decke dreht sich um die Wasserhose und stroemt auf sie zu (log-Spirale, laeuft endlos nach innen). Nach dem Sturm (auf 0..1) reissen
// Loecher hinein, zuerst um die Sonne.
uniform vec2 strom = vec2(-1.0, -0.8);     // Kopf der Wasserhose in Lagen q (strand.gd)
uniform float auf = 0.0;
uniform float zuck = 0.0;                  // Blitz

float sonnenabstand(vec3 d) {
	return acos(clamp(dot(d, normalize(sonne)), -1.0, 1.0));
}

vec3 gewitter_farbe(vec3 d, vec3 col, int okt) {
	if (dunkel < 0.0005) {
		return col;
	}
	float h = max(d.y, 0.0);
	vec2 q = d.xz / (h + 0.26) - strom;
	float r = length(q) + 0.05;
	float w = atan(q.y, q.x) + 1.10 * log(r) + film_zeit * 0.78;
	float zug = log(r) + film_zeit * 0.42;
	// grosse Ballen, darauf kleinere, die im Zug etwas laenger werden
	float n = fbm3(vec3(vec2(cos(w), sin(w)) * 2.6, zug * 2.8), okt) / 0.94;
	vec2 k = vec2(cos(w + 0.5 * n), sin(w + 0.5 * n));
	float fein = fbm3(vec3(k * 9.0 + 9.0, zug * 5.5 + 1.6 * n), okt - 1) / 0.90;
	n = 0.60 * n + 0.40 * fein;
	float ab = sonnenabstand(d);
	// Front: 0 ueber der Bucht, 1 hinter dem Land
	float weit = 0.5 - 0.5 * dot(d.xz, normalize(strom));
	float reif = clamp(dunkel / 0.92, 0.0, 1.0);
	float kante = auf > 0.0 ? 1.3 : -0.20 + 0.75 * reif + 3.2 * max(reif - 0.75, 0.0);
	float g = smoothstep(kante + 0.07, kante - 0.07, weit + 0.42 * (n - 0.5) - 0.10 * (1.0 - smoothstep(0.0, 0.20, h)));
	g *= mix(0.50, 1.0, smoothstep(0.55, -0.35, d.x));
	float loch = mix(-0.20, 0.46, auf) + 0.24 * auf * exp(-ab * 2.4);
	g *= mix(1.0, smoothstep(loch - 0.07, loch + 0.16, n), smoothstep(0.0, 0.10, auf)) * mix(1.0, 0.75, auf);
	if (g < 0.001) {
		return col;
	}
	// unten ein heller Streif ueber dem Horizont, oben schwer und blaugrau; die Raender zur Luecke hin heller
	vec3 sturm = mix(vec3(0.46, 0.57, 0.63), vec3(0.195, 0.250, 0.325), smoothstep(0.0, 0.22, h));
	sturm *= 0.55 + 1.00 * smoothstep(0.26, 0.74, n);
	sturm += vec3(0.17, 0.195, 0.21) * smoothstep(0.50, 0.78, fein) * smoothstep(0.35, 0.6, n);
	sturm = mix(sturm, vec3(0.62, 0.74, 0.84) * (0.55 + 0.7 * n), auf * 0.85);
	// die Sonne steht als blasse Scheibe dahinter
	float scheibe = smoothstep(groesse + 0.006, groesse - 0.010, ab);
	sturm = mix(sturm, vec3(0.46, 0.64, 0.84) * (0.62 + 0.62 * n), scheibe * mix(0.35, 0.85, smoothstep(0.36, 0.62, n)));
	sturm += vec3(0.10, 0.14, 0.18) * exp(-max(ab - groesse, 0.0) * 9.0) * (1.0 - scheibe);
	sturm += vec3(0.42, 0.52, 0.58) * zuck * (0.35 + n) * exp(-r * 0.55);
	return mix(col, sturm, g * 0.96);
}

// Lichtstrahlen aus den Luecken, schraeg von oben links wie das Hauptlicht (0..1)
uniform vec3 strahl_von = vec3(-0.66, 0.74, 0.10);
float strahlen(vec3 d) {
	vec3 s = normalize(strahl_von);
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), s));
	vec3 y = cross(s, x);
	vec2 p = vec2(dot(d, x), dot(d, y));
	float w = atan(p.x, -p.y);
	float n = rau2(vec2(w * 15.0 + 3.0, film_zeit * 0.22)) * 0.62 + rau2(vec2(w * 37.0 - 7.0, film_zeit * 0.35 + 4.0)) * 0.38;
	return smoothstep(0.42, 0.78, n);
}

// Bildfarben (wie man sie sieht) -> Licht
vec3 zu_licht(vec3 c) {
	return pow(max(c, vec3(0.0)), vec3(2.3)) * 1.05;
}
