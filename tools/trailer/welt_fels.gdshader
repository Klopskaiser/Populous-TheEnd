shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// Trailer: Fels unter der Scheibe: Schichten, Rippen, nach unten im blauen Dunst.

#include "gemeinsam.gdshaderinc"

uniform vec3 fels : source_color = vec3(0.34, 0.28, 0.24);
uniform vec3 luft : source_color = vec3(0.35, 0.6, 1.0);
uniform vec3 licht = vec3(0.8, 0.6, 0.05);
varying vec3 ort;
varying vec3 n;

void vertex() {
	ort = VERTEX;
	n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float w = atan(ort.z, ort.x);
	vec3 p = ort * 3.0;
	float rippe = fbm3(vec3(p.x * 2.6, p.y * 0.5, p.z * 2.6), 5);
	float lage = rau2(vec2(ort.y * 16.0 + fbm3(p, 3) * 3.0, 3.0));
	float e = 0.05;
	float rx = fbm3(vec3((p.x + e) * 2.6, p.y * 0.5, p.z * 2.6), 5) - rippe;
	float rz = fbm3(vec3(p.x * 2.6, p.y * 0.5, (p.z + e) * 2.6), 5) - rippe;
	vec3 nn = normalize(n - vec3(rx, 0.0, rz) * 9.0);
	float tief = clamp(-ort.y / 4.6, 0.0, 1.0);
	vec3 col = fels * (0.45 + 0.65 * lage) * (0.5 + 1.0 * rippe);
	float hell = max(dot(nn, normalize(licht * vec3(1.0, 0.25, 1.0))), 0.0);
	vec3 bild = col * (hell * 1.5 + vec3(0.12, 0.17, 0.30));
	ALBEDO = mix(bild, luft * 0.10, smoothstep(0.05, 1.0, tief) * 0.8);
}
