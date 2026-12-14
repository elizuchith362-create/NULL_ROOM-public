shader_type canvas_item;
render_mode unshaded;

uniform float film_time = 0.0;
uniform float lamp : hint_range(0.0, 1.0) = 0.0;

float hash21(vec2 p) {
	vec3 v = fract(vec3(p.xyx) * 0.1031);
	v += dot(v, v.yzx + 33.33);
	return fract((v.x + v.y) * v.z);
}

float strand(vec2 uv, float center, float frame, float phase) {
	float weave = (hash21(vec2(floor(frame / 5.0), phase)) - 0.5) * 0.005;
	float waver = sin(uv.y * 22.0 + phase) * 0.00025;
	float dx = abs(uv.x - center - weave - waver);
	float line = 1.0 - smoothstep(0.0002, 0.0017, dx);
	float length_mask = smoothstep(0.12, 0.24, sin(uv.y * 3.8 + phase * 2.0 + frame * 0.016));
	float flecks = 0.44 + 0.56 * hash21(vec2(floor(uv.y * 94.0), frame + phase));
	return line * length_mask * flecks;
}

void fragment() {
	vec2 uv = UV;
	float frame = floor(film_time * 12.0);
	vec2 p = (uv - vec2(0.5, 0.46)) * vec2(1.02, 1.16);
	float lens = smoothstep(0.17, 0.79, length(p));
	float border_metric = pow(abs(p.x) * 1.86, 7.0) + pow(abs(p.y) * 1.56, 7.0);
	float gate = smoothstep(0.66, 1.43, border_metric);
	float fine_grain = hash21(floor(uv * vec2(725.0, 407.0)) + frame * vec2(0.53, 1.73)) - 0.5;
	float coarse = hash21(floor(uv * vec2(213.0, 123.0)) + frame * vec2(19.1, 6.7)) - 0.5;
	float exposure = (hash21(vec2(frame, 29.3)) - 0.5) * 0.032 + sin(film_time * 4.1) * 0.012;

	vec2 cell_uv = uv * vec2(38.0, 22.0);
	vec2 cell = floor(cell_uv);
	float seed = hash21(cell + floor(frame / 2.0) * vec2(0.61, 1.37));
	vec2 speck_center = vec2(hash21(cell + frame * 0.31), hash21(cell.yx + frame * 0.27));
	vec2 d = (fract(cell_uv) - speck_center) * vec2(1.0, 1.6);
	float dust = step(0.956, seed) * (1.0 - smoothstep(0.018, 0.095, length(d)));
	float hair = strand(uv, 0.127, frame, 2.73) * 0.29 + strand(uv, 0.825, frame, 4.81) * 0.23;
	hair += strand(uv, 0.564, frame, 1.40) * smoothstep(0.35, 0.92, sin(film_time * 3.2 + 0.7)) * 0.18;
	float light = exposure + fine_grain * 0.105 + coarse * 0.049 - lens * 0.155 - gate * 0.23 - dust * 0.31 - hair;
	vec3 film = vec3(0.974, 0.950, 0.882) + vec3(light);
	COLOR = vec4(mix(vec3(0.047, 0.041, 0.031), clamp(film, 0.0, 1.0), lamp), 1.0);
}
