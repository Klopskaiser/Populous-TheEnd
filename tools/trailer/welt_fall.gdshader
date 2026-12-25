shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer: das Meer faellt ueber die Kante. Aus dieser Entfernung sind es feine Schleier, die zu Dunst werden.
// UV.x laeuft einmal herum, UV.y nach unten; COLOR.r = hier ist Wasser an der Kante.

#include "gemeinsam.gdshaderinc"

uniform vec3 wasser : source_color = vec3(0.7, 0.86, 1.0);
uniform float glut = 0.0;

void fragment() {
	float u = UV.x * 700.0;
	float v = UV.y;
	float faden = rau2(vec2(u, v * 5.0 - film_zeit * 0.35)) * 0.5 + rau2(vec2(u * 2.7, v * 9.0 - film_zeit * 0.6)) * 0.3
		+ rau2(vec2(UV.x * 130.0, v * 2.0 - film_zeit * 0.12)) * 0.4;
	float dunst = fbm2(vec2(UV.x * 90.0, v * 4.0 - film_zeit * 0.08), 4);
	float lang = 0.45 + 0.55 * rau2(vec2(UV.x * 60.0, 3.0));
	float a = mix(smoothstep(0.25, 0.9, faden), dunst * 0.8, smoothstep(0.15, 0.7, v)) * pow(clamp(1.0 - v / lang, 0.0, 1.0), 1.4);
	a = max(a, (1.0 - smoothstep(0.0, 0.10, v)) * 0.75);
	ALBEDO = wasser * mix(0.55, 0.95, faden) * (1.0 + glut);
	ALPHA = clamp(a * COLOR.r, 0.0, 1.0) * 0.85;
}
