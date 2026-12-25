shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: Widerschein von Feuer auf dem Wasser: ein Streifen, der auf der Oberflaeche vom Feuer zur Kamera laeuft und auf den Wellen
// zerbricht. x-Achse der Instanz quer, z-Achse zur Kamera hin. INSTANCE_CUSTOM: x Staerke, y Eigenart.

#include "gemeinsam.gdshaderinc"

varying flat vec2 art;
varying vec3 ort;

void vertex() {
	art = INSTANCE_CUSTOM.xy;
	ort = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 v = VIEW_MATRIX * vec4(ort, 1.0);
	v.xyz *= 0.985;                       // knapp vor den Wellen, damit es nicht mit ihnen flimmert
	POSITION = PROJECTION_MATRIX * v;
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, clamp(UV.y, 0.0, 1.0));     // sonst wird pow() am Rand mit MSAA ungueltig
	//      // UV.y 0 am Feuer, 1 bei der Kamera
	float t = film_zeit;
	vec2 blick = normalize((INV_VIEW_MATRIX[3].xyz - ort).xz + vec2(0.0001));
	float laengs = dot(ort.xz, blick);
	float quer = dot(ort.xz, vec2(-blick.y, blick.x));
	float zitter = (rau2(vec2(laengs * 2.6 - t * 1.1, t * 0.9 + art.y)) - 0.5) * 0.9;
	float n = rau2(vec2(laengs * 8.5 + t * 1.3, quer * 2.0 + zitter + art.y)) * 0.6 + rau2(vec2(laengs * 19.0 - t * 2.1, quer * 4.0 - art.y)) * 0.4;
	float breit = 1.0 - smoothstep(0.15, 1.0, abs(p.x + zitter * 0.35) * mix(1.0, 1.35, p.y));
	float lang = smoothstep(0.0, 0.10, p.y) * pow(1.0 - p.y, 1.5);
	float a = smoothstep(0.62 - 0.36 * breit * lang, 0.82 - 0.30 * breit * lang, n) * smoothstep(0.0, 0.25, breit * lang) * art.x;
	a = clamp(a * 0.85 + 0.12 * breit * lang * art.x, 0.0, 1.0);
	ALBEDO = mix(vec3(1.05, 0.24, 0.02), vec3(1.7, 0.62, 0.07), breit * lang) * a;
	ALPHA = a * 0.60;
}
