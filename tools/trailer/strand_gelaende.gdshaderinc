// Trailer Nr. 7: Hoehe des Sands aus zwei Karten (strand_bauen.py): 160 m fein um die Buehne, 2560 m grob.

uniform sampler2D nah : filter_linear, repeat_disable;
uniform sampler2D fern : filter_linear, repeat_disable;

float sandhoehe(vec2 p) {
	float r = max(abs(p.x), abs(p.y));
	float a = textureLod(fern, p / 2560.0 + 0.5, 0.0).r;
	return r > 78.0 ? a : mix(textureLod(nah, p / 160.0 + 0.5, 0.0).r, a, smoothstep(66.0, 78.0, r));
}

// Netz von Sand und Meer: eine Platte -1..1, um die Buehne 5 cm eng, nach aussen immer weiter (bis 4,5 km). Beide haben dieselben Ecken.
const vec2 NETZ_MITTE = vec2(-0.6, 2.2);

vec2 netz_ort(vec2 u) {
	return NETZ_MITTE + 3.0 * sinh(u * 8.0);
}
