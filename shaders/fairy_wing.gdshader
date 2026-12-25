shader_type spatial;
// Wings of the fairy queen in the campaign menu (user spec 2026-12-25): a thin skin that lets light through
// and shimmers between pink and turquoise with the angle of view. picture: RGB = colour, A = cover
// (painted by tools/einheiten/fee_fein.py).
render_mode blend_mix, cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float shimmer = 0.34;

void fragment() {
	vec4 b = texture(picture, UV);
	float slant = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float run = UV.x * 1.6 + UV.y * 0.9 + slant * 2.2;
	vec3 pearl = 0.5 + 0.5 * cos(6.2832 * (run + vec3(0.00, 0.36, 0.62)));
	pearl = mix(vec3(1.0, 0.62, 0.86), pearl, 0.55);
	ALBEDO = b.rgb;
	EMISSION = b.rgb * 0.16 + pearl * shimmer * (0.10 + 0.90 * slant * slant) * (0.4 + 0.6 * UV.x);
	ROUGHNESS = 0.22;
	SPECULAR = 0.6;
	BACKLIGHT = b.rgb * 0.75;
	ALPHA = clamp(b.a + 0.25 * slant * slant, 0.0, 1.0);
}
