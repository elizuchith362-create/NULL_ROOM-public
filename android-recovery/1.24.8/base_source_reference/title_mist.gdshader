shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,fog_disabled,depth_draw_never;
uniform sampler2D grain : filter_linear, repeat_enable;
uniform vec3 lamp;
uniform vec3 bedroom;
varying vec3 world;
varying flat float kind;
float noise_at(vec2 p) {
	return (texture(grain,p/128.).r-.784)*5.75;
}
void vertex() {
	world = VERTEX;
	kind = UV2.x;
}
void fragment() {
	float radius = length(UV-.5)*2.;
	vec3 tint = vec3(1.,.68,.37);
	float intensity = .0;
	if (kind == 0.) {
		intensity = .42*exp(-radius*4.5)+.78*exp(-radius*19.);
	} else if (kind == 1.) {
		float drop = 1.-UV.y;
		float edge = abs(UV.x-.5);
		float shaft = 1.-smoothstep(.0,.05+drop*.53,edge);
		intensity = .22*shaft*(1.-drop*drop);
	} else if (kind == 2.) {
		intensity = .37*exp(-radius*3.66);
	} else {
		vec2 coord = world.xy*vec2(.44,1.16)+vec2(TIME*.11,world.z);
		float wisps = noise_at(coord)*.65 + noise_at(coord*2.2)*.35;
		intensity = (.035+.16*wisps)*(1.-smoothstep(.01,.50,abs(UV.y-.37)));
		tint = vec3(.40,.56,.70);
	}
	if (OUTPUT_IS_SRGB) {
		ALBEDO = tint;
		ALPHA = intensity;
	} else {
		ALBEDO = pow(tint,vec3(2.2));
		ALPHA = intensity*(.26+intensity*.73);
	}
}
