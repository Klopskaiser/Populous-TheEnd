shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Trailer Nr. 6: der Papyrus. Duenn, Licht scheint durch; die Raender rollen sich.

uniform sampler2D bild : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec3 c = texture(bild, UV).rgb;
	if (!FRONT_FACING) {
		c = mix(c, vec3(0.44, 0.33, 0.19), 0.75);
	}
	ALBEDO = c;
	BACKLIGHT = c * 0.5;
	ROUGHNESS = 0.88;
	SPECULAR = 0.2;
}
