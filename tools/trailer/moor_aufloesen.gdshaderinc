// Trailer Nr. 8: wann welche Stelle eines Braves in Licht zerfaellt (0 = zuerst, 1 = zuletzt). p = Ort in der Figur (m).
// Von den Fuessen herauf als feiner Staub: eine weiche Front, darin vergehen Koerner von wenigen Millimetern eines nach dem anderen.
#include "gemeinsam.gdshaderinc"

float moor_schwelle(vec3 p) {
	float oben = smoothstep(1.10, 1.45, p.y);             // Schultern und Kopf gehen zugleich, damit kein Kopf uebrig bleibt
	float wolke = fbm3(p * mix(4.5, 8.0, oben) + 3.1, 3) / 0.875;
	float aussen = smoothstep(0.10, 0.50, abs(p.x));      // Haende und Arme eher als der Rumpf
	return clamp(0.56 * min(p.y, 1.22) / 1.22 + mix(0.34, 0.50, oben) * (wolke - 0.5) - 0.08 * aussen + 0.17, 0.02, 0.80);
}

// 0..0.2, zur Schwelle dazu
float moor_korn(vec3 p) {
	return 0.09 * rau3(p * 170.0) + 0.11 * rau3(p * 380.0 + 7.0);
}

// fort 0..1 -> Schwelle; vorher und nachher ist nichts angebrochen
float moor_stand(float fort) {
	return mix(-0.04, 1.04, fort);
}
