shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Keep the same Sprite3D billboard and full-atlas UVs. Only dark folds under
// the painted collar need their ink restored; head and linen highlights stay put.
uniform sampler2D sheet : source_color, filter_nearest, repeat_disable;
uniform float neck_y;
uniform float amount = 1.0;
uniform float opacity = 1.0;
uniform bool use_billboard = false;
#include "res://minigames/dark_ruins/game/cast_collar.gdshaderinc"

void vertex() {
	if (use_billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
}

void fragment() {
	vec2 span = vec2(textureSize(sheet, 0));
	vec4 paint = texture(sheet, cast_sample(UV*span, neck_y) / span);
	float below = smoothstep(0.0, 15.0, UV.y * float(textureSize(sheet, 0).y) - neck_y);
	float luma = dot(paint.rgb, vec3(0.2126, 0.7152, 0.0722));
	// The Mobile renderer samples in linear light, Compatibility in sRGB.
	float ink = OUTPUT_IS_SRGB
		? 0.29 * (1.0 - smoothstep(0.215, 0.395, luma))
		: 0.49 * (1.0 - smoothstep(0.038, 0.129, luma));
	ALBEDO = paint.rgb * (1.0 - amount * below * ink);
	ALPHA = paint.a * opacity;
}
