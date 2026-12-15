shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform float slow_time;
uniform sampler2D grain : filter_linear, repeat_enable;
float n(vec2 p) { return (texture(grain,p/128.).r-.7843)*5.79; }
varying float height;
void vertex(){
	height=(MODEL_MATRIX*vec4(VERTEX,1.)).y;
}
void fragment(){
	vec2 q=UV;
	float drift=slow_time*.092;
	float smoke=.51*n(q*vec2(7.,3.)+vec2(drift,.6))+.32*n(q*vec2(16.,10.)+vec2(drift*.83,5.))+.17*n(q*vec2(29.,16.)+vec2(drift*1.43,11.));
	float y=q.y-.55-.046*sin(q.x*8.4+slow_time*.096)-.018*sin(q.x*31.-slow_time*.05);
	float layer=exp(-y*y*13.);
	float coast=smoothstep(.0,.24,q.x)*(1.-smoothstep(.77,1.,q.x));
	float cut=smoothstep(.0,.19,q.y)*(1.-smoothstep(.79,1.,q.y));
	ALBEDO=OUTPUT_IS_SRGB?vec3(.297,.343,.465):vec3(.072,.096,.183);
	ALPHA=layer*coast*(.17+.74*smoke)*cut*smoothstep(.01,1.49,height);
}
