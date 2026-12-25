shader_type spatial;
render_mode diffuse_burley;

// Trailer: Feldsteine und Felsbrocken, oben bemoost.

#include "gemeinsam.gdshaderinc"

uniform sampler2D fels : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float moos = 0.85;
uniform float dichte = 0.22;     // Kacheln der Textur je Meter
uniform vec3 ton = vec3(1.0);
varying vec3 welt;
varying vec3 n;

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 p = welt * dichte;
	vec3 c = texture(fels, p.zy).rgb * w.x + texture(fels, p.xz).rgb * w.y + texture(fels, p.xy).rgb * w.z;
	float r = fbm3(welt * 1.3, 4);
	c *= 0.62 + 0.75 * r;
	c = mix(c, vec3(0.085, 0.115, 0.035) * (0.6 + r), smoothstep(0.62, 0.90, n.y + (r - 0.47) * 0.9) * moos);
	ALBEDO = c * ton;
	ROUGHNESS = 0.93;
}
