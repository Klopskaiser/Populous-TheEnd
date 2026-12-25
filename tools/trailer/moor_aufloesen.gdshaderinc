// Trailer Nr. 8: wann welche Stelle eines Braves in Licht zerfaellt (0 = zuerst, 1 = zuletzt). p = Ort in der Figur (m), sie steht dabei still.
// Von den Fuessen herauf, die Raender ausgefranst. Figur, Funken und Faeden nehmen dieselbe Schwelle.
#include "gemeinsam.gdshaderinc"

float moor_schwelle(vec3 p) {
	float grob = fbm3(p * 5.5 + 3.1, 3) / 0.875;
	float aussen = smoothstep(0.10, 0.50, abs(p.x));      // Haende und Arme eher als der Rumpf
	return clamp(0.70 * p.y / 1.78 + 0.58 * (grob - 0.5) - 0.12 * aussen + 0.17, 0.02, 0.97);
}

// fort 0..1 -> Schwelle; vorher und nachher ist nichts angebrochen
float moor_stand(float fort) {
	return mix(-0.04, 1.04, fort);
}
