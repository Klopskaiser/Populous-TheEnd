shader_type spatial;
render_mode cull_disabled;

// Trailer Nr. 6: Fahne am Dampfpanzer (panzer_nah.py). UV.x = 0 am Mast, 1 an der Spitze.
#include "gemeinsam.gdshaderinc"

uniform vec3 farbe : source_color = vec3(0.78, 0.50, 0.05);
uniform float eigen = 0.0;
uniform float zug = 1.0;          // Fahrtwind, 0 = haengt fast

void vertex() {
	float a = UV.x;
	float w = film_zeit * mix(5.0, 15.0, zug) + eigen - a * 6.5;
	VERTEX.x += a * (0.085 * sin(w) + 0.035 * sin(w * 1.7 + 1.0)) + 0.10 * a * a;
	VERTEX.y += a * (0.030 * sin(w * 0.6 + 2.0) - mix(0.30, 0.07, zug) * a);
	NORMAL = normalize(vec3(1.0, 0.0, 0.9 * cos(w) * a));
}

void fragment() {
	float saum = step(0.80, abs(UV.y - 0.5) * 2.0);
	float fleck = fbm2(UV * vec2(9.0, 4.0) + eigen, 3);
	ALBEDO = farbe * mix(1.0, 0.45, saum) * (0.62 + 0.62 * fleck) * mix(1.0, 0.55, smoothstep(0.6, 1.0, UV.x) * fleck * 1.6);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	BACKLIGHT = farbe * vec3(0.35, 0.22, 0.10);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
