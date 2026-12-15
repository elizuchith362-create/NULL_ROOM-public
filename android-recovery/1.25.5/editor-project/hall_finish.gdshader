shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Static shell coordinates are local metres: stone, skirting and jambs share a
// continuous grain origin; there is no animated fog or camera-facing plane.
uniform sampler2D plaster : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D oak : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 p;
varying vec3 n;
void vertex() {
	p = VERTEX;
	n = NORMAL;
}
float casing(vec2 q) {
	// Ambient contact just outside the lintel and verticals.
	vec2 d = max(q - vec2(0.63,2.12), vec2(0.0));
	return smoothstep(0.0, 0.16, d.x + d.y);
}
void fragment() {
	float across = min(p.z + 1.95, -0.004-p.z);
	float endwall = min(p.x+1.25,12.0-p.x);
	float top_gap = 2.35-p.y;
	float wall_gap = min(across,endwall);
	// A small baked cool bounce from the bedroom illuminates only the west stop.
	float west = 1.0-smoothstep(-1.18,-0.20,p.x);
	float tail = 1.0 - smoothstep(5.95,10.85,p.x);
	float transmission = mix(0.001,1.0,tail*tail);
	bool returns = p.z < -1.9502 || p.z > -0.0038;
	bool vertical = abs(n.y)<0.5;
	bool longwall = abs(n.z)>0.5;
	vec2 elevation = vec2(longwall ? p.x : -p.z, top_gap);
	vec3 surface;
	float s = 0.09;
	float r = 0.91;
	float occlusion = 1.0;
	if (returns) {
		vec2 reveals = vec2(-p.z*1.8,vertical?p.y:p.x);
		surface = texture(oak,reveals*0.41).rgb * vec3(0.62,0.55,0.50);
		if (n.y>0.8) {
			float seam = min(abs(p.z+1.962),abs(p.z-0.008));
			surface *= vec3(1.08,0.94,0.85) * (0.42+0.58*smoothstep(0.001,0.004,seam));
		}
	} else if (vertical) {
		vec2 uv = elevation * vec2(0.346,0.346) + vec2(0.20,0.113);
		if (p.y < 0.11 || top_gap < 0.035) {
			// Skirting and the narrow crown return are cut from the same ash.
			surface = texture(oak,vec2(elevation.y*0.57,elevation.x*0.37)).rgb * vec3(0.61,0.52,0.46);
			float bead = smoothstep(0.091,0.095,p.y)*(1.0-smoothstep(0.097,0.101,p.y));
			surface *= 1.0 + 0.50 * bead;
			r=0.72;
		} else {
			surface = texture(plaster,uv).rgb*vec3(0.69,0.74,0.73);
			occlusion *= 0.64+0.36*smoothstep(0.10,0.33,p.y);
			occlusion *= 0.55+0.45*smoothstep(0.03,0.22,top_gap);
			if (longwall) {
				float trim = n.z>0.0 ? casing(vec2(abs(p.x-3.25),p.y)) :
					min(casing(vec2(abs(p.x-5.15),p.y)),casing(vec2(abs(p.x)/0.8704,p.y/0.95)));
				occlusion *= 0.50+0.50*trim;
			}
		}
		occlusion *= 0.56+0.44*smoothstep(0.0,0.32,longwall?endwall:across);
	} else {
		vec2 grain = vec2(-p.z,p.x);
		if (n.y>0.5) {
			surface = texture(oak,grain*0.345+vec2(0.67,0.12)).rgb * vec3(0.86,0.73,0.65);
			r=0.62; s=0.25;
		} else {
			surface = texture(oak,grain*0.255+vec2(0.25,0.77)).rgb * vec3(0.73,0.65,0.58);
			float rose = length(p.xz - vec2(3.7,-0.975));
			occlusion *= 0.43+0.57*smoothstep(0.045,0.12,rose);
		}
		occlusion *= 0.50+0.50*smoothstep(0.0,0.29,wall_gap);
	}
	ALBEDO=surface*transmission*occlusion;
	float softening = vertical && !longwall ? 1.0 : 0.54;
	float bounce = (OUTPUT_IS_SRGB ? 0.128 : 0.042) * softening * west;
	EMISSION=ALBEDO*vec3(0.79,0.91,1.00)*bounce;
	if (p.y < 0.12 && p.x < 0.12) {
		// Scattered light where the bedroom boards meet the hall.
		float k=1.0-smoothstep(-0.5,0.12,p.x);
		float u=vertical?0.47:1.0;
		EMISSION+=vec3(0.97,0.89,0.81)*(OUTPUT_IS_SRGB ? 0.042 : 0.004)*u*k*occlusion;
	}
	SPECULAR=s*transmission*occlusion;
	ROUGHNESS=r;
}
