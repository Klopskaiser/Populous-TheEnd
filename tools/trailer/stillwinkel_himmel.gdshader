shader_type sky;
#include "gemeinsam.gdshaderinc"
#include "strand_himmel.gdshaderinc"

uniform sampler2D perlgrund : source_color, filter_linear, repeat_disable;
uniform vec3 disc_dir;
uniform float disc_distance = 0.;
uniform float half_span;

// Blur RGB and coverage together, so even the silhouette loses definition.
vec4 distant_disc(vec2 uv, float radius) {
	vec4 sum=vec4(0.);
	for (int x=-2; x<=2; x++) {
		for (int y=-2; y<=2; y++) {
			vec2 delta=vec2(float(x),float(y));
			sum+=textureLod(perlgrund,uv+radius*delta,0.)*exp(-.5*dot(delta,delta));
		}
	}
	return sum/6.168925;
}

// A break in the cloud deck around the blue star. Dark anvil and rain veils below.
void sky(){
	vec3 d=EYEDIR;
	float h=max(d.y,0.);
	float w=sonnenabstand(d);
	vec4 cumulus=himmel_wolken(d);
	vec2 p=d.xz/(h+.16);
	vec3 q=vec3(p*1.72+vec2(film_zeit*.072,0.),film_zeit*.036);
	float n=fbm3(q,6);
	float billow=fbm3(q*3.1+vec3(n*2.),5);
	float ridge= .61*n+.39*billow;
	float hole=1.-smoothstep(.085,.38,w+.29*(ridge-.46));
	vec3 edge=vec3(.31,.47,.70)*(.85+.5*n);
	vec3 cloud=mix(vec3(.021,.036,.091),vec3(.32,.44,.60),smoothstep(.24,.76,ridge));
	cloud*=.45+.7*smoothstep(.15,.55,ridge);
	vec3 sky_color=mix(edge,cloud,smoothstep(.002,.19,h));
	sky_color=mix(sky_color,vec3(.04,.081,.21)+cumulus.rgb*.38,cumulus.a*.72);
	float curtains=fbm3(vec3(d.x*27.+h*5.+film_zeit*.15,d.z*31.,.5),4);
	sky_color*=1.-.52*smoothstep(.32,.73,curtains)*(1.-smoothstep(.04,.21,h));
	sky_color*=vec3(.29,.34,.45);
	float depth=dot(d,disc_dir);
	if (disc_distance>0. && depth>.978) {
		vec3 east=normalize(cross(disc_dir,vec3(0.,1.,0.)));
		vec3 up=cross(east,disc_dir);
		vec2 uv=.5+vec2(dot(d,east),-dot(d,up))/(2.*half_span*depth);
		float cover=smoothstep(.33,.69,ridge+.14*(billow-.5)+.12*cumulus.a);
		float haze=smoothstep(220.,410.,disc_distance);
		vec4 world=distant_disc(uv,(1.65+1.35*haze+1.1*cover)/288.);
		vec3 tint=vec3(.59,.72,.90);
		float transmission=(.62-.25*haze)*(1.-.86*cover);
		sky_color+=transmission*(world.rgb*tint-sky_color*world.a);
	}
	sky_color+=vec3(.04,.26,1.)*hole*(.35+.74*exp(-w*6.));
	float disk=1.-smoothstep(groesse-.002,groesse+.002,w);
	vec3 star=vec3(.036,.4,2.1)*(.72+fbm3(d*43.,5));
	sky_color=mix(sky_color,star+vec3(.1,.56,1.6)*pow(min(1.,w/groesse),5.),disk);
	sky_color+=vec3(.05,.17,.48)*exp(-abs(w-groesse)*36.);
	sky_color+=vec3(.25,.36,.66)*zuck*(.4+ridge);
	COLOR=mix(vec3(.048,.088,.15),sky_color,smoothstep(-.075,.008,d.y));
}
