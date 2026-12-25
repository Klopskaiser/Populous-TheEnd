shader_type canvas_item;
render_mode unshaded;

// Trailer Nr. 7, Schluss: Bildebene aus weissem Dunst. Sie waechst wolkig von links nach rechts zu und deckt am Ende alles gleichmaessig.

#include "gemeinsam.gdshaderinc"

uniform float zu = 0.0;           // 0..1, bei 1 ist das Bild ganz weiss
uniform vec3 farbe = vec3(0.941);

void fragment() {
	vec2 p = UV * vec2(1.78, 1.0);
	float n = fbm2(p * 1.7 + vec2(-0.35, 0.05) * film_zeit, 4) / 0.94;
	float spaet = clamp(0.55 * UV.x + 0.75 * (n - 0.22), 0.0, 1.0);
	float a = clamp((zu * 2.5 - spaet) / 1.5, 0.0, 1.0);
	COLOR = vec4(farbe, a * a * (3.0 - 2.0 * a));
}
