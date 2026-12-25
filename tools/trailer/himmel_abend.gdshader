shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled, depth_draw_never;

// Trailer, Einstellung 5: Abendhimmel unter der blauen Sonne ("Abendblau"), unten ein Wolkenmeer.
// Die Wolken werden je Bildpunkt durchlaufen; ort = Kamera im Wolkenraum (m), y = Hoehe ueber den Kuppen.

#include "gemeinsam.gdshaderinc"

uniform vec3 sonne = vec3(-0.62, 0.06, -0.78);
uniform float groesse = 0.20;
uniform vec3 ort = vec3(0.0, 40.0, 0.0);
uniform sampler3D wolken : filter_linear_mipmap, repeat_enable;

const float OBEN = 0.0;
const float UNTEN = -95.0;
varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

vec3 himmel(vec3 d, float w) {
	float h = d.y;
	float hin = 0.5 + 0.5 * dot(normalize(d.xz), normalize(sonne.xz));      // 1 = zur Sonne, 0 = gegenueber
	vec3 band = mix(vec3(0.66, 0.20, 0.36), vec3(0.30, 0.40, 0.92), smoothstep(0.50, 1.0, hin));
	vec3 mitte = mix(vec3(0.25, 0.10, 0.38), vec3(0.15, 0.15, 0.62), smoothstep(0.4, 1.0, hin));
	vec3 oben = vec3(0.022, 0.026, 0.135);
	vec3 col = mix(band, mitte, smoothstep(0.0, 0.20, h));
	col = mix(col, oben, smoothstep(0.10, 0.72, h));
	col += vec3(0.60, 0.16, 0.26) * exp(-pow((h - 0.055) / 0.055, 2.0)) * smoothstep(0.99, 0.70, hin) * 0.55;
	col += vec3(0.16, 0.40, 1.00) * (0.75 * exp(-max(w - groesse, 0.0) * 6.5) + 0.22 * exp(-max(w - groesse, 0.0) * 2.0));
	return col;
}

float dichte(vec3 p, float t) {
	float lod = log2(max(t / 260.0, 1.0));
	float gross = textureLod(wolken, vec3(p.x, p.y * 0.8, p.z) / 620.0, lod).r;
	float weit = textureLod(wolken, vec3(p.z, 40.0, p.x) / 1900.0 + 0.3, 0.0).r;
	float kuppe = mix(UNTEN + 14.0, OBEN, smoothstep(0.12, 0.88, gross * 0.72 + weit * 0.45));
	float d = kuppe - p.y;
	if (d < -16.0) {
		return 0.0;
	}
	float fein = textureLod(wolken, p / 118.0 + vec3(0.0, film_zeit * 0.004, 0.0), lod + 0.5).g;
	float fein2 = textureLod(wolken, p.zxy / 37.0, lod + 1.5).g;
	return clamp((d + (fein - 0.62) * 34.0 + (fein2 - 0.5) * 9.0) / 11.0, 0.0, 1.0);
}

void fragment() {
	vec3 d = normalize(dir);
	vec3 s = normalize(sonne);
	float w = acos(clamp(dot(d, s), -1.0, 1.0));
	vec3 col = himmel(vec3(d.x, max(d.y, 0.0), d.z), w);
	// Sterne nur hoch oben, wo es schon dunkel ist
	vec3 c = d * 95.0 + 200.0;
	vec3 z = floor(c);
	float stern = step(h13(z), 0.035) * (1.0 - smoothstep(0.05, 0.16, length(fract(c) - 0.5 - 0.25 * (h13(z + 7.0) - 0.5))));
	col += vec3(0.8, 0.85, 1.0) * stern * smoothstep(0.24, 0.62, d.y) * 0.8;
	// die Sonne, gross und tief
	vec3 wirbel = d * 26.0 + 1.6 * vec3(rau3(d * 21.0), rau3(d.yzx * 19.0 + 5.0), rau3(d.zxy * 23.0 + 9.0));
	float rau = fbm3(wirbel + film_zeit * 0.01, 6);
	vec3 ball = mix(vec3(0.20, 0.52, 1.24), vec3(0.36, 0.72, 1.44), smoothstep(0.25, 0.75, rau)) * mix(1.0, 0.78, smoothstep(0.6, 1.0, w / groesse));
	col = mix(col, ball, 1.0 - smoothstep(groesse - 0.006, groesse + 0.004, w));
	// hohe Schleierwolken, von unten angestrahlt
	float h = max(d.y, 0.0);
	vec2 p2 = d.xz / (h + 0.13);
	mat2 dreh = mat2(vec2(0.83, 0.56), vec2(-0.56, 0.83));
	float n = fbm2(dreh * p2 * vec2(0.55, 2.3) + vec2(3.0, film_zeit * 0.008), 7);
	float n2 = fbm2(dreh * (p2 + normalize(s.xz) * 0.12) * vec2(0.55, 2.3) + vec2(3.0, film_zeit * 0.008), 5);
	float schleier = smoothstep(0.47, 0.74, n) * smoothstep(0.03, 0.16, h) * smoothstep(0.85, 0.35, h) * mix(0.25, 1.0, smoothstep(groesse * 0.9, groesse * 1.6, w));
	float hin = 0.5 + 0.5 * dot(normalize(d.xz), normalize(s.xz));
	vec3 glut = mix(vec3(0.92, 0.32, 0.40), vec3(0.42, 0.66, 1.25), smoothstep(0.55, 0.98, hin));
	col = mix(col, mix(vec3(0.17, 0.09, 0.32), glut, clamp(0.55 + (n - n2) * 5.0, 0.0, 1.0)), schleier * 0.72);

	// Wolkenmeer
	if (d.y < 0.03) {
		vec3 dunst = himmel(vec3(d.x, 0.012, d.z), max(w, groesse * 0.9)) * 0.92;
		float ein = d.y < -0.0005 ? max((OBEN + 14.0 - ort.y) / d.y, 0.0) : 1e6;
		float t = max(ein, 4.0);
		float ende = 9000.0;
		float frei = 1.0;
		vec3 licht = vec3(0.0);
		t *= 1.0 + 0.030 * h12(FRAGCOORD.xy);
		vec3 zur = normalize(vec3(s.x, max(s.y, 0.0) + 0.16, s.z));
		vec3 hell = mix(vec3(0.82, 0.36, 0.50), vec3(0.40, 0.62, 1.22), smoothstep(0.15, 0.95, hin));
		vec3 schatten = mix(vec3(0.150, 0.070, 0.205), vec3(0.060, 0.080, 0.300), smoothstep(0.2, 0.95, hin));
		for (int i = 0; i < 110; i++) {
			if (t > ende || frei < 0.02) {
				break;
			}
			vec3 p = ort + d * t;
			if (p.y < UNTEN) {
				break;
			}
			float schritt = max(2.2, t * 0.028);
			float a = dichte(p, t);
			if (a > 0.01) {
				float zu = dichte(p + zur * 9.0, t) + dichte(p + zur * 24.0, t) * 1.5 + dichte(p + zur * 60.0, t) * 2.2 + dichte(p + zur * 130.0, t) * 2.2;
				float durch = exp(-zu * 0.62);
				float tief = smoothstep(UNTEN, OBEN + 6.0, p.y);
				vec3 ton = mix(schatten * (0.35 + 0.95 * tief), hell, durch * (0.25 + 0.75 * tief));
				ton += vec3(0.30, 0.55, 1.2) * durch * pow(max(dot(d, s), 0.0), 12.0) * 0.8 * (1.0 - a * 0.5);
				ton = mix(ton, dunst, 1.0 - exp(-t / 2600.0));
				float deck = 1.0 - exp(-a * schritt * 0.115);
				licht += frei * deck * ton;
				frei *= 1.0 - deck;
			}
			t += a > 0.01 ? schritt * 0.75 : schritt * 1.15;
		}
		vec3 grund = d.y < 0.0 ? mix(schatten * 0.45, dunst, smoothstep(-0.10, 0.0, d.y)) : col;
		col = licht + frei * grund;
	}
	// Die Farben oben sind so gewaehlt, wie man sie sieht; hier werden sie dunkler und satter.
	ALBEDO = pow(max(col, vec3(0.0)), vec3(1.95)) * 0.92;
}
