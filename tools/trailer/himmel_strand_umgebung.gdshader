shader_type sky;

// Trailer Nr. 7: der Himmel aus himmel_strand.gdshader als Umgebung, damit sich nasse Haut und Metall darin spiegeln.

#include "gemeinsam.gdshaderinc"
#include "strand_himmel.gdshaderinc"

void sky() {
	vec3 d = EYEDIR;
	float w = sonnenabstand(d);
	vec4 c = himmel_wolken(d);
	vec3 col = mix(himmel_grund(d, w), c.rgb, c.a);
	// unten heller Sand und Lagune
	vec3 unten = mix(vec3(0.20, 0.66, 0.70), vec3(0.78, 0.70, 0.56), smoothstep(-0.25, 0.25, d.x));
	COLOR = zu_licht(mix(unten, gewitter_farbe(d, col, 3), smoothstep(-0.02, 0.02, d.y))) * (d.y < 0.0 ? 1.0 - 0.6 * dunkel : 1.0);
}
