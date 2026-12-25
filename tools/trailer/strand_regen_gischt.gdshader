shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: weiche Ballen aus Gischt (strand_regen.gd): Fahnen ueber den hinausschiessenden Wirbeln, Dunst nach dem Zusammenbruch.
// INSTANCE_CUSTOM: x Deckung, y Eigenart, z Drehung, w Helligkeit.

#include "gemeinsam.gdshaderinc"

uniform sampler2D tiefe : hint_depth_texture, filter_nearest;
varying flat vec4 art;

void vertex() {
	art = INSTANCE_CUSTOM;
	float g = length(MODEL_MATRIX[1].xyz);
	vec3 m = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz + vec3(VERTEX.xy * g, 0.0);
	VERTEX = m;
	POSITION = PROJECTION_MATRIX * vec4(m, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 q = mat2(vec2(cos(art.z), sin(art.z)), vec2(-sin(art.z), cos(art.z))) * p;
	// ab y = 4: Spritzwasser, koerniger und schaerfer als Dunst
	float nass = step(4.0, art.y);
	float n = fbm2(q * mix(2.3, 3.4, nass) + art.y * 47.0, 4) / 0.94;
	float da = smoothstep(1.0, 0.25, r + 0.9 * (n - 0.45)) * smoothstep(1.0, 0.8, r);
	da = mix(da, smoothstep(0.12, 0.42, da), nass);
	float licht = clamp(0.55 + 0.9 * (n - 0.5) - 0.22 * p.y - 0.15 * p.x, 0.0, 1.0);
	// weich, wo der Ballen etwas beruehrt
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(tiefe, SCREEN_UV).r, 1.0);
	float frei = smoothstep(0.0, 1.0, VERTEX.z - w.z / w.w);
	float a = da * art.x * frei;
	ALBEDO = mix(vec3(0.50, 0.66, 0.70), vec3(0.97, 1.0, 1.0), licht) * art.w * a;
	ALPHA = a;
}
