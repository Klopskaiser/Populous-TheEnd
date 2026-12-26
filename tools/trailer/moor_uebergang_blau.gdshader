shader_type canvas_item;
render_mode unshaded;

// Trailer Nr. 8, Schluss: das Blau kommt aus der Iris selbst (moor_auge.gdshader). Diese Ebene fuellt nur, was am Rand noch dunkel ist (Lidschatten,
// Lidrand), mit demselben Licht von der Pupille nach aussen und zieht die Bildwerte zuletzt genau auf `farbe`; bei zu = 1 ist alles gleichmaessig.
// Das Bild bleibt scharf. Misst in Halbmessern der Iris um die Pupille und waechst deshalb mit der Fahrt.

uniform sampler2D bild : hint_screen_texture, filter_nearest, repeat_disable;
uniform float zu = 0.0;                    // 0..1
uniform vec2 mitte = vec2(0.5);            // Pupille im Bild (UV)
uniform float iris = 0.1;                  // Halbmesser der Iris im Bild (Bildhoehen)
uniform vec3 farbe = vec3(0.12, 0.59, 1.0);

void fragment() {
	vec2 breit = vec2(SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, 1.0);          // Bildhoehen -> UV
	float r = length((UV - mitte) / breit / iris);
	vec3 col = textureLod(bild, SCREEN_UV, 0.0).rgb;
	float licht = smoothstep(0.0, 1.0, zu * 1.9 - 0.9 * smoothstep(0.0, 0.8, r));
	col = max(col, mix(col, farbe, licht));
	COLOR = vec4(mix(col, farbe, smoothstep(0.66, 1.0, zu)), 1.0);
}
