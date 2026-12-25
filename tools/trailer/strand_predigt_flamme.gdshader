shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: kleine Flamme in der Feuerschale (strand_predigt.gd). Quadrat, das sich um y zur Kamera dreht; laeuft nach film_zeit.
#include "gemeinsam.gdshaderinc"

uniform float eigen = 0.0;
uniform float sturm = 0.0;        // neigt sie zum Meer hin (im Bild nach links)

void vertex() {
	vec3 m = MODEL_MATRIX[3].xyz;
	vec3 z = normalize(vec3(INV_VIEW_MATRIX[3].x - m.x, 0.0, INV_VIEW_MATRIX[3].z - m.z));
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), z));
	float g = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x * g, 0.0), vec4(0.0, g, 0.0, 0.0), vec4(z * g, 0.0), vec4(m, 1.0));
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = film_zeit;
	p.x += (fbm2(vec2(p.y * 2.2 - t * 2.4, eigen + t * 0.3), 3) - 0.45) * 0.75 * p.y;
	p.x += sturm * 0.55 * p.y * p.y;
	float n = fbm2(vec2(p.x * 3.2 + eigen * 5.0, p.y * 2.4 - t * 3.1), 4);
	float breit = 0.62 * pow(max(1.0 - p.y, 0.0), 0.75) * smoothstep(-0.02, 0.14, p.y);
	float f = 1.0 - abs(p.x) / max(breit, 0.001);
	f = f * 0.9 + (n - 0.5) * 1.5 * (0.35 + p.y) - p.y * 0.25;
	float da = smoothstep(0.02, 0.22, f);
	vec3 farbe = mix(vec3(1.5, 0.26, 0.02), vec3(2.4, 1.05, 0.16), smoothstep(0.10, 0.45, f));
	farbe = mix(farbe, vec3(2.9, 2.2, 0.95), smoothstep(0.45, 0.85, f));
	ALBEDO = farbe * da;
	ALPHA = da * 0.85;
}
