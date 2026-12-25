shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: Fontaene, wo ein Truemmerteil ins Wasser schlaegt (strand_truemmer.gd). Tafel, die sich nur um die Hochachse zur Kamera
// dreht; Instanz: Ort auf dem Wasser, Breite und Hoehe. INSTANCE_CUSTOM: x Alter 0..1, y eigener Anfang, z Helligkeit.

#include "gemeinsam.gdshaderinc"

varying flat vec4 art;
varying vec2 p;

void vertex() {
	art = INSTANCE_CUSTOM;
	p = vec2(VERTEX.x * 2.0, VERTEX.y + 0.5);
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 zu = CAMERA_POSITION_WORLD - o;
	vec3 quer = normalize(vec3(zu.z, 0.0, -zu.x));
	vec3 welt = o + quer * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, (p.y - 0.03) * length(MODEL_MATRIX[1].xyz), 0.0) + normalize(zu) * 0.6;
	VERTEX = (VIEW_MATRIX * vec4(welt, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

void fragment() {
	float u = art.x;
	float e = art.y * 57.0;
	// schiesst hoch und faellt auf Wurfbahnen zurueck; aussen niedriger, in Fingern
	float auf = 1.0 - pow(abs(1.0 - u / 0.34), 2.0) * (u < 0.34 ? 1.0 : 0.30);
	// unten schmal, oben offen; am Rad (w = 1) gleich ueber die ganze Kante
	float weit = mix(mix(0.38, 0.80, art.w), 0.95, sqrt(u)) * mix(0.62, 1.05, smoothstep(0.0, 0.45, p.y));
	float x = p.x / weit;
	float finger = rau2(vec2(x * 1.7 + e, 1.0)) * 0.7 + rau2(vec2(x * 4.3 + e, 5.0)) * 0.3;
	float dach = max(auf, 0.0) * mix((0.42 + 0.75 * finger) * pow(max(1.0 - x * x, 0.0), 0.9), max(1.9 * finger - 0.30, 0.05) * pow(max(1.0 - x * x, 0.0), 0.3), art.w);
	vec2 q = vec2(p.x * 3.4 + e, p.y * 4.2 - auf * 2.6);
	float n = fbm2(q, 5);
	float fein = fbm2(q * vec2(3.1, 2.3) + 9.0, 3) / 0.875;
	float da = smoothstep(1.0, 0.45, p.y / max(dach, 0.001) + 1.1 * (n - 0.45) + 0.35 * (fein - 0.5)) * smoothstep(1.0, 0.55, abs(x) + 0.5 * (n - 0.45));
	// reisst im Fallen auf
	da *= smoothstep(u * 1.15 - 0.45, u * 1.15 - 0.10, n + 0.25 * (1.0 - p.y)) * (1.0 - smoothstep(0.70, 1.0, u));
	float licht = clamp(0.40 + 1.9 * (n - 0.42) + 0.7 * (fein - 0.5) + 0.30 * p.y - 0.22 * x, 0.0, 1.0);
	vec3 farbe = mix(vec3(0.27, 0.47, 0.55), vec3(0.98, 1.0, 1.0), licht) * art.z;
	float a = da * 0.95 * smoothstep(0.0, 0.07, p.y - 0.05 * x * x - 0.05 * fein * abs(x));
	ALBEDO = farbe * a;
	ALPHA = a;
}
