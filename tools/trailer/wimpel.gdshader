shader_type spatial;
render_mode cull_disabled;

// Trailer, Einstellung 5: Wimpel am Luftschiff. UV.x = 0 am Mast, 1 an der Spitze.
#include "gemeinsam.gdshaderinc"

uniform vec3 farbe : source_color = vec3(0.70, 0.06, 0.04);
uniform vec3 rand : source_color = vec3(0.90, 0.76, 0.48);
uniform float eigen = 0.0;

void vertex() {
	float a = UV.x;
	float w = film_zeit * 11.0 + eigen - a * 7.5;
	VERTEX.x += a * (0.13 * sin(w) + 0.05 * sin(w * 1.7 + 1.0));
	VERTEX.y += a * (0.06 * sin(w * 0.6 + 2.0) - 0.10 * a);
	NORMAL = normalize(vec3(1.0, 0.0, 0.95 * cos(w) * a));
}

void fragment() {
	float r = abs(UV.y - 0.5) * 2.0;
	ALBEDO = mix(farbe, rand, step(0.74, r)) * (0.85 + 0.3 * rau2(UV * vec2(40.0, 9.0)));
	ROUGHNESS = 0.8;
	BACKLIGHT = farbe * 0.6;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
