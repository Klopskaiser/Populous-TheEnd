shader_type spatial;

// Grass tufts of the ground decoration (GroundDecor, 2026-12-11). One tuft is a
// handful of single-triangle blades, drawn as a MultiMesh per decor chunk.
//
// Opaque on purpose: no alpha texture, no sorting, no overdraw of transparent
// quads. The blades are lit like the ground under them (normal straight up), so
// a patch reads as a soft, darker and lighter meadow, not as a noisy thicket.
//
// What the shader does besides colour:
//   * wind: the tips sway, the roots stay put (UV.y is 0 at the root, 1 at the tip);
//   * burnt ground: where the terrain's burn map is hot, the tuft lies flat and
//     comes back as the ground recovers (the same map the terrain shader reads);
//   * buildings: a tuft under a building's footprint is collapsed (block map, one
//     texel per cell, written by GroundDecor).
render_mode cull_disabled, specular_disabled, world_vertex_coords;

uniform vec3 root_color : source_color = vec3(0.16, 0.30, 0.10);
uniform vec3 tip_color : source_color = vec3(0.42, 0.60, 0.22);
// Edge length of the map in metres (both maps have one texel per cell).
uniform float map_size = 0.0;
uniform sampler2D block_map : hint_default_black, filter_nearest, repeat_disable;
uniform sampler2D scorch_map : hint_default_black, filter_linear, repeat_disable;
uniform bool use_scorch = false;
uniform float wind_strength : hint_range(0.0, 0.4) = 0.07;
uniform float wind_speed : hint_range(0.0, 4.0) = 1.3;
// Wind of the weather (WeatherView): 1 = as always, a storm bends the tufts over.
global uniform float weather_wind;

varying float tip;

void vertex() {
	// world_vertex_coords: VERTEX is already in world space, the instance origin
	// is the translation column of the instance transform.
	vec3 origin = MODEL_MATRIX[3].xyz;
	tip = UV.y;
	float grow = 1.0;
	if (map_size > 0.0) {
		vec2 muv = origin.xz / map_size;
		if (textureLod(block_map, muv, 0.0).r > 0.5) {
			grow = 0.0;
		} else if (use_scorch) {
			grow = 1.0 - smoothstep(0.08, 0.45, textureLod(scorch_map, muv, 0.0).r);
		}
	}
	// Two sines of different period, phase from the position: neighbouring tufts
	// move together, a whole patch never moves in step.
	float t = TIME * wind_speed;
	float gust = sin(t + origin.x * 0.31 + origin.z * 0.23)
			+ 0.5 * sin(t * 2.3 + origin.x * 1.1 - origin.z * 0.7 + UV.x * 6.0);
	// More wind widens the sway, adds short gusts and leans the tufts with it. The speed
	// stays: a changing factor on TIME would make every tuft jump.
	float extra = max(weather_wind - 1.0, 0.0);
	gust = gust * weather_wind + extra * (0.9 + 0.8 * sin(TIME * 5.3 + origin.x * 0.55 + origin.z * 0.4));
	vec2 sway = vec2(0.8, 0.6) * gust * wind_strength * tip * tip;
	VERTEX.xz += sway;
	// Burnt or built over: the whole tuft shrinks into its root.
	VERTEX = mix(origin, VERTEX, grow);
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	// COLOR is the tuft's own tint (MultiMesh instance colour).
	ALBEDO = mix(root_color, tip_color, tip) * COLOR.rgb;
	ROUGHNESS = 1.0;
	// Both faces lit from above, whichever side the camera sees.
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
