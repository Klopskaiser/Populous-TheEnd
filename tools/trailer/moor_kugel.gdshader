shader_type spatial;
render_mode unshaded, shadows_disabled;

// Trailer Nr. 8: die schwebende Kugel ueber dem Altar. kraft 0..1: sie nimmt gerade das Licht eines Braves auf (moor_licht.gd).

#include "gemeinsam.gdshaderinc"
uniform float kraft = 0.0;
varying vec3 ort;

void vertex() {
	ort = VERTEX;
	VERTEX *= 1.0 + 0.10 * kraft;
}

void fragment() {
	float rand = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	vec3 p = ort * 6.0;
	float n = fbm3(p + vec3(0.0, film_zeit * 0.35, 0.0) + 1.4 * fbm3(p * 1.3 - vec3(film_zeit * 0.22), 3), 4);
	vec3 c = mix(vec3(0.36, 0.08, 0.95) * 0.9, vec3(0.95, 0.72, 1.0) * 1.5, smoothstep(0.40 - 0.10 * kraft, 0.70 - 0.08 * kraft, n));
	ALBEDO = (c + vec3(0.5, 0.25, 1.0) * rand * 1.1) * (1.0 + 0.20 * kraft);
}
