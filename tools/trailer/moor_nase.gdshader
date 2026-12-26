shader_type spatial;

// Trailer Nr. 8: Nase der Fuchsmagierin. Feuchtes genarbtes Leder, zu den Raendern hin matter; der kurze Steg darunter ist matt. Die Ruhelage steht in
// der Punktfarbe (gymnastikschuh/einheiten/film_fuchs.py, nase_film: x quer, y tief, z hoch, je 0 .. 1 ueber 48 x 40 x 45 mm).

#include "gemeinsam.gdshaderinc"

varying vec3 ruhe;

void vertex() {
	ruhe = COLOR.rgb * vec3(0.048, 0.040, 0.045);
}

void fragment() {
	float steg = smoothstep(0.0180, 0.0142, ruhe.z) * smoothstep(0.0085, 0.0060, abs(ruhe.x - 0.024));
	float punkt = length(fwidth(ruhe));
	float fein = smoothstep(0.0009, 0.0003, punkt);
	// Narben: kleine runde Felder mit Rinnen dazwischen
	float n = rau3(ruhe * 1300.0) * 0.65 + rau3(ruhe * 2300.0 + 9.0) * 0.35;
	float hoehe = n * 0.00016 * fein * (1.0 - steg);
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	vec3 g = sign(det) * (dFdx(hoehe) * r1 + dFdy(hoehe) * r2);
	NORMAL = normalize(abs(det) * NORMAL - g);
	ALBEDO = vec3(0.0150, 0.0112, 0.0125) * (0.75 + 0.5 * n) * mix(1.0, 1.25, steg);
	ROUGHNESS = mix(0.47, 0.90, steg);
	SPECULAR = mix(0.36, 0.08, steg);
}
