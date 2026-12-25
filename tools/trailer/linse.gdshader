shader_type canvas_item;

// Trailer Nr. 6: das Auge des Spaehers. Hitze am Rand, danach versengter Russ mit glimmenden Kanten, am Schluss Schwarz.

#include "gemeinsam.gdshaderinc"

uniform float hitze = 0.0;
uniform float russ = 0.0;
uniform float glimmt = 0.0;
uniform float schwarz = 0.0;
uniform float blitz = 0.0;       // Flamme ueber dem ganzen Bild

void fragment() {
	vec2 p = (UV - 0.5) * vec2(1.7778, 1.0);
	float n = fbm2(p * 8.0 + 3.0, 5);
	// Der Stoss kam von links: dort frisst sich der Russ weiter ins Bild.
	float rand = length(p * vec2(0.86, 1.10) - vec2(0.16, -0.05)) + (n - 0.5) * 0.50;
	float grenze = mix(1.75, 0.93, russ);
	float da = smoothstep(grenze - 0.02, grenze + 0.34, rand);
	float kante = 0.45 * smoothstep(0.030, 0.0, abs(rand - grenze - 0.05)) * glimmt * smoothstep(0.35, 0.6, rau2(p * 26.0 + film_zeit * 0.7));
	float warm = hitze * smoothstep(0.25, 1.0, length(p + vec2(0.35, 0.0)) * 0.5 + 0.35 * n + 0.25);
	vec3 farbe = vec3(0.85, 0.22, 0.03) * warm * (1.0 - da) + vec3(0.85, 0.24, 0.03) * kante + vec3(0.012, 0.007, 0.006) * da;
	float a = max(max(da * 0.94, warm * 0.17), kante);
	COLOR = vec4(mix(farbe / max(a, 0.001) * a, vec3(0.0), schwarz) / max(max(a, schwarz), 0.001), max(a, schwarz));
	if (blitz > 0.0) {
		float z = fbm2(vec2(p.x * 1.5 - film_zeit * 9.0, p.y * 3.2 + film_zeit * 1.5) + 0.7 * fbm2(p * 3.0 - film_zeit * 4.0, 2), 3);
		float deckt = smoothstep(0.0, 0.55, blitz * 2.4 - 0.75 * (p.x + 0.89) / 1.78 - 0.9 * (1.0 - z));
		vec3 feuer = mix(vec3(0.62, 0.17, 0.02), mix(vec3(1.0, 0.52, 0.10), vec3(1.0, 0.86, 0.46), smoothstep(0.50, 0.74, z)), smoothstep(0.24, 0.52, z));
		float ganz = deckt + COLOR.a * (1.0 - deckt);
		COLOR.rgb = (feuer * deckt + COLOR.rgb * COLOR.a * (1.0 - deckt)) / max(ganz, 0.001);
		COLOR.a = ganz;
	}
	COLOR.rgb = min(COLOR.rgb, vec3(1.0));
}
