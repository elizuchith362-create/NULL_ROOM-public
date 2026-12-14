shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,fog_disabled;
uniform sampler2D grain : filter_linear, repeat_enable;
void fragment(){
	vec2 v=UV-vec2(.466,.163);
	float distance=length(v);
	float flare=.48*exp(-distance*23.)+.48*exp(-distance*55.);
	float down=max(.0,v.y);
	float radius=(.029+.49*down);
	float core=exp(-pow(abs(v.x-.158*down)/radius,2.));
	float fade=smoothstep(-.018,.015,v.y)*(1.-smoothstep(.052,.72,down));
	float plume=core*fade;
	float pollen=texture(grain,UV*vec2(.05,.085)+vec2(TIME*.002,0.)).r;
	float glow=(flare+.182*plume)*(.62+.46*pollen);
	ALBEDO=OUTPUT_IS_SRGB?vec3(.99,.875,.656):vec3(.974,.72,.43);
	ALPHA=OUTPUT_IS_SRGB?glow:glow*(.35+.68*glow);
}
