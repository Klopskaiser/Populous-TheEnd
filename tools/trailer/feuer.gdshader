shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 6: Ballen aus dem Feueratem der Drachenmaid (atem.gd). INSTANCE_CUSTOM: x Alter 0..1, y Eigenart, z Streckung laengs
// der Flugrichtung, w Drehung am Bild. Jung weissgelb, dann orange, am Ende roter Saum und schwarzer Russ.

#include "gemeinsam.gdshaderinc"

uniform sampler2D tiefe : hint_depth_texture, filter_nearest;
varying flat vec4 art;

void vertex() {
	art = INSTANCE_CUSTOM;
	float g = length(MODEL_MATRIX[1].xyz);
	vec3 m = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	// Flugrichtung (x-Achse der Instanz) im Bild
	vec2 l = (VIEW_MATRIX * vec4(normalize(MODEL_MATRIX[0].xyz), 0.0)).xy;
	float kurz = length(l);
	l = kurz > 0.001 ? l / kurz : vec2(1.0, 0.0);
	vec2 e = VERTEX.xy * vec2(1.0 + art.z * kurz, 1.0) * g;
	POSITION = PROJECTION_MATRIX * vec4(m + vec3(l * e.x + vec2(-l.y, l.x) * e.y, 0.0), 1.0);
	VERTEX = m;
}

float zunge(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		s += a * (1.0 - abs(rau2(p) * 2.0 - 1.0));
		p = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p * 2.1 + 7.7;
		a *= 0.5;
	}
	return s;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float alt = art.x;
	mat2 d = mat2(vec2(cos(art.w), sin(art.w)), vec2(-sin(art.w), cos(art.w)));
	float n = zunge(d * p * 1.5 + art.y * 31.0 + vec2(-film_zeit * 1.3, 0.0));
	float f = n * 1.75 + 0.10 - r * 1.05 - alt * alt * 0.50;
	float rand = smoothstep(1.0, 0.7, r);
	float da = smoothstep(0.18, 0.55, f) * rand;
	float heiss = clamp((f - 0.22) * 1.35, 0.0, 1.0) * (1.0 - smoothstep(0.35, 0.95, alt));
	vec3 farbe = mix(vec3(0.30, 0.022, 0.003), vec3(1.15, 0.20, 0.014), smoothstep(0.04, 0.42, heiss));
	farbe = mix(farbe, vec3(1.75, 0.62, 0.075), smoothstep(0.40, 0.78, heiss));
	farbe = mix(farbe, vec3(2.3, 1.30, 0.36), smoothstep(0.78, 1.0, heiss) * (1.0 - alt));
	float glueht = smoothstep(0.0, 0.10, heiss);
	float z = texture(tiefe, SCREEN_UV).r;
	vec4 w = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0);
	float ab = clamp((-w.z / w.w + VERTEX.z) / 0.25, 0.0, 1.0) * smoothstep(0.08, 0.45, -VERTEX.z);
	float leben = smoothstep(0.0, 0.05, alt) * (1.0 - smoothstep(0.72, 1.0, alt));
	float deckt = da * ab * leben;
	ALBEDO = (farbe * glueht + vec3(0.012, 0.008, 0.007) * (1.0 - glueht)) * deckt * mix(0.55, 1.0, glueht);
	ALPHA = deckt * mix(0.62, 0.86, glueht);
}
