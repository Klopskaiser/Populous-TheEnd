// Trailer Nr. 7: Wasserstand am Strand. Dieselbe Formel wie wasserstand() in strand.gd, nur zusammen aendern! t = Bildzeit (film_zeit - 20).
// Eine Folge von Wellen laeuft in 4,2 s Abstand auf den Strand zu, steigt vorn steil und hinten flach und laeuft am Saum als Zunge auf.

const float TAKT = 4.2;

float strand_ufer(float z) {
	return 0.10 * sin(z / 5.1 + 0.8) + 0.12 * sin(z / 11.0);
}

// x Lage in der Welle (0..1, der Kamm liegt bei 0,3), y Staerke dieser Welle, z Abstand draussen vor dem Saum, w ihre Nummer
vec4 strand_welle(float x, float z, float t) {
	float s = max(strand_ufer(z) - 0.8 - x, 0.0);
	float u = t / TAKT + 0.217 + s / (6.3 * (1.0 + 0.012 * s)) + 0.10 * sin(z * 0.21 + 0.7) + 0.05 * sin(z * 0.53 + 2.1);
	float n = floor(u);
	return vec4(u - n, 0.80 + 0.20 * sin(n * 2.4 + 1.2 + z * 0.05), s, n);
}

vec3 strand_takt(float x, float z, float t) {
	return strand_welle(x, z, t).xyz;
}

float strand_form(float p) {
	float a = p < 0.3 ? p / 0.3 : (1.0 - p) / 0.7;
	return a * a * (3.0 - 2.0 * a);
}

// Seegang im Sturm (dieselben Zahlen in strand.gd!): er waechst mit der Wasserhose und beruhigt sich nach dem Sturm. x Hoehe (m), y Kamm 0..1
float seegang(float t) {
	return smoothstep(10.6, 14.6, t) * (1.0 - 0.72 * smoothstep(17.4, 19.8, t));
}

float see_wo(float s) {
	return smoothstep(2.5, 11.0, s) * mix(0.42, 1.0, smoothstep(9.0, 28.0, s)) * (1.0 - smoothstep(60.0, 220.0, s));
}

vec2 sturmsee(float x, float z, float t) {
	float a = 0.5 + 0.5 * sin(0.62 * x + 0.28 * z - 2.58 * t + 0.9 * sin(0.13 * z - 0.05 * x));
	float b = 0.5 + 0.5 * sin(0.93 * x - 0.47 * z - 3.20 * t + 1.1 * sin(0.17 * z + 0.11 * x + 1.0));
	float c = 0.5 + 0.5 * sin(1.45 * x + 0.98 * z - 4.14 * t + 2.0);
	float ga = 0.62 + 0.38 * sin(0.21 * z - 0.12 * x + 0.35 * t);
	float gb = 0.62 + 0.38 * sin(0.27 * z + 0.15 * x - 0.41 * t + 2.0);
	float h = 0.27 * ga * a * a * a + 0.17 * gb * b * b * b + 0.07 * c * c;
	return vec2(h - 0.13, clamp(h / 0.34, 0.0, 1.0));
}

float wasserstand(float x, float z, float t) {
	vec3 w = strand_takt(x, z, t);
	float f = strand_form(w.x);
	f = mix(f, f * f, smoothstep(1.0, 4.0, w.z));
	float hoch = 0.088 * (1.0 + 0.55 * smoothstep(3.0, 7.0, w.z) * (1.0 - smoothstep(12.0, 30.0, w.z))) * (1.0 - 0.75 * smoothstep(25.0, 110.0, w.z));
	float weit = smoothstep(0.3, 5.0, w.z);
	float klein = 0.010 * sin(x * 1.9 + z * 1.1 + t * 2.3) + 0.008 * sin(x * 1.2 - z * 2.3 + t * 2.7 + 1.0) + 0.022 * sin(x * 0.42 + z * 0.17 + t * 1.35 + 2.0) * smoothstep(4.0, 20.0, w.z);
	float see = seegang(t);
	if (see > 0.0) {
		klein += see * see_wo(w.z) * sturmsee(x, z, t).x;
	}
	return hoch * (f * w.y - 0.26) + klein * weit;
}

// Wie nass der Sand in Hoehe y ist (x, 0..1) und der Schaumrest an der letzten Auflaufkante (y): die Kaemme der letzten Wellen, ausgerechnet
// statt abgetastet, damit der Rand beim Trocknen nicht flimmert.
vec2 strand_nass(float x, float z, float t, float y) {
	vec3 w = strand_takt(x, z, t);
	float n = floor(t / TAKT + 0.217 + 0.10 * sin(z * 0.21 + 0.7) + 0.05 * sin(z * 0.53 + 2.1));
	float jetzt = 0.088 * (strand_form(w.x) * w.y - 0.26);
	vec2 aus = vec2(smoothstep(-0.006, 0.004, jetzt - y), 0.0);
	for (int k = 0; k < 5; k++) {
		float her = (w.x - 0.3 + float(k)) * TAKT;
		if (her < 0.0) {
			continue;
		}
		float kamm = 0.088 * (0.80 + 0.20 * sin((n - float(k)) * 2.4 + 1.2 + z * 0.05) - 0.26);
		aus.x = max(aus.x, smoothstep(-0.010, 0.003, kamm - y) * (1.0 - 0.75 * smoothstep(1.5, 15.0, her)));
		float kante = (y - kamm + 0.003) / 0.0045;
		aus.y = max(aus.y, exp(-kante * kante) * exp(-her * 0.30));
	}
	aus.x = max(aus.x, 0.75 * smoothstep(0.045, 0.0, y));
	return aus;
}
