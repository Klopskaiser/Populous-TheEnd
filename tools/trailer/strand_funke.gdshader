shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: Funken und Wassertropfen als kurze Striche. Die x-Achse der Instanz ist die Flugrichtung samt Laenge, die y-Achse die
// Dicke. COLOR.rgb Farbe (auch ueber 1), COLOR.a Deckung (0 = nur Licht).
// INSTANCE_CUSTOM.x = 1: weicher Lichthof um ein Feuer.

varying flat vec4 ton;
varying flat float hof;

void vertex() {
	ton = COLOR;
	hof = INSTANCE_CUSTOM.x;
	vec3 m = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec2 l = (VIEW_MATRIX * vec4(MODEL_MATRIX[0].xyz, 0.0)).xy;
	// nie duenner als etwa ein Bildpunkt, sonst flimmert es
	float d = max(length(MODEL_MATRIX[1].xyz), -m.z * 0.0011);
	float lang = max(length(l), d);
	l = lang > d ? normalize(l) : vec2(1.0, 0.0);
	vec2 e = VERTEX.xy * vec2(lang, d);
	POSITION = PROJECTION_MATRIX * vec4(m + vec3(l * e.x + vec2(-l.y, l.x) * e.y, 0.0), 1.0);
	VERTEX = m;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = min(length(p), 1.0);
	float a = hof > 0.5 ? pow(1.0 - r, 2.6) : smoothstep(1.0, 0.35, r);
	ALBEDO = ton.rgb * a;
	ALPHA = a * ton.a;
}
