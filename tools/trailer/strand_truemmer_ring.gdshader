shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: Schaumring auf dem Wasser, wo ein Truemmerteil einschlaegt (strand_truemmer.gd). INSTANCE_CUSTOM: x Alter (s),
// y eigener Anfang, z Helligkeit, w 1 = weg (das Rad taucht auf).

#include "gemeinsam.gdshaderinc"

varying flat vec4 art;

void vertex() {
	art = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float s = art.x;
	float n = fbm2(p * 4.5 + art.y * 50.0, 4);
	float ring = smoothstep(0.62, 0.80, r + 0.25 * (n - 0.45)) * smoothstep(1.0, 0.86, r);
	float innen = smoothstep(0.85, 0.35, r) * smoothstep(0.40 + 0.10 * s, 0.60 + 0.10 * s, n);
	float a = (ring * exp(-s * 0.9) + 0.85 * innen * exp(-s * 0.55)) * smoothstep(0.0, 0.10, s) * 0.9 * (1.0 - art.w);
	vec3 farbe = mix(vec3(0.62, 0.84, 0.86), vec3(0.97, 1.0, 1.0), n * 1.4) * art.z;
	ALBEDO = farbe * a;
	ALPHA = a;
}
