shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

// Grade only the title set. Road markings and wet aggregate deliberately use
// the same world-space light falloff, even as the camera moves.
uniform sampler2D grain : filter_linear, repeat_enable;
uniform int surface_kind = 0;
uniform vec3 lamp = vec3(4.06,3.51,6.11);
uniform vec3 window_centre = vec3(5.10,1.82,7.34);
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wn=normalize(MODEL_MATRIX[0].xyz)*NORMAL.x+normalize(MODEL_MATRIX[1].xyz)*NORMAL.y+normalize(MODEL_MATRIX[2].xyz)*NORMAL.z;
	if (surface_kind == 11) {
		VERTEX.z += .011*sin(wp.y*1.84+wp.z+TIME*.94)*smoothstep(.7,3.,wp.y);
	}
}
float n(vec2 p) {
	return clamp((texture(grain,p/128.).r-.7843)*5.79,0.,1.);
}
vec3 to_display(vec3 c) {
	c=clamp(c,vec3(0.),vec3(1.));
	if (OUTPUT_IS_SRGB) return c;
	return mix(c/12.92,pow((c+.055)/1.055,vec3(2.4)),step(.04045,c));
}
void fragment() {
	vec2 delta = wp.xz-lamp.xz;
	vec2 paper=vec2(wp.x+wp.z*.83,wp.y);
	float patina = .52*n(paper*2.7)+.33*n(paper*32.)+.15*n(paper*.63);
	vec3 moon = vec3(.61,.72,.93);
	vec3 gold = vec3(1.,.79,.51);
	float pool = exp(-dot(delta,delta)*.122);
	float edge = max(0.,wn.y)*.38 + abs(wn.z)*.24 + .38;
	vec3 c=vec3(.08);
	if (surface_kind < 3) {
		vec2 q=wp.xz;
		float wet = .44*n(q*vec2(2.1,3.12))+.37*n(q*vec2(21.,14.37))+.19*n(q*vec2(.53,1.33));
		float grit = n(q*vec2(15.,35.));
		float streak = smoothstep(.33,.78,wet);
		float puddles = .4*grit+.60*wet;
		float gutter = abs(q.y-3.5);
		c = moon*(.115 + .047*puddles + .032*streak);
		c *= .87+.13*smoothstep(.10,.42,abs(gutter-1.24));
		c += gold*pool*(.086+.101*streak+.058*grit);
		float axis = mix(lamp.z,CAMERA_POSITION_WORLD.z,delta.x/(CAMERA_POSITION_WORLD.x-lamp.x));
		float d = abs(q.y-axis+.41*(wet-.5));
		float reflection = exp(-d*3.8)*exp(-abs(delta.x-2.)*.31);
		c += vec3(1.,.836,.607)*reflection*(.27*streak+.22*grit+.072);
		c *= .69+.31*smoothstep(.004,.16,2.89-gutter);
		if (surface_kind==1) {
			c += mix(vec3(.33,.36,.43),vec3(.68,.58,.44),pool)*(.44+.47*grit);
		}
		if (surface_kind==2) {
			float seam=abs(fract((q.x-13.)/1.24)-.5);
			c=(vec3(.139,.163,.204)+gold*pool*.35)*(.69+grit*.4)*(.7+.3*smoothstep(.003,.019,seam));
			c*=.48+.52*max(.0,wn.y);
			vec2 pad=abs(q-vec2(2.4,-.69));
			float shadow=length(max(pad-vec2(.97,.17),vec2(0.)));
			c*=1.-.76*exp(-shadow*5.4);
			float feet=length(abs(q-vec2(2.4,-.36))-vec2(1.48,.66));
			c*=1.-.72*exp(-feet*10.);
			c*=1.-.59*exp(-length(q-vec2(4.1,6.88))*7.);
			c+=vec3(.015,.022,.033)*smoothstep(.65,1.1,-q.y);
		}
	} else if (surface_kind==3) {
		// A warm lamp behind the lowered fabric, with narrow, irregular folds.
		vec2 q = wp.xy-window_centre.xy;
		float v = exp(-length((q-vec2(-.14,-.07))*vec2(1.37,1.68)));
		float folds=.93+.043*sin(q.x*68.+.13*sin(q.y*7.+TIME))+.029*sin(q.x*42.);
		c = mix(vec3(.39,.216,.13),vec3(1.,.865,.61),v*1.23);
		c *= folds*(.83+.24*patina);
		c *= .50+.50*smoothstep(.01,.18,min(.66-abs(q.x),.525-abs(q.y)));
	} else if (surface_kind==4) {
		float row=wp.y*4.1;
		float seam=abs(fract((wp.x+.295*mod(floor(row),2.))*1.68)-.50);
		float joint=min(seam,abs(fract(row)-.5));
		c = moon*(.171+.092*patina)+gold*pool*(.21+.096*patina);
		c *= .52+.48*smoothstep(.003,.036,joint);
		c *= .39+.61*smoothstep(.02,.49,wp.y);
	} else if (surface_kind==5) {
		vec2 delta_to_frame=abs(wp.xy-window_centre.xy);
		float d=length(max(delta_to_frame-vec2(.74,.59),vec2(0.)));
		c=moon*(.125+.093*patina)+gold*exp(-d*2.6)*.149;
		c*=.46+.54*smoothstep(.0,.46,2.82-wp.y);
		c*=.78+.22*smoothstep(.008,.05,fract(wp.y*6.9));
	} else if (surface_kind==6) {
		c=mix(vec3(.116,.07,.06),vec3(.41,.293,.219),.24+.44*patina+.23*n(vec2(wp.z*1.7,wp.y*72.)));
		c*=.55+.75*edge;
	} else if (surface_kind==7) {
		c=moon*(.24+.25*patina)*edge;
		c+=gold*.24*pool*(1.-smoothstep(2.42,4.01,wp.y));
		c*=.73+.27*max(0.,-wn.z);
	} else if (surface_kind==8) {
		c=vec3(.18,.32,.39)*(.78+.27*patina);
	} else if (surface_kind==9) {
		c=moon*(.63+.15*patina)*(.73+.4*edge);
	} else if (surface_kind==10) {
		c=moon*edge*(.115+.12*patina);
	} else {
		float facing=clamp(.32*wn.x+.59*wn.y+.15*wn.z+.32,0.,1.);
		vec2 bark=vec2(wp.x*.573+wp.z,wp.y+.37*wp.x);
		patina=.53*n(bark*11.6)+.47*n(bark*36.);
		float dapple=smoothstep(.27,.85,patina);
		c=surface_kind==12 ? vec3(.04,.061,.076) : mix(vec3(.019,.03,.048),vec3(.075,.116,.124),facing * (.23+.77*dapple));
		c+=gold*.16*pool;
	}
	float depth=max(CAMERA_POSITION_WORLD.x-wp.x,0.);
	float haze=1.-exp(-max(.0,depth-11.)*.032);
	if(surface_kind==11){haze=1.-exp(-max(.0,depth-9.)*.019);}
	float ground_mist=exp(-abs(wp.y-.51)*.63);
	vec3 dusk = vec3(.113,.141,.206) + vec3(.102,.115,.143)*ground_mist;
	if(surface_kind<3 || surface_kind==12){ haze=smoothstep(11.,53.,depth); }
	dusk=mix(dusk,vec3(.209,.252,.345),smoothstep(60.,106.,depth));
	c=mix(c,dusk,haze);
	ALBEDO=to_display(c);
}
