shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 8: einzelne Funken, die sich von Fingern und Ohren der Fuchsmagierin loesen. Farbe je Funke: r = Groesse (m), a = Kraft.

varying float hell;

void vertex() {
	vec4 v = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	float punkt = -v.z * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	v.xy += VERTEX.xy * max(COLOR.r, punkt * 1.5) * 2.4;
	hell = COLOR.a;
	POSITION = hell > 0.004 ? PROJECTION_MATRIX * v : vec4(2.0, 2.0, 2.0, 1.0);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float kern = exp(-r * r * 20.0);
	float a = hell * (kern + 0.25 * exp(-r * r * 4.5) * smoothstep(1.0, 0.6, r));
	ALBEDO = mix(vec3(0.70, 0.35, 1.25), vec3(2.1, 1.8, 2.4), kern) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
