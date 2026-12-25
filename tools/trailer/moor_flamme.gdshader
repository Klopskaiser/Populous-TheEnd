shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 8: ruhige violette Flamme der Feuerschalen (moor_kreis.gd). Quadrat, das sich um y zur Kamera dreht; laeuft nach film_zeit.

#include "gemeinsam.gdshaderinc"

uniform float eigen = 0.0;

void vertex() {
	vec3 m = MODEL_MATRIX[3].xyz;
	vec3 z = normalize(vec3(INV_VIEW_MATRIX[3].x - m.x, 0.0, INV_VIEW_MATRIX[3].z - m.z));
	vec3 x = normalize(cross(vec3(0.0, 1.0, 0.0), z));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(z, 0.0), vec4(m, 1.0));
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float t = film_zeit;
	// Schein ringsum
	float hof = pow(max(1.0 - length(vec2(p.x, (p.y - 0.30) * 1.5)), 0.0), 2.4);
	float y0 = clamp(p.y, 0.0, 1.0);
	p.x += (fbm2(vec2(y0 * 1.7 - t * 1.0, eigen + t * 0.12), 3) - 0.45) * 0.85 * y0;
	p.x += (rau2(vec2(y0 * 5.5 - t * 2.1, eigen + 7.0)) - 0.5) * 0.22 * y0;
	// Zungen: das Rauschen steigt auf und reisst die Spitze auf
	float n = fbm2(vec2(p.x * 3.6 + eigen * 5.0, y0 * 1.9 - t * 1.35), 4) / 0.94;
	float hoch = 0.86 + 0.14 * (rau2(vec2(t * 1.1, eigen)) - 0.5);
	float y = y0 / hoch + (n - 0.5) * 0.75 * smoothstep(0.10, 0.75, y0);
	float breit = 0.45 * pow(clamp(y0 * 3.2 + 0.22, 0.0, 1.0), 0.7) * pow(clamp(1.0 - y, 0.0, 1.0), 0.62);
	float f = clamp(1.0 - abs(p.x) / max(breit, 0.004), 0.0, 1.0) * step(y, 1.0);
	float da = smoothstep(0.0, 0.42, f) * smoothstep(1.0, 0.78, y);
	vec3 farbe = mix(vec3(0.26, 0.06, 0.85), vec3(0.56, 0.20, 1.20), smoothstep(0.08, 0.50, f));
	farbe = mix(farbe, vec3(1.10, 0.80, 1.50), smoothstep(0.42, 0.95, f + (n - 0.5) * 0.5) * smoothstep(0.72, 0.18, y));
	// unten ist die Flamme durchsichtig und blaeulich
	da *= mix(0.40, 1.0, smoothstep(0.0, 0.20, y0));
	ALBEDO = farbe * da + vec3(0.40, 0.14, 0.85) * hof * 0.40;
	ALPHA = da * 0.72;
}
