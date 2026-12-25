shader_type canvas_item;
render_mode unshaded;

// Trailer Nr. 8, Schluss: das leuchtende Blau der Iris. Zuerst fuellt sich die Pupille bis zum Rand der Iris mit Licht, dann waechst es ueber das
// ganze Bild, der Rand in weichen Strahlen wie die Fasern der Iris, dahinter wolkig; bei zu = 1 ist alles gleichmaessig `farbe`.

#include "gemeinsam.gdshaderinc"

uniform float zu = 0.0;                    // 0..1
uniform vec2 mitte = vec2(0.5);            // Pupille im Bild (UV)
uniform float iris = 0.1;                  // Halbmesser der Iris im Bild (Bildhoehen)
uniform vec3 farbe = vec3(0.12, 0.59, 1.0);

void fragment() {
	vec2 p = (UV - mitte) * vec2(1.7778, 1.0);
	float r = length(p);
	vec2 d = p / max(r, 0.0001);
	float t = film_zeit - 20.0;
	float aussen = smoothstep(0.5, 2.2, r / iris);         // Strahlen erst ausserhalb der Iris, in der Mitte liefen sie in einem Punkt zusammen
	float strahl = 0.72 * fbm2(d * 2.2 + vec2(1.3 - t * 1.1, r * 1.2), 4) + 0.28 * fbm2(d * 5.5 + vec2(r * 1.6 - t * 1.6, 4.0), 3);
	strahl = mix(0.0, (strahl - 0.45) * 2.4, aussen);
	float wolke = (fbm2(p * 2.1 - d * t * 1.1 + 9.0, 5) - 0.47) * 2.2;
	float weit = r * (1.0 - 0.34 * strahl) - 0.10 * wolke * aussen;
	float raus = clamp((zu - 0.34) / 0.56, 0.0, 1.0);
	float front = iris * 1.05 * smoothstep(0.0, 0.42, zu) + 2.5 * raus * raus * (0.4 + 0.6 * raus);
	float a = 1.0 - smoothstep(front * 0.35, front + 0.02, weit);
	a *= smoothstep(0.0, 0.25, zu);
	// Schein vor der Front
	float hof = (0.20 + 0.42 * raus) * smoothstep(0.05, 0.5, zu) * exp(-max(weit - front, 0.0) / (iris * 0.9 + 0.45 * raus));
	a = 1.0 - (1.0 - a) * (1.0 - hof);
	// innen hell, nach aussen wolkig; zuletzt ueberall dieselbe Farbe
	float kern = exp(-r * r / (iris * iris * 0.5 + 0.30 * raus * raus));
	vec3 col = mix(farbe * vec3(0.55, 0.78, 0.96), farbe, clamp(0.55 + 0.7 * wolke + 0.5 * strahl, 0.0, 1.0));
	col = mix(col, vec3(0.50, 0.86, 1.0), clamp(0.75 * kern + 0.22 * strahl, 0.0, 0.85));
	col = mix(col, farbe, smoothstep(0.62, 0.97, zu));
	COLOR = vec4(clamp(col, 0.0, 1.0), mix(clamp(a, 0.0, 1.0), 1.0, smoothstep(0.84, 1.0, zu)));
}
