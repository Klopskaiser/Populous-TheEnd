shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
global uniform float film_zeit;
uniform float phase;
uniform float charge;

void vertex() {
	// Keep the tips pointing up as the wrists turn. The quad follows the fist.
	vec4 anchor=VIEW_MATRIX * MODEL_MATRIX[3];
	vec2 size=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	anchor.xy+=(VERTEX.xy+vec2(0.,.17))*size;
	anchor.z+=.044;
	POSITION=PROJECTION_MATRIX*anchor;
}

void fragment() {
	vec2 p=(UV-vec2(.5,.67))*vec2(3.55,-4.4);
	float t=film_zeit*13.+phase;
	float y=max(0.,p.y);
	float flutter=sin(t+y*3.1)+.56*sin(1.7*t-y*5.);
	float x=p.x+.073*y*flutter;
	float heat=1.-length(vec2(x,p.y));
	for(int i=0;i<3;i++){
		float u=float(i)-1.;
		float a=t*(1.+.17*u)+2.8*u;
		float h=1.98-.56*abs(u)+.24*sin(a);
		float w=.49-.23*abs(u);
		float tongue=abs(x-u*.56+.12*sin(2.4*y+a)*y);
		float tip=1.-tongue/w-max(0.,p.y-.34)/(h-.34);
		heat=max(heat,min(tip,p.y+.26));
	}
	float flicker=.035*sin(t*3.+4.*p.x+5.*p.y);
	float glow=heat+.13-.18*p.y+flicker;
	vec3 red=vec3(1.05,.046,.006);
	vec3 orange=vec3(2.0,.29,.014);
	vec3 gold=vec3(3.1,1.43,.10);
	ALBEDO=mix(mix(red,orange,smoothstep(.03,.38,glow)),gold,smoothstep(.39,.73,glow));
	ALBEDO*=1.+.22*charge;
	ALPHA=smoothstep(-.05,.105,heat)*.98;
}
