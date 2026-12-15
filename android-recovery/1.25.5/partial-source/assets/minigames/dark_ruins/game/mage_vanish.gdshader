shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never, fog_disabled;
uniform float progress : hint_range(0.0,1.0) = 0.0;

float stroke(float distance_to_line, float thickness) {
	return 1.0-smoothstep(thickness*0.35,thickness*1.3,distance_to_line);
}

void fragment() {
	vec2 p=vec2(UV.x-.5,.5-UV.y);
	float t=progress;
	float fade=smoothstep(0.0,.13,t)*(1.0-smoothstep(.57,1.0,t));
	vec2 foot=(p+vec2(0.0,.25))*vec2(1.0,2.85);
	float r=length(foot);
	float a=atan(foot.y,foot.x);
	float radius=.12+.205*(1.0-pow(1.0-t,2.0));
	float circles=stroke(abs(r-radius),.007)*.84;
	circles+=stroke(abs(r-radius*.72),.005)*.66;
	circles+=stroke(abs(r-radius*1.14),.005)*smoothstep(.42,.87,cos(a*12.0+t*9.0))*.7;
	float diamond=abs(foot.x)+abs(foot.y);
	circles+=stroke(abs(diamond-radius*.72),.006)*.45;
	float column=exp(-abs(p.x)*25.0)*exp(-abs(p.y+.04)*4.1)*smoothstep(.20,.42,t)*(1.0-smoothstep(.48,.79,t))*.52;
	float glints=0.0;
	for(int i=0;i<12;i++){
		float k=float(i);
		float angle=k*2.39996+t*(1.6+.15*k);
		float spread=.052+t*(.19+fract(k*.317)*.16);
		vec2 at=vec2(cos(angle)*spread,-.22+sin(angle)*spread*.38+t*(.47+fract(k*.283)*.24));
		vec2 d=abs(p-at);
		float w=.004+fract(k*.219)*.005;
		glints+=(1.0-smoothstep(.4,1.2,d.x/w+d.y/(w*2.0)))*smoothstep(.06,.22,t);
	}
	ALBEDO=mix(vec3(.53,.32,.90),vec3(.86,.80,1.0),clamp(glints+column,0.0,1.0));
	ALPHA=clamp((circles+column+glints)*fade,0.0,.92);
}
