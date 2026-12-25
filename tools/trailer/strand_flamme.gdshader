shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: Feuerballen der Feuerkrieger und der brennenden Strohpuppen (strand_feuer.gd). Wie feuer.gdshader, aber kraeftiger fuer
// den hellen Strand. Die x-Achse der Instanz ist die Zugrichtung. INSTANCE_CUSTOM: x Alter 0..1, y Eigenart, z Streckung, w Drehung.
// COLOR: r Hitze, g Deckung.

#include "gemeinsam.gdshaderinc"

uniform float hell = 1.0;
uniform float riss = 0.0;        // Sturm: die Zungen zerreissen
uniform sampler2D tiefe : hint_depth_texture, filter_nearest;
varying flat vec4 art;
varying flat vec2 ton;

void vertex() {
	art = INSTANCE_CUSTOM;
	ton = COLOR.rg;
	float g = length(MODEL_MATRIX[1].xyz);
	vec3 m = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec2 l = (VIEW_MATRIX * vec4(normalize(MODEL_MATRIX[0].xyz), 0.0)).xy;
	float kurz = length(l);
	l = kurz > 0.001 ? l / kurz : vec2(0.0, 1.0);
	vec2 e = VERTEX.xy * vec2(1.0 + art.z * kurz, 1.0) * g;
	POSITION = PROJECTION_MATRIX * vec4(m + vec3(l * e.x + vec2(-l.y, l.x) * e.y, 0.0), 1.0);
	VERTEX = m;
}

float zunge(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * (1.0 - abs(rau2(p) * 2.0 - 1.0));
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.1 + 7.7;
		a *= 0.5;
	}
	return s;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// nach vorn (in Zugrichtung) laeuft der Ballen spitz zu
	vec2 q = vec2(p.x, p.y * (1.0 + 0.55 * smoothstep(-0.2, 1.0, p.x) * min(art.z, 1.0)));
	float r = length(q);
	float alt = art.x;
	mat2 d = mat2(vec2(cos(art.w), sin(art.w)), vec2(-sin(art.w), cos(art.w)));
	float n = zunge(d * p * 1.15 + art.y * 31.0 + vec2(-film_zeit * 1.6, 0.0));
	float f = n * (1.70 + 0.35 * riss) + 0.16 - 0.14 * riss - r * 1.10 - alt * alt * 0.55;
	float rand = smoothstep(1.0, 0.7, r);
	float da = smoothstep(0.18, 0.50, f) * rand;
	float heiss = clamp((f - 0.20) * 1.10, 0.0, 1.0) * (1.0 - 0.80 * smoothstep(0.15, 1.0, alt)) * ton.x;
	vec3 farbe = mix(vec3(0.62, 0.052, 0.002), vec3(1.35, 0.20, 0.010), smoothstep(0.02, 0.26, heiss));
	farbe = mix(farbe, vec3(1.95, 0.62, 0.035), smoothstep(0.26, 0.56, heiss));
	farbe = mix(farbe, vec3(2.5, 1.45, 0.25), smoothstep(0.58, 0.95, heiss));
	float z = texture(tiefe, SCREEN_UV).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float ab = clamp((-w.z / w.w + VERTEX.z) / 0.12 + 0.6, 0.0, 1.0) * smoothstep(0.08, 0.45, -VERTEX.z);
	float deckt = da * ab * smoothstep(0.0, 0.06, alt) * (1.0 - smoothstep(0.70, 1.0, alt)) * ton.y;
	ALBEDO = farbe * hell * deckt;
	ALPHA = deckt * 0.94;
}
