shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

// Trailer Nr. 7: Perle der Lamia. Perlmutthaut, darunter dreht sich ein kleiner Sturm; heller als 1, damit der Schein der Szene greift.

#include "gemeinsam.gdshaderinc"

uniform float eigen = 0.0;
uniform float kraft = 1.0;
uniform vec3 perle = vec3(0.16, 1.0, 0.62);
varying vec3 kugel;

void vertex() {
	kugel = normalize(VERTEX);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float schraeg = 1.0 - max(dot(n, v), 0.0);
	// Sturm im Innern: Spirale um eine schiefe Achse, etwas nach innen versetzt
	vec3 o = normalize(kugel + vec3(0.0, 0.35, 0.0));
	float w = atan(o.z, o.x) + 4.2 * o.y - film_zeit * 5.5 + eigen;
	float s = fbm3(vec3(cos(w), sin(w), o.y * 2.6) * 1.7 + eigen, 3) / 0.875;
	float arm = smoothstep(0.35, 0.85, 0.5 + 0.5 * cos(2.0 * w) + 0.7 * (s - 0.5));
	vec3 innen = mix(perle * vec3(0.30, 0.42, 0.55), perle * 1.9 + vec3(0.40, 0.55, 0.50), arm);
	vec3 perlmutt = 0.5 + 0.5 * cos(TAU * (schraeg * 1.2 + 0.25 * s + vec3(0.02, 0.33, 0.62)));
	vec3 farbe = mix(innen, perlmutt * vec3(0.75, 1.15, 1.10) + 0.25, smoothstep(0.30, 0.95, schraeg) * 0.75);
	farbe += vec3(1.6) * smoothstep(0.965, 0.995, dot(n, normalize(vec3(-0.35, 0.60, 0.72))));
	ALBEDO = farbe * 1.35 * kraft;
}
