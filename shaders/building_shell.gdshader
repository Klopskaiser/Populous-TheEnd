shader_type spatial;

// Shell of a building model with an inner skeleton (BuildingSkeleton): replaces the
// model's StandardMaterial3D surfaces so the shell can fall off tile by tile
// (shaders/building_decay.gdshaderinc). Looks like the glTF material while whole.
render_mode cull_disabled;

#include "res://shaders/building_decay.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool has_albedo_tex = true;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform float emission_energy = 0.0;
uniform float roughness_value = 0.92;
uniform float specular_value = 0.2;

void vertex() {
	decay_pos = VERTEX;
}

void fragment() {
	if (decay_cut(FRONT_FACING)) {
		discard;
	}
	vec3 c = albedo_color.rgb;
	if (has_albedo_tex) {
		c *= texture(albedo_tex, UV).rgb;
	}
	ALBEDO = c * decay_shade(FRONT_FACING);
	ROUGHNESS = roughness_value;
	SPECULAR = specular_value;
	if (emission_energy > 0.0) {
		EMISSION = c * emission_energy;
	}
}
