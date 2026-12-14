shader_type canvas_item;
render_mode unshaded;

uniform float open_amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	float x = (uv.x - 0.5) * 2.0;
	float aperture_curve = 0.64 + 0.36 * sqrt(max(0.0, 1.0 - x*x));
	float center_y = 0.50 - 0.035 * (1.0 - open_amount);
	float half_aperture = 0.72 * open_amount * aperture_curve;
	float lid_edge = abs(uv.y - center_y) - half_aperture;
	float lid = smoothstep(-0.035, 0.032, lid_edge);
	float wake = smoothstep(0.0, 0.07, open_amount);
	float fade = 1.0 - smoothstep(0.83, 1.0, open_amount);
	float rim = (1.0 - smoothstep(0.0, 0.036, abs(lid_edge))) * 0.16;
	vec3 tint = vec3(0.012, 0.009, 0.012) + vec3(0.091, 0.032, 0.020) * rim;
	COLOR = vec4(tint, mix(1.0, lid * fade, wake));
}
