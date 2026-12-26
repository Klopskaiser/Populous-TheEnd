// Trailer Nr. 8: das Licht, das die Fuchsmagierin durchstroemt. moor_licht.gd legt in CUSTOM0 den Weg laengs des Koerpers ab (x = von der Brust aus,
// y = bis zu den Augen, Meter), in CUSTOM1 den Ort in der Ruhehaltung.
#include "gemeinsam.gdshaderinc"

uniform vec3 durch = vec3(7.9, 9.7, 11.4);
uniform vec2 sammeln = vec2(11.30, 12.00);       // zieht sich hinter die Augen zurueck
const float TEMPO = 0.95;                         // m/s
const float ABSTAND = 0.62;                       // m von Welle zu Welle
varying vec2 weg;
varying vec3 still;

// Duennes, verzweigtes Geaeder fuer das Fell (0 .. 1), etwa halb so gross wie das der Robe; fuss = weicher Hof darum
float feine_ader(vec3 p, out float fuss) {
	vec3 q = p * vec3(34.0, 17.0, 32.0) + 1.3 * vec3(rau3(p * 21.0 + 3.0), rau3(p * 21.0 + 23.0), rau3(p * 21.0 + 43.0));
	float n = fbm3(q - vec3(0.0, film_zeit * 0.8, film_zeit * 0.4), 2) / 0.75;
	n = 1.0 - abs(2.0 * n - 1.0);
	fuss = pow(n, 7.0);
	return pow(n, 22.0);
}

// x = Licht an dieser Stelle, y = Kamm der Welle (heller, blasser)
vec2 durchstroemt(float t) {
	float lauf = (t - durch.x) * TEMPO;
	float seit = lauf - weg.x;
	float da = smoothstep(0.0, 0.16, seit);
	float welle = abs(fract(seit / ABSTAND - 0.12 + 0.5) - 0.5) * 2.0;        // 0 am Kamm
	welle = exp(-welle * welle * 9.0);
	// feine Adern laengs des Koerpers, sie ziehen mit dem Licht
	vec3 q = still * vec3(15.0, 5.5, 14.0) + still.yzx * vec3(2.5, 3.0, 5.0);
	q += 1.1 * vec3(rau3(still * 9.0 + 5.0), rau3(still * 9.0 + 25.0), rau3(still * 9.0 + 45.0));
	float n = fbm3(q - vec3(0.0, film_zeit * 0.35, film_zeit * 0.2), 3) / 0.875;
	float ader = pow(1.0 - abs(2.0 * n - 1.0), 7.0);
	float a = da * (0.10 + 0.55 * welle) * (0.42 + 0.95 * ader);
	a *= mix(0.65, 1.0, smoothstep(durch.x, durch.y, t));
	// zum Schluss laeuft alles zum Kopf und verschwindet hinter den Lidern
	float k = clamp((t - sammeln.x) / (sammeln.y - sammeln.x), 0.0, 1.0);
	float rand = 1.7 * pow(1.0 - k, 2.2);
	a = mix(a, max(a, 0.30 * ader + 0.10) , smoothstep(0.0, 0.3, k) * smoothstep(rand - 0.5, rand, weg.y));
	a *= smoothstep(rand + 0.02, rand * 0.6, weg.y) * step(t, sammeln.y);
	a *= mix(1.0, 0.62, smoothstep(durch.y, durch.z, t));      // die Kamera ist dann dicht vor ihr
	return vec2(a, welle * da);
}
