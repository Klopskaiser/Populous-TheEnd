// Trailer Nr. 8: Masse der Augen der Fuchsmagierin fuer Fell und Augapfel, wie gymnastikschuh/einheiten/film_fuchs.py (MANDEL, _naht, OBEN_ZU). Raum
// der Figur in Blender (sie sieht nach -y, links +x), ihr linkes Auge; das rechte ist gespiegelt. Laengen in Kopfmass (m / 1.12).
const vec3 AUGE_MITTE = vec3(0.029038, -0.130360, 1.607914);
const vec3 AUGE_QUER = vec3(0.807576, 0.562370, 0.177657);
const vec3 AUGE_HOCH = vec3(-0.187426, -0.040893, 0.981427);
const vec3 AUGE_VORN = vec3(0.559190, -0.825874, 0.072378);
const float KOPF_MASS = 1.12;
const float AUGE_R = 0.017825;
const vec3 MANDEL = vec3(0.0160, 0.0090, 0.0062);      // halbe Breite, Hoehe oben, unten

// Abstand zur Oeffnung der festen Lider (innen negativ); q.x zum aeusseren Augenwinkel, q.y nach oben
float mandel(vec2 q) {
	float x = q.x / MANDEL.x;
	float e = mix(MANDEL.z, MANDEL.y, smoothstep(-0.0030, 0.0030, q.y));
	float k = 2.0 * e * x / MANDEL.x;
	return (abs(q.y) - e * (1.0 - x * x)) / sqrt(1.0 + k * k);
}

// Oberlid im Schlussblick: gewoelbte Kante durch beide Augenwinkel, die hoechste Stelle liegt etwas aussen. hoehe = Anteil der Oeffnung nach oben;
// Winkel (Grad) um die Querachse auf der Kugel mit Halbmesser r
float lidbogen(float quer, float hoehe, float r) {
	float x = clamp(quer / MANDEL.x, -1.0, 1.0);
	float y = hoehe * MANDEL.y * (1.0 - x * x) * (1.0 + 0.20 * x);
	return degrees(asin(clamp(y / sqrt(max(1e-9, r * r - quer * quer)), -1.0, 1.0)));
}

// Hoehe der Lidnaht
float naht(float quer) {
	float x = quer / MANDEL.x;
	return -0.0033948 * max(0.0, 1.0 - x * x);
}
