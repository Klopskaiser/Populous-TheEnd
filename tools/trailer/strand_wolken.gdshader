shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Trailer Nr. 7: malt einmal das Panorama der Schoenwetterwolken (u um die Hochachse, v 60..0 Grad), je Bildpunkt durch das 3D-Rauschen aus
// wolken3d_malen.py. Die Wolken liegen auf HAUFEN: grosse Kumulus rings um den Horizont, unten flach.

uniform sampler3D rauschen : filter_linear_mipmap, repeat_enable;
uniform vec3 licht = vec3(-0.62, 0.55, -0.30);

const float TAU_ = 6.2831853;
// Richtung (Umlauf 0..1, 0.5 = -z), Entfernung, Halbmesser, Hoehe (m)
const vec4 HAUFEN[13] = {
	vec4(0.340, 5200.0, 900.0, 900.0), vec4(0.455, 6400.0, 760.0, 720.0), vec4(0.405, 9500.0, 1200.0, 700.0), vec4(0.520, 8800.0, 1300.0, 1050.0),
	vec4(0.575, 5600.0, 700.0, 640.0), vec4(0.625, 7600.0, 1250.0, 1500.0), vec4(0.690, 6000.0, 800.0, 760.0), vec4(0.745, 8200.0, 1300.0, 1150.0),
	vec4(0.270, 7600.0, 1300.0, 1200.0), vec4(0.160, 6500.0, 1100.0, 900.0), vec4(0.050, 7800.0, 1400.0, 1300.0), vec4(0.880, 7000.0, 1200.0, 1000.0), vec4(0.485, 3900.0, 330.0, 200.0) };
const float FUSS = 620.0;

float dichte(vec3 p, float lod) {
	float d = -1.0;
	for (int i = 0; i < 13; i++) {
		vec4 h = HAUFEN[i];
		float w = (h.x - 0.5) * TAU_;
		vec3 q = (p - vec3(sin(w) * h.y, FUSS, -cos(w) * h.y)) / vec3(h.z, h.w, h.z) * 0.80;
		if (q.y > -0.1 && dot(q, q) < 3.0) {
			d = max(d, (1.0 - length(q * vec3(1.0, 1.0 + 0.35 * step(q.y, 0.35), 1.0))) * smoothstep(-0.03, 0.05, q.y));
		}
	}
	if (d < -0.45) {
		return 0.0;
	}
	float gross = textureLod(rauschen, p / 2300.0, lod).r;
	float mittel = textureLod(rauschen, p.zxy / 1050.0, lod).g;
	float fein = textureLod(rauschen, p.yzx / 420.0, lod).g;
	d += (gross - 0.60) * 0.80 + (mittel - 0.55) * 0.26 + (fein - 0.55) * 0.09;
	return clamp(d * 5.0, 0.0, 1.0) * smoothstep(FUSS - 30.0, FUSS + 60.0, p.y);
}

void fragment() {
	float u = (UV.x - 0.5) * TAU_;
	float v = (1.0 - UV.y) * 1.047;
	vec3 d = vec3(sin(u) * cos(v), sin(v), -cos(u) * cos(v));
	vec3 s = normalize(licht);
	float frei = 1.0;
	vec3 col = vec3(0.0);
	float t = max(FUSS / max(d.y, 0.04), 2600.0);
	for (int i = 0; i < 190; i++) {
		vec3 p = d * t;
		if (p.y > 3300.0 || t > 14500.0 || frei < 0.02) {
			break;
		}
		float a = dichte(p, 0.0);
		if (a > 0.01) {
			float zu = dichte(p + s * 60.0, 0.5) * 0.7 + dichte(p + s * 170.0, 1.0) * 1.2 + dichte(p + s * 380.0, 1.0) * 1.8 + dichte(p + s * 760.0, 1.5) * 1.8;
			float hell = exp(-zu * 0.85);
			float hoch = smoothstep(FUSS, FUSS + 800.0, p.y);
			vec3 ton = mix(mix(vec3(0.56, 0.70, 0.88), vec3(0.74, 0.86, 0.97), hoch), vec3(1.02, 1.0, 0.97), clamp(hell * 1.25, 0.0, 1.0));
			ton = mix(ton, vec3(0.74, 0.89, 0.97), 1.0 - exp(-t / 16000.0));
			float deck = 1.0 - exp(-a * 0.55);
			col += frei * deck * ton;
			frei *= 1.0 - deck;
		}
		t += 62.0;
	}
	float a = 1.0 - frei;
	// duenne Federwolken ganz oben
	vec2 q = d.xz / (d.y + 0.16);
	float n = textureLod(rauschen, vec3(q * vec2(0.16, 0.52) * mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)), 0.3), 0.0).r * 0.6 + textureLod(rauschen, vec3(q * vec2(0.5, 1.6), 0.6), 0.0).g * 0.4;
	float feder = smoothstep(0.56, 0.86, n) * smoothstep(0.16, 0.45, d.y) * 0.45;
	vec3 ganz = col + vec3(0.95, 0.98, 1.0) * feder * (1.0 - a);
	float deckung = a + feder * (1.0 - a);
	COLOR = vec4(ganz / max(deckung, 0.001), deckung);
}
