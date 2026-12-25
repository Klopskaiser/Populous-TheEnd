shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Trailer Nr. 7: das Kroenchen, das eine Perle beim Aufschlag aus dem Wasser schlaegt. Netz: Rohr mit UV.x = Winkel, UV.y = Hoehe (0..1).

#include "gemeinsam.gdshaderinc"

uniform float alt = 0.0;          // 0..1
uniform float eigen = 0.0;
uniform float hell = 1.0;
uniform vec3 perle = vec3(0.16, 1.0, 0.62);

void vertex() {
	float a = UV.x * TAU;
	float zacke = pow(abs(cos(a * 4.0 + eigen)), 2.0) * 0.55 + 0.45 * rau2(vec2(cos(a), sin(a)) * 3.0 + eigen);
	float h = UV.y * (0.40 + 0.75 * zacke);
	float weit = 1.0 + 0.55 * UV.y * UV.y;
	VERTEX = vec3(cos(a) * weit, h, sin(a) * weit);
	NORMAL = vec3(cos(a), 0.3, sin(a));
}

void fragment() {
	vec2 k = vec2(cos(UV.x * TAU), sin(UV.x * TAU));
	float n = fbm3(vec3(k * 4.0, UV.y * 2.5 - alt * 2.0) + eigen, 3) / 0.875;
	float saum = smoothstep(0.62, 0.95, UV.y);
	float da = smoothstep(0.98, 0.90, UV.y) * smoothstep(alt * 0.85 - 0.25, alt * 0.85 + 0.05, n + 0.25 * saum);
	float schraeg = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	vec3 farbe = mix(vec3(0.20, 0.62, 0.66), vec3(0.93, 1.0, 1.0), clamp(saum + schraeg * 0.9 + 0.5 * (n - 0.4), 0.0, 1.0)) * hell;
	farbe += perle * (1.0 - UV.y) * 0.65 * (1.0 - alt);
	float a = da * clamp(0.38 + 0.5 * saum + 0.5 * schraeg, 0.0, 0.95) * (1.0 - smoothstep(0.65, 1.0, alt));
	ALBEDO = farbe * a;
	ALPHA = a;
}
