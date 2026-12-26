shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Trailer Nr. 8: Rundschild der Krieger, vorn in Stammesfarbe bemalt, darauf hell die Spirale (UV2 = Ort auf der Scheibe 0..1, hinten -1).
#include "gemeinsam.gdshaderinc"

uniform vec4 farbe : source_color = vec4(1.0);
uniform vec4 stamm : source_color = vec4(1.0);
uniform sampler2D bild : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bild_rau : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bild_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D zeichen : filter_linear_mipmap, repeat_disable;
uniform vec2 uv_mal = vec2(1.0);
uniform float normal_stark = 1.0;
varying vec2 scheibe;

void vertex() {
	scheibe = UV2;
	UV *= uv_mal;
}

void fragment() {
	vec3 holz = farbe.rgb * texture(bild, UV).rgb * COLOR.rgb;
	float grau = dot(holz, vec3(0.4, 0.4, 0.2));
	vec3 c = holz;
	if (scheibe.x > -0.5) {
		float ab = fbm3(vec3(scheibe * vec2(26.0, 7.0), 3.0), 3) / 0.875;          // abgeblaettert, laengs der Bretter
		float farb = smoothstep(0.24, 0.36, ab);
		float hell = smoothstep(0.40, 0.60, texture(zeichen, (scheibe - 0.5) * 1.18 + 0.5).r);
		vec3 lack = mix(stamm.rgb * 1.15, vec3(0.80, 0.72, 0.86), hell) * mix(0.75, 1.15, clamp(grau * 5.0, 0.0, 1.0));
		c = mix(holz, lack, farb);
	}
	ALBEDO = c;
	ROUGHNESS = texture(bild_rau, UV).g;
	NORMAL_MAP = texture(bild_normal, UV).rgb;
	NORMAL_MAP_DEPTH = normal_stark;
}
