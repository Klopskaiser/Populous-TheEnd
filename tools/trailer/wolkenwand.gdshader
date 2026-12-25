shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;

// Trailer: Flug durch die Wolkendecke. Ein Quad vor der Kamera; Schwaden stroemen aus der Bildmitte nach aussen.
// dichte 0 = nichts, 1 = alles weiss. Beide Einstellungen benutzen dieselbe Wand, dahinter wechselt die Szene.

#include "gemeinsam.gdshaderinc"

uniform float dichte = 0.0;
uniform float weg = 0.0;
uniform vec3 hell = vec3(0.86, 0.92, 1.0);
uniform vec3 dunkel = vec3(0.40, 0.52, 0.74);

float schwaden(vec2 p, float lage) {
	float z = fract(weg * 0.5 + lage);
	float s = 0.0;
	vec2 q = p / mix(0.22, 1.5, z * z) + lage * 31.0 + floor(weg * 0.5 + lage) * 7.0;
	return fbm2(q * 1.6, 6) * sin(3.14159 * z);
}

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.78, 1.0);
	float s = schwaden(p, 0.0) + schwaden(p, 0.33) + schwaden(p, 0.66);
	float a = smoothstep(1.02 - dichte * 1.25, 1.30 - dichte * 1.05, s);
	ALBEDO = mix(dunkel, hell, smoothstep(0.35, 1.05, s));
	ALBEDO = mix(ALBEDO, mix(dunkel, hell, 0.75), smoothstep(0.75, 1.0, dichte) * 0.15);
	ALPHA = clamp(max(a, smoothstep(0.80, 1.0, dichte)), 0.0, 1.0) * smoothstep(0.0, 0.12, dichte);
}
