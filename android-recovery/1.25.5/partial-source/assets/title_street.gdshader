shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform sampler2D grain : filter_linear, repeat_enable;
uniform vec3 lamp;
uniform vec3 bedroom;

varying vec3 world;
varying flat float kind;

float n(vec2 p) {
	return clamp((texture(grain,p/128.0).r-.7843)*5.79,0.,1.);
}
float clouds(vec2 p) {
	return n(p)*.5 + n(p*2.1)*.25 + n(p*4.2)*.16 + n(p*9.5)*.09;
}
vec3 display_colour(vec3 c) {
	c = clamp(c,vec3(0.),vec3(1.));
	if (OUTPUT_IS_SRGB) return c;
	return mix(c/12.92,pow((c+.055)/1.055,vec3(2.4)),step(.04045,c));
}
void vertex() {
	world = VERTEX;
	kind = UV2.x;
	if (kind == 6.) {
		float wind = sin(TIME*1.3 + VERTEX.x*.92 + VERTEX.z*.36) + .44*sin(TIME*2.13 + VERTEX.y*.93);
		VERTEX.x += wind*(.007 + .001*max(VERTEX.y,0.));
	}
}
vec3 night_sky(vec3 ray) {
	vec2 uv = ray.xy * vec2(5.,12.) - vec2(.034,.015)*TIME;
	float cloud = clouds(uv) - .5;
	float haze = exp(-max(.0,ray.y)*4.);
	vec3 colour = mix(vec3(.059,.107,.185),vec3(.365,.52,.64),haze);
	float distance_to_moon = length((ray.xy-vec2(.06,.245))*vec2(1.,1.));
	float halo = exp(-distance_to_moon*9.);
	colour += vec3(.34,.38,.43)*halo;
	colour += (.29+halo*.36)*cloud;
	colour += vec3(.61,.64,.59)*(1.-smoothstep(.020,.022,distance_to_moon))*smoothstep(-.19,.16,cloud);
	return colour;
}
vec3 road_surface(vec3 p, vec2 eye) {
	vec2 q = p.xz;
	float grit = n(q * vec2(28.,13.));
	float wet = smoothstep(.26,.73,clouds(q*vec2(1.3,5.8)));
	float ripple = n(q*vec2(1.8,26.))-.5;
	vec3 base = vec3(.075,.126,.177) + .064*grit + vec3(.028,.067,.098)*wet;
	float line = 1.-smoothstep(.035,.050,abs(q.y));
	line *= 1.-smoothstep(.51,.54,abs(mod(q.x+1.2,3.)-1.5));
	line += 1.-smoothstep(.033,.055,abs(abs(q.y)-3.083));
	base += vec3(.223,.262,.249)*line*(.24+grit*.76);
	// A long broken sheen points at the lamp and bedroom in perspective,
	// rather than sliding with a screen-space overlay.
	float d = length((q-lamp.xz)*vec2(.77,.75));
	float pool = exp(-.159*d*d);
	float path = mix(lamp.x, eye.x, (q.y-lamp.z)/(eye.y-lamp.z));
	float dx = abs(q.x-path + .33*ripple);
	float glint = exp(-dx*(2.7+1.6*grit)) * (.32+.68*wet) * (1.3+ripple*.7);
	vec3 gold = vec3(1.,.665,.345);
	base += gold*(pool*(.22+.15*grit)+glint*.68);
	float wpath = mix(bedroom.x, eye.x, (q.y-bedroom.z)/(eye.y-bedroom.z));
	base += vec3(.29,.16,.081)*exp(-abs(q.x-wpath+.3*ripple)*1.64)*wet;
	base *= .64+.36*smoothstep(.0,.28,3.3-abs(q.y));
	return base;
}
void fragment() {
	vec3 p = world;
	vec3 c = COLOR.rgb;
	if (kind == 1.) {
		c = night_sky(normalize(p-CAMERA_POSITION_WORLD));
	} else if (kind == 3.) {
		c = road_surface(p,CAMERA_POSITION_WORLD.xz);
	} else {
		vec2 coord = vec2(p.x+p.z*.55,p.y);
		float patina = n(coord*22.)*.28 + n(coord*3.3)*.36 + n(coord*.96)*.36;
		float lampfall = exp(-.108*dot(p-lamp,p-lamp));
		float windowfall = exp(-.45*dot(p-bedroom,p-bedroom));
		if (kind == 2.) {
			float board = fract(p.y*6.78);
			c *= .68+.21*board+.11*n(vec2(p.x*.71,floor(p.y*6.78)));
			c *= .72+.28*smoothstep(.01,.11,board);
			c *= .41+.59*smoothstep(.0,1.54,p.y);
			c *= .29+.71*smoothstep(.0,.64,abs(5.54-p.y));
			float v = max(abs(p.x-bedroom.x)-1.18,abs(p.y-bedroom.y)-.96);
			c *= .55+.45*smoothstep(.01,.42,v);
			c += vec3(.20,.113,.041)*windowfall;
		} else if (kind == 4.) {
			c = mix(vec3(.019,.037,.060),vec3(.126,.21,.305),UV.y*.82*patina);
			c *= .51+.49*smoothstep(.32,.38,UV.x+UV.y*.28);
		} else if (kind == 5.) {
			float glow = exp(-length((UV-vec2(.74,.303))*vec2(2.8,2.4)));
			float hem = .397 + .010*sin(UV.x*5.3+TIME*.76);
			float folds = .55+.19*sin(UV.x*94.)+.09*sin(UV.x*176.);
			c = mix(vec3(.33,.18,.113),vec3(1.,.801,.51),glow*1.57);
			if (UV.y>hem) {
				c = vec3(.08,.113,.15) + vec3(.69,.414,.222)*glow*folds;
			}
			c += .016*sin(TIME*1.73)*glow;
		} else if(kind == 7.) {
			c *= .72+.4*fract(p.y*6.1);
		}
		c *= .66+.65*patina;
		c += vec3(.398,.261,.13)*lampfall;
		if (kind == 8.) c = COLOR.rgb;
		float depth = max(0., -p.z-9.);
		float fog = 1.-exp(-depth*.063);
		c = mix(c,vec3(.274,.394,.493)*(.77 + .18*sin(p.x*.17+TIME*.12)),fog);
	}
	c *= .75 + .25*smoothstep(.14,.49,SCREEN_UV.y);
	float grain_value = texture(grain,FRAGCOORD.xy/128.).r-.87;
	ALBEDO = display_colour(c + grain_value*.123);
}
