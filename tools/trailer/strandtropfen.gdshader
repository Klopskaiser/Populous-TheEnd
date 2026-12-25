shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: fallende Tropfen und Spritzer (strand_sturm.gd). x-Achse der Instanz: Flugrichtung. INSTANCE_CUSTOM: x Streckung laengs
// der Bahn, y Deckung, z Schein der Perle (0..1), w Schaum statt klarem Wasser (0..1).

uniform vec3 perle = vec3(0.16, 1.0, 0.62);
uniform float hell = 1.0;
varying flat vec4 art;

void vertex() {
	art = INSTANCE_CUSTOM;
	float g = length(MODEL_MATRIX[1].xyz);
	vec3 m = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec2 l = (VIEW_MATRIX * vec4(normalize(MODEL_MATRIX[0].xyz), 0.0)).xy;
	float kurz = length(l);
	l = kurz > 0.001 ? l / kurz : vec2(1.0, 0.0);
	vec2 e = VERTEX.xy * vec2(1.0 + art.x * kurz, 1.0) * g;
	m += vec3(l * e.x + vec2(-l.y, l.x) * e.y, 0.0);
	POSITION = PROJECTION_MATRIX * vec4(m, 1.0);
	VERTEX = m;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float da = smoothstep(1.0, 0.70, r) * art.y;
	// Klar: dunkle Mitte, heller Rand, Glanzpunkt; Schaum: durchgehend weiss
	float rand = smoothstep(0.25, 0.85, r);
	vec3 klar = mix(vec3(0.24, 0.58, 0.64), vec3(0.92, 0.99, 1.0), rand) + vec3(0.9) * smoothstep(0.35, 0.10, length(p - vec2(-0.25, -0.35)));
	vec3 farbe = mix(klar, vec3(0.93, 0.99, 1.0), art.w) * hell;
	farbe = mix(farbe, farbe * 0.6 + perle * 1.1, art.z);
	float a = da * mix(0.40 + 0.50 * rand, 0.92, art.w);
	ALBEDO = farbe * a;
	ALPHA = a;
}
