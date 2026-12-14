shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Both sources are the character's own painted 256 px cels. The upper sheet
// retains the hands and equipment. Only the sword-free part of the walking
// sheet is safe below the join. UVs already follow the Sprite3D facing.
uniform sampler2D upper : source_color, filter_nearest, repeat_disable;
uniform sampler2D stride : source_color, filter_nearest, repeat_disable;
uniform vec2 upper_origin;
uniform vec2 stride_origin;
uniform vec2 bob;
uniform vec2 hips;
uniform bool casting=false;
uniform vec2 stride_carry=vec2(0.0);
uniform vec2 inseam;
uniform vec4 seam; // first clean row, left edge, right edge, rear cutoff
uniform float lean;
uniform float guard_neck = -1.0;
uniform float guard_ink = 1.0;
uniform float opacity = 1.0;
#include "res://minigames/dark_ruins/game/cast_collar.gdshaderinc"

#include "res://minigames/dark_ruins/game/cast_portrait.gdshaderinc"
uniform vec4 bow_neck;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 span = vec2(textureSize(upper, 0));
	vec2 p = UV * span - upper_origin;
	vec4 paint;
	if (p.y >= seam.x) {
		paint = texture(stride, (p + stride_origin) / vec2(textureSize(stride, 0)));
		// Only remove the original carried item's trailing pixels, not the boots.
		if (p.x < seam.w - (p.y - seam.x) * 2.25) paint.a = 0.0;
	} else {
		// Keep the active palm and release point at their original coordinates.
		// The complete skull uses one rigid translation; only the extended
		// forearm counteracts the shoulder motion at the first release.
		float keep = casting ? (1.0-smoothstep(2.0,8.0,upper_origin.x/256.0)) : 0.0;
		float shoulder = 1.0-keep*clamp((p.x-153.0)/18.0,0.0,1.0);
		vec2 local = p - bob * (casting ? shoulder : 1.0);
		if (stride_carry != vec2(0.0)) {
			float w=clamp((149.0-local.y)/max(149.0-guard_neck-stride_carry.y,1.0),0.0,1.0);
			local-=stride_carry*w*shoulder;
		}
		local.x -= lean * max(141.0 - local.y, 0.0);
		vec2 texel = clamp(local, vec2(0.5), vec2(255.5)) + upper_origin;
		paint = texture(upper, cast_sample(texel,upper_origin.y+guard_neck) / span);
		bool guard = guard_neck >= 0.0;
		if (!guard && bow_neck.y>0.0) paint=portrait_join(stride,paint,local,bow_neck,upper_origin.x>=22.*256. && upper_origin.x<=24.*256.);
		float waist = guard ? 150.0 : 141.0;
		float crotch = guard ? 155.0 : 151.0;
		if (guard) {
			// Match skill_ink on the torso only. The moving legs are already inked.
			float luma = dot(paint.rgb, vec3(0.2126, 0.7152, 0.0722));
			float ink = OUTPUT_IS_SRGB
				? 0.29 * (1.0 - smoothstep(0.215, 0.395, luma))
				: 0.49 * (1.0 - smoothstep(0.038, 0.129, luma));
			paint.rgb *= 1.0 - smoothstep(0.0, 15.0, local.y - guard_neck) * guard_ink * ink;
		}
		if (local.y > waist && !(local.x > hips.y && local.y < 150.0 && paint.a > 0.1)) {
			// Split the painted trouser folds into two moving thighs. The gap
			// starts just below the hem and follows the two stepping knees.
			bool fingers = casting && local.x < hips.x && local.y < 159.0 && paint.a > .25;
			vec4 hand = paint;
			float t = (local.y - waist) / (seam.x - bob.y - waist);
			float open = max(0.0, (local.y - crotch) / (seam.x - bob.y - crotch));
			float split = mix((hips.x + hips.y) * 0.5 + bob.x, (inseam.x + inseam.y) * 0.5, t);
			float half_gap = (inseam.y - inseam.x) * 0.5 * open;
			bool rear = p.x < split;
			vec2 bounds = mix(hips + vec2(bob.x), seam.yz, t);
			vec2 edges = rear ? vec2(bounds.x,split - half_gap) : vec2(split + half_gap,bounds.y);
			float u = (p.x - edges.x) / (edges.y - edges.x);
			float leg_x = rear ? mix(seam.y,inseam.x,u) : mix(inseam.y,seam.z,u);
			float hip_x = mix(hips.x,hips.y,(u + (rear ? 0.0 : 1.0)) * 0.5);
			vec4 folds = texture(upper,(upper_origin + vec2(hip_x, mix(waist, 160.0, t))) / span);
			vec4 knee = texture(stride,(stride_origin + vec2(leg_x,seam.x + 0.5)) / vec2(textureSize(stride,0)));
			paint = mix(folds,knee,smoothstep(0.05,1.0,t));
			if (u < 0.0 || u > 1.0) paint.a = 0.0;
			if (fingers) paint=hand;
		}
	}
	ALBEDO = paint.rgb;
	ALPHA = paint.a * opacity;
}
