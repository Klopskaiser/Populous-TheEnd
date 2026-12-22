shader_type spatial;
// Depth IS written: depth_draw_never would put the dome among the transparent things, and it
// would be drawn over the orbits and the glow.
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

// Campaign screen (2026-12-22): the dome around the solar system. The nebula is painted
// once (campaign_nebula.gdshader); the stars are computed per pixel so they stay sharp.

uniform sampler2D nebula : source_color, filter_linear, repeat_enable;

varying vec3 dir;

float hash1(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	dir = VERTEX;
}

vec3 star_layer(vec3 d, float cells, float density, float mag, float size) {
	vec3 p = d * cells;
	vec3 cell = floor(p);
	float pick = hash1(cell);
	if (pick > density) {
		return vec3(0.0);
	}
	vec3 offset = vec3(hash1(cell + 3.3), hash1(cell + 7.7), hash1(cell + 13.1)) * 0.5 + 0.25;
	float dist = length(fract(p) - offset);
	float core = pow(1.0 - smoothstep(0.0, size, dist), 3.0);
	float halo = pow(1.0 - smoothstep(0.0, size * 2.4, dist), 4.0) * 0.25;
	float twinkle = 0.78 + 0.22 * sin(TIME * (0.8 + 2.4 * hash1(cell + 21.0)) + pick * 700.0);
	vec3 tint = mix(vec3(0.70, 0.82, 1.0), vec3(1.0, 0.86, 0.68), hash1(cell + 31.0));
	return tint * (core + halo) * mag * twinkle;
}

void fragment() {
	vec3 d = normalize(dir);
	vec2 uv = vec2(atan(d.z, d.x) / TAU, acos(clamp(d.y, -1.0, 1.0)) / PI);
	// textureLod: atan wraps inside one pixel, automatic mips would draw a line there.
	vec3 col = textureLod(nebula, uv, 0.0).rgb;
	col += star_layer(d, 190.0, 0.10, 0.55, 0.15);
	col += star_layer(d, 95.0, 0.07, 1.0, 0.12);
	col += star_layer(d, 38.0, 0.045, 1.9, 0.10);
	ALBEDO = col;
}
