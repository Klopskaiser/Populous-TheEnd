shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer: ferne Scheibenwelt am Taghimmel, blass im Dunst.
uniform sampler2D bild : source_color, filter_linear_mipmap;
uniform vec3 dunst = vec3(0.45, 0.62, 0.90);
uniform float klar = 0.45;

void fragment() {
	vec4 t = texture(bild, UV);
	float unten = smoothstep(0.98, 0.45, UV.y);
	ALBEDO = mix(dunst, t.rgb, 0.62);
	ALPHA = t.a * klar * mix(0.35, 1.0, unten);
}
