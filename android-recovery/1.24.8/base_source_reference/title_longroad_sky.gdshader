shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform float drift=0.;
uniform sampler2D grain : filter_linear, repeat_enable;
varying vec3 wp;
void vertex(){
	wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
float n(vec2 p){
	vec2 f=fract(p);
	vec2 coord=floor(p)+f*f*(3.-2.*f);
	return clamp((texture(grain,(coord+.5)/128.).r-.7843)*5.79,0.,1.);
}
float clouds(vec2 p){
	mat2 twist=mat2(vec2(1.77,.93),vec2(-.93,1.77));
	float v=.50*n(p);p=twist*p;
	v+=.26*n(p);p=twist*p;
	v+=.14*n(p);p=twist*p;
	v+=.07*n(p);p=twist*p;
	return v+.03*n(p);
}
void fragment(){
	vec2 p=vec2(-wp.z,wp.y);
	float height=clamp(p.y*.022,0.,1.);
	vec3 c=mix(vec3(.253,.302,.412),vec3(.069,.081,.144),smoothstep(-.11,1.04,height));
	vec2 moon=p-vec2(36.5,41.7);
	float d=length(moon);
	float halo=exp(-d*.091);
	c+=vec3(.238,.259,.332)*halo;
	if (d<3.67) {
		float craters=clouds(moon*.77+vec2(2.,9.));
		vec3 disk=mix(vec3(.57,.616,.699),vec3(.97,.972,1.),smoothstep(.23,.68,craters));
		c=mix(c,disk,1.-smoothstep(3.43,3.60,d));
	}
	vec2 layer=p*vec2(.044,.132);
	layer.x+=drift*2.2;
	layer.y+=.25*sin(layer.x*1.21)+.15*sin(layer.x*3.13);
	float wisps=clouds(layer+vec2(7.54,2.03));
	float underside=clouds(p*vec2(.082,.213)+vec2(drift*3.4,3.));
	float mask=smoothstep(.28,.69,wisps*.70+underside*.30);
	float rim=1.-smoothstep(0.,.32,abs(mask-.54));
	vec3 shade=mix(vec3(.032,.044,.087),vec3(.188,.238,.314),smoothstep(.24,.79,underside));
	shade+=vec3(.32,.35,.47)*halo*rim;
	c=mix(c,shade,mask*mix(.83,.47,halo));
	c+=.016*(texture(grain,FRAGCOORD.xy/128.).r-.868)*7.;
	ALBEDO=OUTPUT_IS_SRGB?c:pow((c+.055)/1.055,vec3(2.4));
}
