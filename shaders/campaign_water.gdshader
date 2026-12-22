shader_type spatial;
render_mode depth_draw_always, diffuse_burley, specular_schlick_ggx;

// Campaign screen (2026-12-22): the sea on a world disc (fall = 0) and the curtain where
// it runs over the edge (fall = 1, UV.y down, UV.x around).

uniform vec3 shallow : source_color = vec3(0.16, 0.50, 0.58);
uniform vec3 deep : source_color = vec3(0.04, 0.18, 0.36);
uniform float fall = 0.0;

varying vec3 obj;

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash1(i), hash1(i + vec2(1, 0)), f.x), mix(hash1(i + vec2(0, 1)), hash1(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	obj = VERTEX;
}

void fragment() {
	if (fall > 0.5) {
		float streaks = noise(vec2(UV.x * 260.0, UV.y * 2.2 - TIME * 0.9)) * 0.6
			+ noise(vec2(UV.x * 90.0, UV.y * 1.2 - TIME * 0.6)) * 0.4;
		ALBEDO = mix(shallow, vec3(0.85, 0.95, 1.0), smoothstep(0.35, 0.8, streaks));
		ALPHA = smoothstep(0.18, 0.75, streaks) * pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.5) * 0.85;
		EMISSION = ALBEDO * 0.12;
		ROUGHNESS = 0.6;
	} else {
		float w = noise(obj.xz * 3.1 + TIME * 0.12) * 0.6 + noise(obj.xz * 7.7 - TIME * 0.17) * 0.4;
		float r = length(obj.xz) / 6.0;
		ALBEDO = mix(shallow, deep, smoothstep(0.15, 0.85, w * 0.6 + r * 0.4));
		ALBEDO += vec3(0.9, 0.97, 1.0) * smoothstep(0.965, 0.995, r) * 0.5;
		float gx = noise(obj.xz * 7.7 + vec2(0.15, 0.0) - TIME * 0.17) - noise(obj.xz * 7.7 - TIME * 0.17);
		NORMAL = normalize(NORMAL + vec3(gx, 0.0, gx) * 0.35);
		ROUGHNESS = 0.22;
		ALPHA = 0.93;
	}
}
