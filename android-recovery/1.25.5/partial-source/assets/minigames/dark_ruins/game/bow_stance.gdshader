shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform sampler2D legs : source_color, filter_nearest, repeat_disable;
uniform float neck_y;
uniform float amount = 1.0;
uniform float opacity = 1.0;
uniform bool use_billboard = false;
uniform vec2 cell_xy;
uniform vec2 source_shift;
uniform vec2 rot;
uniform vec2 hip;
uniform float step_out;
void vertex() {
	if (use_billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
}
void fragment() {
	vec2 dims = vec2(textureSize(sheet,0));
	vec2 pixel=UV*dims-cell_xy;
	vec2 q=pixel-hip;
	vec2 dst=vec2(dot(q,rot),dot(q,vec2(-rot.y,rot.x)))+vec2(113.0,134.0);
	vec4 upper=texture(sheet,(cell_xy+source_shift+clamp(dst,vec2(0.5),vec2(255.5)))/dims);
	upper.a*=1.0-smoothstep(139.0,141.0,dst.y);
	float low=(pixel.y-hip.y)/(232.0-hip.y);
	float foot=smoothstep(0.0,0.86,low);
	float ankle=step(1.7, q.x);
	float leg_x = q.x+114.0-foot*mix(14.0-10.0*step_out,1.0+7.0*step_out,ankle);
	float leg_y = 151.0 + low*(81.0-5.0*ankle*foot);
	vec2 local=vec2(leg_x,max(leg_y,150.5));
	vec4 lower=texture(legs,(vec2(3072.0,512.0)+clamp(local,vec2(0.5),vec2(255.5)))/vec2(textureSize(legs,0)));
	float seat=max(q.y,14.75-length(q));
	lower.a*=smoothstep(-0.7,0.7,seat);
	if (step_out<0.10) {
		lower=texture(sheet,(cell_xy+source_shift+clamp(vec2(pixel.x,134.0+98.0*low),vec2(0.5),vec2(255.5)))/dims);
		lower.a*=smoothstep(-5.0,0.0,q.y);
	}
	vec4 paint;
	paint.a=upper.a+(1.0-upper.a)*lower.a;
	paint.rgb=(upper.rgb*upper.a+lower.rgb*(1.0-upper.a)*lower.a)/max(paint.a,0.001);
	float below = smoothstep(0.0, 15.0, pixel.y+cell_xy.y-neck_y);
	float luma = dot(paint.rgb, vec3(0.2126, 0.7152, 0.0722));
	float ink = OUTPUT_IS_SRGB
		? 0.29 * (1.0 - smoothstep(0.215, 0.395, luma))
		: 0.49 * (1.0 - smoothstep(0.038, 0.129, luma));
	ALBEDO = paint.rgb * (1.0 - amount * below * ink);
	ALPHA = paint.a * opacity;
}
